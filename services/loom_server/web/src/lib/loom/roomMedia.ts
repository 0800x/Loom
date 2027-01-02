import type { RemoteTrackPublication, Room, Track } from 'livekit-client';

import { Encryption_Type } from '@livekit/protocol';

type Admission = {
  id: string;
  state: string;
  subscribe: boolean;
  microphone: boolean;
  camera: boolean;
};

export function mediaPolicy(room: Room, participants: Admission[], self: string) {
  const admitted = new Map(participants.filter(p => p.state === 'connected').map(p => [p.id, p]));
  return (identity: string, pub: RemoteTrackPublication) => {
    const peer = admitted.get(identity);
    if (!room.isE2EEEnabled || !room.localParticipant.permissions?.canSubscribe ||
        !admitted.get(self)?.subscribe || !peer || identity === self ||
        !pub.isEncrypted || pub.trackInfo?.encryption !== Encryption_Type.GCM) return false;
    const mime = pub.mimeType?.toLowerCase();
    if (pub.source === 'microphone') return peer.microphone === true && mime === 'audio/opus';
    return peer.camera === true && (pub.source === 'camera' || pub.source === 'screen_share') &&
      (mime === 'video/vp8' || mime === 'video/h264');
  };
}

// The SFU can acknowledge a subscription while the browser track remains
// transport-muted. A replacement receiver can also start muted. Limit
// recovery to two attempts until an unmuted receiver is observed.
// Only a subsequent roster reconciliation may request it again.
export function videoRecovery() {
  const mutedSince = new WeakMap<RemoteTrackPublication, number>();
  const retries = new WeakMap<RemoteTrackPublication, number>();
  return (pub: RemoteTrackPublication, now: number, visible: boolean) => {
    const track = pub.track;
    if (!visible || !pub.isSubscribed || !pub.isEnabled || pub.isMuted ||
        track?.kind !== 'video' || track.mediaStreamTrack.readyState !== 'live') {
      mutedSince.delete(pub);
      return false;
    }
    if (!track.mediaStreamTrack.muted) {
      mutedSince.delete(pub);
      retries.delete(pub);
      return false;
    }
    const attempts = retries.get(pub) ?? 0;
    if (attempts >= 2) return false;
    const since = mutedSince.get(pub);
    if (since === undefined || now - since > 12000) {
      mutedSince.set(pub, now);
      return false;
    }
    if (now - since < (attempts === 0 ? 3500 : 4500)) return false;
    retries.set(pub, attempts + 1);
    mutedSince.delete(pub);
    return true;
  };
}

export function reconcileSubscriptions(room: Room, allowed: ReturnType<typeof mediaPolicy>,
    recover?: ReturnType<typeof videoRecovery>) {
  for (const peer of room.remoteParticipants.values()) {
    for (const pub of peer.trackPublications.values()) {
      const want = allowed(peer.identity, pub);
      if (want && recover?.(pub, performance.now(), room.state === 'connected' && !document.hidden)) {
        pub.setSubscribed(false);
        continue;
      }
      if (want !== pub.isDesired || (want && !pub.isSubscribed)) pub.setSubscribed(want);
    }
  }
}

function allowFullscreen(el: HTMLMediaElement) {
  const doc = el.ownerDocument;
  if (!doc?.fullscreenEnabled || !el.requestFullscreen) return;
  el.tabIndex = 0;
  el.setAttribute('role', 'button');
  el.setAttribute('aria-label', el.dataset.source === 'screen_share'
    ? 'Toggle shared screen fullscreen' : 'Toggle camera fullscreen');
  el.title = 'Toggle fullscreen';
  const toggle = () => {
    const action = doc.fullscreenElement === el ? doc.exitFullscreen() : el.requestFullscreen();
    // A denied fullscreen request must leave inline playback intact.
    void action.catch(() => {});
  };
  el.onclick = toggle;
  el.onkeydown = event => {
    if (event.key !== 'Enter' && event.key !== ' ') return;
    event.preventDefault();
    event.stopPropagation();
    if (!event.repeat) toggle();
  };
}

export function roomMedia(host: HTMLElement) {
  const mounted = new Map<Track, HTMLMediaElement>();
  function remove(track: Track, element: HTMLMediaElement) {
    track.detach(element);
    element.remove();
    mounted.delete(track);
  }
  return {
    clear() {
      mounted.forEach((element, track) => remove(track, element));
    },
    sync(room: Room, allowed: ReturnType<typeof mediaPolicy>) {
      const wanted = new Map<Track, string>();
      for (const pub of room.localParticipant.trackPublications.values()) {
        if (pub.source === 'camera' && !pub.isMuted && pub.track?.kind === 'video')
          wanted.set(pub.track, 'self');
      }
      for (const peer of room.remoteParticipants.values()) {
        for (const pub of peer.trackPublications.values()) {
          if (allowed(peer.identity, pub) && pub.isSubscribed && pub.track &&
              !(pub.track.kind === 'video' && pub.isMuted))
            wanted.set(pub.track, pub.source);
        }
      }
      for (const [track, el] of mounted) {
        if (!wanted.has(track) || el.parentElement !== host) remove(track, el);
      }
      for (const [track, source] of wanted) {
        if (mounted.has(track)) continue;
        // LiveKit samples visibility and dimensions synchronously in attach().
        // Give adaptive video a laid-out tile before it starts observing.
        const el = track.kind === 'video' ? host.ownerDocument.createElement('video') : track.attach();
        el.dataset.source = source;
        if (track.kind === 'video') {
          (el as HTMLVideoElement).playsInline = true;
          el.muted = true;
          if (source === 'self') el.setAttribute('aria-label', 'Your camera');
          else allowFullscreen(el);
        }
        host.append(el);
        if (track.kind === 'video') {
          try {
            track.attach(el);
          } catch (error) {
            remove(track, el);
            throw error;
          }
        }
        mounted.set(track, el);
      }
    },
  };
}

// A chooser can outlive the room or a moderator's grant. Never hand a late
// capture to the publisher, even if the participant has since rejoined.
export function publishDisplay(room: Room, signal: AbortSignal) {
  return publishCapture(room, 'screen_share', signal);
}

export async function stopInput(room: Room, source: 'microphone' | 'camera') {
  const local = room.localParticipant;
  const pub = [...local.trackPublications.values()].find(p => p.source === source);
  if (pub?.track) await local.unpublishTrack(pub.track, true);
}

export async function publishCapture(room: Room, source: 'microphone' | 'camera' | 'screen_share', signal: AbortSignal) {
  const local = room.localParticipant;
  const valid = () => !signal.aborted && room.state === 'connected' && room.isE2EEEnabled;
  if (!valid()) return;
  // Acquire separately from publication so a stale permission response
  // cannot briefly publish to a room that has already revoked the grant.
  const mic = source === 'microphone';
  const tracks = source === 'screen_share'
    ? await local.createScreenTracks({ audio: false })
    : await local.createTracks({ audio: mic, video: !mic });
  const selected = tracks.find(t => t.kind === (mic ? 'audio' : 'video') && t.source === source);
  for (const track of tracks) if (track !== selected) track.stop();
  if (!selected) throw Error('Missing requested media input');
  const stop = () => selected.stop();
  if (!valid()) return stop();
  signal.addEventListener('abort', stop, { once: true });
  try {
    await local.publishTrack(selected, mic ? { source: selected.source }
      : { source: selected.source, videoCodec: 'vp8', simulcast: false });
    if (!valid()) {
      if (!signal.aborted) stop();
      await local.unpublishTrack(selected, false);
    }
  } catch (error) {
    if (!signal.aborted) stop();
    throw error;
  } finally {
    signal.removeEventListener('abort', stop);
  }
}
