import type { Room, Track } from 'livekit-client';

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
    sync(room: Room) {
      const wanted = new Map<Track, string>();
      for (const pub of room.localParticipant.trackPublications.values()) {
        if (pub.source === 'camera' && !pub.isMuted && pub.track?.kind === 'video')
          wanted.set(pub.track, 'self');
      }
      for (const peer of room.remoteParticipants.values()) {
        for (const pub of peer.trackPublications.values()) {
          if (pub.isEncrypted && pub.isSubscribed && pub.track)
            wanted.set(pub.track, pub.source);
        }
      }
      for (const [track, el] of mounted) {
        if (!wanted.has(track) || el.parentElement !== host) remove(track, el);
      }
      for (const [track, source] of wanted) {
        if (mounted.has(track)) continue;
        const el = track.attach();
        el.dataset.source = source;
        if (track.kind === 'video') {
          (el as HTMLVideoElement).playsInline = true;
          el.muted = true;
        }
        if (source === 'self') el.setAttribute('aria-label', 'Your camera');
        host.append(el);
        mounted.set(track, el);
      }
    },
  };
}
