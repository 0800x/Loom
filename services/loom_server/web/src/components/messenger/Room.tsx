import { callRoster } from '../../lib/loom/callRoster';
import { videoRecovery, publishCapture, stopInput, publishDisplay, mediaPolicy, reconcileSubscriptions, roomMedia } from '../../lib/loom/roomMedia';
import { groupCode } from '../../lib/loom/callIdentity';
import panel from '../../../web-a/components/calls/group/GroupCall.module.scss';
import participant from '../../../web-a/components/calls/group/GroupCallParticipant.module.scss';
import { LoomApiError } from '../../lib/loom/api';
import { Avatar } from '../ui/Avatar';
import { useEffect, useRef, useState } from 'react';
import type { Room } from 'livekit-client';

import { withMLS } from '../../lib/loom/mls';
import type { LoomSession } from '../../lib/loom/session';
import { Icon } from '../ui/Icon';
type Participant = {
  handRaisedAt?: number;
  state: string;
  id: string;
  accountId: string;
  deviceId: string;
  role: string;
  subscribe: boolean;
  microphone: boolean;
  camera: boolean;
  name: string;
};
type Snapshot = {
  groupId: string;
  kind: string;
  mode: string;
  joinLocked: boolean;
  startedAt: number;
  id: string;
  epoch: number;
  phase: string;
  revision: number;
  participants: Participant[];
};
export function GroupRoom({ session, id }: { session: LoomSession; id: string }) {
  const [code, setCode] = useState('');
  const [sharing, share] = useState(false),
    [blocked, block] = useState(false);
  async function resume(r: Room) {
    await Promise.allSettled([r.startAudio(), r.startVideo()]);
    if (active.current?.room === r) block(!r.canPlaybackAudio || !r.canPlaybackVideo);
  }
  const [status, set] = useState(''),
    [mic, M] = useState(false),
    [video, V] = useState(false);
  const [call, update] = useState<Snapshot>(),
    [me, own] = useState<Participant>();
  const enabled = session.serverInfo?.capabilities.includes('mls-encrypted-group-calls');
  const [lobby, showLobby] = useState(false),
    [mini, minimize] = useState(false),
    [mode, choose] = useState('open');
  const [speaking, speakers] = useState<string[]>([]);
  const [view, preview] = useState<{
    available: boolean;
    call: Snapshot | null;
    memberStart: boolean;
    video: boolean;
  }>();
  const group = session.groupDetails[id];
  const role = group?.members.find((m) => m.deviceId === session.vault?.deviceId)?.role;
  const admin = role === 'owner' || role === 'admin';
  useEffect(() => {
    if (!enabled || status) return;
    let alive = true,
      seq = 0;
    function load() {
      if (document.hidden) return;
      const token = ++seq;
      void request('')
        .then((v) => {
          if (alive && seq === token) preview(v);
        })
        .catch(() => {
          if (alive && seq === token) preview(undefined);
        });
    }
    load();
    const timer = setInterval(load, 12000);
    window.addEventListener('loom-room-refresh', load);
    return () => {
      alive = false;
      clearInterval(timer);
      window.removeEventListener('loom-room-refresh', load);
    };
  }, [enabled, id, status, lobby]);
  const cleanupMedia = useRef<(() => void) | null>(null);
  const media = useRef<HTMLDivElement>(null);
  const active = useRef<{
    room?: Room;
    worker?: Worker;
    timer?: number;
    participantId?: string;
    callId?: string;
  } | null>(null);
  function request(action: string, body?: object) {
    return session.api.request<any>(
      action ? 'POST' : 'GET',
      '/api/v1/groups/' + encodeURIComponent(id) + '/call' + (action ? '/' + action : ''),
      body,
    );
  }
  const picker = useRef<AbortController | null>(null);
  const [choosing, setChoosing] = useState(false);
  type Input = 'microphone' | 'camera';
  const opening = useRef<{ source: Input; controller: AbortController } | null>(null);
  const [publishing, setPublishing] = useState(false);
  async function toggleInput(room: Room, source: Input, enable: boolean) {
    // Avoid competing initial negotiations. Mute and stop must still work
    // while the browser is waiting for permission for the other input.
    if (active.current?.room !== room || (enable && (!me?.[source] || opening.current || picker.current))) return;
    const pending = { source, controller: new AbortController() };
    if (enable) {
      opening.current = pending;
      setPublishing(true);
    }
    const local = room.localParticipant;
    try {
      if (enable) await publishCapture(room, source, pending.controller.signal);
      else if (opening.current?.source === source) opening.current.controller.abort();
      else await stopInput(room, source);
    } catch {
      if (active.current?.room === room && !pending.controller.signal.aborted) {
        if (!enable) leave();
        session.setError(source === 'microphone' ? 'Microphone unavailable' : 'Camera unavailable');
      }
    } finally {
      if (opening.current === pending) {
        opening.current = null;
        setPublishing(false);
      }
      if (active.current?.room === room) {
        M(local.isMicrophoneEnabled);
        V(local.isCameraEnabled);
      }
    }
  }
  async function toggleShare(room: Room) {
    if (picker.current || active.current?.room !== room || (opening.current && !room.localParticipant.isScreenShareEnabled)) return;
    const pending = new AbortController();
    picker.current = pending;
    setChoosing(true);
    try {
      if (room.localParticipant.isScreenShareEnabled)
        await room.localParticipant.setScreenShareEnabled(false);
      else if (me?.camera) await publishDisplay(room, pending.signal);
    } catch (error) {
      if (active.current?.room === room && !(error instanceof DOMException && error.name === 'NotAllowedError'))
        session.setError('Screen sharing unavailable');
    } finally {
      if (picker.current === pending) {
        picker.current = null;
        setChoosing(false);
      }
    }
  }
  function leave() {
    const a = active.current;
    if (!a) return;
    active.current = null;
    opening.current?.controller.abort();
    opening.current = null;
    setPublishing(false);
    picker.current?.abort();
    picker.current = null;
    setChoosing(false);
    clearInterval(a.timer);
    if (a.participantId)
      void request('leave', { callId: a.callId, participantId: a.participantId }).catch(() => {});
    cleanupMedia.current?.();
    cleanupMedia.current = null;
    if (a.room) void a.room.disconnect().finally(() => a.worker?.terminate());
    else a.worker?.terminate();
    media.current?.replaceChildren();
    block(false);
    share(false);
    setCode('');
    set('');
    preview(undefined);
    speakers([]);
    minimize(false);
    own(undefined);
    update(undefined);
    M(false);
    V(false);
  }
  useEffect(() => () => leave(), [id]);
  async function join(kind: string) {
    if (active.current) return;
    const a: { room?: Room; worker?: Worker; timer?: number; participantId?: string; callId?: string } = {};
    active.current = a;
    set('Connecting…');
    showLobby(false);
    try {
      const [lk, { frameProvider, encryptedRoom, enableFrames }] = await Promise.all([
        import('livekit-client'), import('../../lib/loom/roomEncryption'),
      ]);
      if (!lk.isE2EESupported()) throw Error('Use a browser with encrypted media support.');
      if (active.current !== a) return;
      let c: Snapshot = (await request('')).call;
      if (active.current !== a) return;
      if (view?.call?.phase === 'active' && view.call.id !== c?.id) throw Error('Call ended');
      if (!c || c.phase !== 'active') {
        if (view?.call?.phase === 'active') throw Error('Call ended');
        c = (await request('start', { kind, mode: admin ? mode : 'open' })).call;
      }
      if (c.groupId !== id || c.phase !== 'active') throw Error('Call ended');
      const { key, members } = await withMLS(session, (m) => m.callMaterial(id, c.id, c.epoch));
      let provider;
      try {
        if (active.current !== a) return;
        setCode(groupCode(c.id, key));
        provider = await frameProvider(key);
      } finally { key.fill(0); }
      if (active.current !== a) return;
      const acceptRoster = callRoster(members, c.revision);
      const joined = await request('join', { callId: c.id });
      if (active.current !== a) {
        void request('leave', { callId: c.id, participantId: joined.participantId }).catch(() => {});
        return;
      }
      a.callId = c.id;
      a.participantId = joined.participantId;
      const url = new URL(joined.url);
      if (
        url.host !== location.host ||
        url.protocol !== (location.protocol === 'https:' ? 'wss:' : 'ws:') ||
        url.pathname !== '/conference' ||
        url.username ||
        url.password ||
        url.search ||
        url.hash
      )
        throw Error('Invalid conference endpoint');
      let policy: Snapshot;
      function authorize(next: Snapshot) {
        const self = next?.participants.find((p) => p.id === joined.participantId);
        if (
          next?.id !== c.id ||
          next.groupId !== id ||
          next.kind !== c.kind ||
          !acceptRoster(next.revision, next.participants) ||
          next.phase !== 'active' ||
          next.epoch !== c.epoch ||
          !self ||
          !['joining', 'connected'].includes(self.state) ||
          self.accountId !== session.vault?.accountId ||
          self.deviceId !== session.vault.deviceId
        )
          throw Error('Call ended');
        policy = next;
        update(next);
        own(self);
        if (opening.current && !self[opening.current.source]) opening.current.controller.abort();
        if (!self.microphone && opening.current?.source !== 'microphone' && a.room?.localParticipant.isMicrophoneEnabled) {
          M(false);
          void stopInput(a.room, 'microphone').catch(() => {
            if (active.current === a) leave();
          });
        }
        if (!self.camera) picker.current?.abort();
        if (!self.camera && a.room?.localParticipant.isScreenShareEnabled) {
          void a.room.localParticipant.setScreenShareEnabled(false).catch(() => {
            if (active.current === a) leave();
          });
        }
        if (!self.camera && opening.current?.source !== 'camera' && a.room?.localParticipant.isCameraEnabled) {
          V(false);
          void stopInput(a.room, 'camera').catch(() => {
            if (active.current === a) leave();
          });
        }
      }
      authorize(joined.call);
      let checking = false,
        last = Date.now();
      a.timer = window.setInterval(async () => {
        if (Date.now() - last > 12000) {
          leave();
          return;
        }
        if (checking) return;
        checking = true;
        try {
          const r = await request('heartbeat', { callId: c.id });
          if (active.current === a) {
            try {
              authorize(r.call);
              if (a.room) refreshSubscriptions();
            } catch {
              leave();
              return;
            }
            last = Date.now();
          }
        } catch (error) {
          // Authorization failures are final. Allow a short network interruption.
          if (
            active.current === a &&
            ((error instanceof LoomApiError && error.status >= 400 && error.status < 500) ||
              Date.now() - last >= 12000)
          )
            leave();
        } finally {
          checking = false;
        }
      }, 2500);
      const { worker, room } = encryptedRoom(provider, () => {
        if (active.current !== a) return;
        leave();
        session.setError('Media encryption failed. Call closed.');
      }, 'gateway');
      a.worker = worker;
      a.room = room;
      const allowed = () => mediaPolicy(room, policy.participants, joined.participantId);
      if (!media.current) throw Error('Missing media panel');
      const tracks = roomMedia(media.current);
      const recover = videoRecovery();
      function syncMedia() {
        if (active.current !== a) return;
        tracks.sync(room, allowed());
        share(room.localParticipant.isScreenShareEnabled);
        V(room.localParticipant.isCameraEnabled);
        M(room.localParticipant.isMicrophoneEnabled);
      }
      function restorePlayback() {
        if (active.current !== a || document.hidden || room.state !== 'connected') return;
        refreshSubscriptions();
        syncMedia();
        void resume(room);
      }
      document.addEventListener('visibilitychange', restorePlayback);
      cleanupMedia.current = () => {
        document.removeEventListener('visibilitychange', restorePlayback);
        tracks.clear();
      };
      function refreshSubscriptions() {
        if (active.current !== a) return;
        reconcileSubscriptions(room, allowed(), recover);
        syncMedia();
      }
      function playback() {
        if (active.current === a) block(!room.canPlaybackAudio || !room.canPlaybackVideo);
      }
      room
        .on(lk.RoomEvent.AudioPlaybackStatusChanged, playback)
        .on(lk.RoomEvent.VideoPlaybackStatusChanged, playback)
        .on(lk.RoomEvent.LocalTrackPublished, syncMedia)
        .on(lk.RoomEvent.LocalTrackUnpublished, syncMedia)
        .on(lk.RoomEvent.ParticipantPermissionsChanged, refreshSubscriptions)
        .on(lk.RoomEvent.TrackPublished, refreshSubscriptions)
        .on(lk.RoomEvent.Reconnected, restorePlayback)
        .on(lk.RoomEvent.TrackMuted, syncMedia)
        .on(lk.RoomEvent.TrackUnmuted, syncMedia)
        .on(lk.RoomEvent.ParticipantDisconnected, syncMedia)
        .on(lk.RoomEvent.ActiveSpeakersChanged, (people) => {
          if (active.current === a) speakers(people.map((p) => p.identity));
        })
        .on(lk.RoomEvent.TrackSubscribed, (track, pub) => {
          if (active.current !== a) return;
          if (!pub.isEncrypted) {
            leave();
            session.setError('Unencrypted track rejected');
            return;
          }
          syncMedia();
          void resume(room);
        })
        // LiveKit emits unsubscribe before clearing the publication track.
        .on(lk.RoomEvent.TrackUnsubscribed, () => queueMicrotask(syncMedia))
        .on(lk.RoomEvent.Disconnected, () => {
          if (active.current === a) leave();
        });
      await enableFrames(room);
      if (active.current !== a) return;
      await room.connect(url.toString(), joined.token, {
        autoSubscribe: false,
        // A working publisher does not imply the subscriber has an ICE
        // path. Ask the SFU to initiate connectivity checks as well.
        disableIceLite: true,
        rtcConfig: joined.relay?.length ? { iceServers: joined.relay } : undefined,
      });
      if (active.current !== a) {
        await room.disconnect();
        return;
      }
      refreshSubscriptions();
      syncMedia();
      void resume(room);
      if (!room.isE2EEEnabled) throw Error('Media encryption unavailable');
      set('Connected');
    } catch (e) {
      if (active.current === a) {
        leave();
        session.setError(
          e instanceof Error && e.message === 'Call ended'
            ? 'Call ended'
            : 'Could not join encrypted group call. Check group membership, browser support and conference service.',
        );
      }
    }
  }

  if (!enabled) return null;
  const current = view?.call?.phase === 'active' ? view.call : null;
  const room = active.current?.room;
  const ready = status === 'Connected';
  const canManage = me?.role === 'owner' || me?.role === 'admin';
  async function control(action: string, extra: object = {}) {
    const a = active.current;
    if (!a || !call) return;
    try {
      await request('control', { callId: call.id, action, expectedRevision: call.revision, ...extra });
      if (a !== active.current) return;
      if (action === 'end' || action === 'remove') leave();
    } catch {
      if (a === active.current) session.setError('Call changed or action unavailable. Try again.');
    }
  }
  if (!status && !lobby)
    return (
      <div className="room-strip">
        <button onClick={() => showLobby(true)}>
          <Icon name="phone" size={18} />
          {current
            ? (current.kind === 'video' ? 'Video chat' : 'Voice chat') +
              ' · ' +
              current.participants.length +
              ' · Join'
            : 'Group call'}
        </button>
      </div>
    );
  return (
    <section
      data-active={!!status}
      className={panel.root + ' group-room' + (mini ? ' minimized' : '')}
      aria-label="Group call"
    >
      <div className={panel.panel}>
        <div className={panel.panelHeader}>
          <Avatar name={group?.title || 'Group'} kind="group" size={40} />
          <div className={panel.panelHeaderText}>
            <strong className={panel.title}>{group?.title || 'Group call'}</strong>
            <span className={panel.subtitle}>
              {ready ? 'Connected · Media E2EE enabled' : status || 'Join with camera and microphone off'}
              {call ? ' · ' + call.participants.length + ' participants' : ''}
            </span>
          </div>
          <button
            aria-label={!status ? 'Close group call' : mini ? 'Expand call' : 'Minimize call'}
            onClick={() => (status ? minimize(!mini) : showLobby(false))}
          >
            <Icon name={!status ? 'close' : mini ? 'arrow-up' : 'arrow-down'} />
          </button>
          {mini && (
            <button className={panel.destructive} onClick={leave}>
              Leave
            </button>
          )}
        </div>
        {!status ? (
          <div className="room-lobby">
            {!view ? (
              <button onClick={() => window.dispatchEvent(new Event('loom-room-refresh'))}>
                Refresh call status
              </button>
            ) : !view.available ? (
              <p>Group calls are disabled on this node.</p>
            ) : current ? (
              <>
                <p>{current.participants.map((p) => p.name).join(' · ')}</p>
                <button disabled={current.joinLocked && !admin} onClick={() => void join(current.kind)}>
                  {current.joinLocked && !admin ? 'Room locked' : 'Join ' + current.kind + ' chat'}
                </button>
              </>
            ) : admin || view.memberStart ? (
              <>
                {admin && (
                  <label>
                    Who can speak?{' '}
                    <select value={mode} onChange={(e) => choose(e.target.value)}>
                      <option value="open">Everyone</option>
                      <option value="approval">Approved speakers</option>
                    </select>
                  </label>
                )}
                <button onClick={() => void join('audio')}>
                  <Icon name="phone" />
                  Start voice chat
                </button>
                {view.video && (
                  <button onClick={() => void join('video')}>
                    <Icon name="video" />
                    Start video chat
                  </button>
                )}
              </>
            ) : (
              <p>Only admins can start a call.</p>
            )}
          </div>
        ) : (
          <>
            {blocked && (
              <button onClick={() => room && void resume(room)}>Tap to play call audio and video</button>
            )}
            {ready &&
              call?.kind === 'video' &&
              me?.camera &&
              typeof navigator.mediaDevices?.getDisplayMedia === 'function' && (
                <button disabled={choosing || (publishing && !sharing)} onClick={() => room && void toggleShare(room)}>
                  {sharing ? 'Stop sharing' : 'Share screen'}
                </button>
              )}
            {ready && code && <small dir="ltr" title="Compare this code with other participants">Compare · {code}</small>}
            <div className="room-video"  ref={media} />
            <div className={panel.participants}>
              {call?.participants.map((p) => {
                const live = speaking.includes(p.id);
                const moderate =
                  canManage && me.accountId !== p.accountId && (p.role === 'member' || me.role === 'owner');
                return (
                  <div key={p.id} className={participant.root + ' speaker-row' + (live ? ' talking' : '')}>
                    <Avatar name={p.name} seed={p.accountId} size={40} />
                    <div>
                      <bdi>{p.name}</bdi>
                      <small>
                        {p.handRaisedAt
                          ? 'Hand raised'
                          : live
                            ? 'Speaking'
                            : p.state === 'joining'
                              ? 'Connecting'
                              : p.microphone
                                ? 'Listening'
                                : 'Listener'}{' '}
                        · {p.role}
                      </small>
                    </div>
                    {moderate && (
                      <select
                        aria-label={'Manage ' + p.name}
                        value=""
                        onChange={(e) => {
                          const action = e.target.value;
                          if (
                            action &&
                            (action !== 'remove' || confirm('End this call for everyone and retire its key? Group members can join future calls. To exclude someone from future keys, remove them from the group.'))
                          )
                            void control(action, { participantId: p.id });
                        }}
                      >
                        <option value="">Manage</option>
                        {p.handRaisedAt && <option value="deny_request">Decline request</option>}
                        <option value="allow_speak">Allow speaking</option>
                        <option value="mute">Mute</option>
                        <option value="revoke_speak">Make listener</option>
                        {call.kind === 'video' && (
                          <option value={p.camera ? 'disable_camera' : 'allow_camera'}>
                            {p.camera ? 'Disable camera' : 'Allow camera'}
                          </option>
                        )}
                        <option value="remove">Remove and end call</option>
                      </select>
                    )}
                  </div>
                );
              })}
            </div>
            {canManage && call && (
              <details>
                <summary>Manage call</summary>
                <button onClick={() => void control('set_join_locked', { locked: !call.joinLocked })}>
                  {call.joinLocked ? 'Unlock' : 'Lock'} room
                </button>
                <button
                  onClick={() =>
                    void control('set_mode', { mode: call.mode === 'open' ? 'approval' : 'open' })
                  }
                >
                  {call.mode === 'open' ? 'Require approval to speak' : 'Let everyone speak'}
                </button>
                <button
                  className={panel.destructive}
                  onClick={() => {
                    if (confirm('End call for everyone?')) void control('end');
                  }}
                >
                  End for everyone
                </button>
              </details>
            )}
            <div className={panel.actions + ' room-controls'}>
              <button
                title="Listen"
                aria-label="Listen"
                className={panel.actionButton}
                disabled={!ready}
                onClick={() => room && void resume(room)}
              >
                <Icon name="speaker" />
              </button>
              {me && !me.microphone && !canManage ? (
                <button
                  className={panel.actionButton + ' ' + panel.canRequestToSpeak}
                  title={me.handRaisedAt ? 'Lower hand' : 'Raise hand'}
                  aria-pressed={!!me.handRaisedAt}
                  onClick={() => void control(me.handRaisedAt ? 'lower_hand' : 'raise_hand')}
                >
                  <Icon name="hand-stop" />
                </button>
              ) : (
                <button
                  className={panel.actionButton + (mic ? '' : ' ' + panel.muted)}
                  title={mic ? 'Mute' : 'Unmute'}
                  aria-pressed={mic}
                  disabled={!ready || !me?.microphone || (!mic && (publishing || choosing))}
                  onClick={() => room && void toggleInput(room, 'microphone', !mic)}
                >
                  <Icon name={mic ? 'microphone' : 'microphone-outline'} />
                </button>
              )}
              {call?.kind === 'video' && (
                <button
                  title={video ? 'Stop video' : 'Camera'}
                  aria-pressed={video}
                  className={panel.actionButton}
                  disabled={!ready || !me?.camera || (!video && (publishing || choosing))}
                  onClick={() => room && void toggleInput(room, 'camera', !video)}
                >
                  <Icon name={video ? 'video' : 'video-stop'} />
                </button>
              )}
              <button
                className={panel.actionButton + ' ' + panel.destructive}
                aria-label="Leave"
                title="Leave"
                onClick={leave}
              >
                <Icon name="phone-discard" />
              </button>
            </div>
          </>
        )}
      </div>
    </section>
  );
}
