import { useEffect, useRef, useState } from 'react';
import type { Room } from 'livekit-client';
import workerURL from 'livekit-client/e2ee-worker?url';
import { withMLS } from '../../lib/loom/mls';
import type { LoomSession } from '../../lib/loom/session';
import { Icon } from '../ui/Icon';
type Participant = {
  id: string;
  accountId: string;
  deviceId: string;
  role: string;
  microphone: boolean;
  camera: boolean;
  name: string;
};
type Snapshot = { id: string; epoch: number; phase: string; revision: number; participants: Participant[] };
export function GroupRoom({ session, id }: { session: LoomSession; id: string }) {
  const [status, set] = useState(''),
    [mic, M] = useState(false),
    [video, V] = useState(false);
  const [call, update] = useState<Snapshot>(),
    [me, own] = useState<Participant>();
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
  function leave() {
    const a = active.current;
    if (!a) return;
    active.current = null;
    clearInterval(a.timer);
    if (a.participantId)
      void request('leave', { callId: a.callId, participantId: a.participantId }).catch(() => {});
    if (a.room) void a.room.disconnect().finally(() => a.worker?.terminate());
    else a.worker?.terminate();
    media.current?.replaceChildren();
    set('');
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
    try {
      const lk = await import('livekit-client');
      if (!lk.isE2EESupported()) throw Error('Use a browser with encrypted media support.');
      if (active.current !== a) return;
      let c: Snapshot = (await request('')).call;
      if (!c || c.phase !== 'active') c = (await request('start', { kind, mode: 'open' })).call;
      const key = await withMLS(session, (m) => m.callKey(id, c.id, c.epoch));
      if (active.current !== a) return;
      const provider = new lk.ExternalE2EEKeyProvider({
        ratchetWindowSize: 0,
        failureTolerance: 0,
        keyringSize: 1,
      });
      await provider.setKey(key.buffer);
      key.fill(0);
      if (active.current !== a) return;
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
      function authorize(next: Snapshot) {
        const self = next?.participants.find((p) => p.id === joined.participantId);
        if (
          next?.id !== c.id ||
          next.phase !== 'active' ||
          next.epoch !== c.epoch ||
          !self ||
          self.accountId !== session.vault?.accountId ||
          self.deviceId !== session.vault.deviceId
        )
          throw Error('Call ended');
        update(next);
        own(self);
        if (!self.microphone && a.room?.localParticipant.isMicrophoneEnabled) {
          M(false);
          void a.room.localParticipant.setMicrophoneEnabled(false);
        }
        if (!self.camera && a.room?.localParticipant.isCameraEnabled) {
          V(false);
          void a.room.localParticipant.setCameraEnabled(false);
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
            authorize(r.call);
            last = Date.now();
          }
        } catch {
          if (active.current === a) leave();
        } finally {
          checking = false;
        }
      }, 2500);
      a.worker = new Worker(workerURL, { type: 'module' });
      const room = (a.room = new lk.Room({
        encryption: { keyProvider: provider, worker: a.worker },
        adaptiveStream: true,
      }));
      room
        .on(lk.RoomEvent.TrackSubscribed, (track, pub) => {
          if (active.current !== a) return;
          if (!pub.isEncrypted) {
            leave();
            session.setError('Unencrypted track rejected');
            return;
          }
          media.current?.append(track.attach());
        })
        .on(lk.RoomEvent.TrackUnsubscribed, (t) => t.detach().forEach((el) => el.remove()))
        .on(lk.RoomEvent.Disconnected, () => {
          if (active.current === a) leave();
        });
      await room.setE2EEEnabled(true);
      if (active.current !== a) return;
      await room.connect(url.toString(), joined.token, {
        rtcConfig: joined.relay?.length ? { iceServers: joined.relay } : undefined,
      });
      if (active.current !== a) {
        await room.disconnect();
        return;
      }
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
  if (!session.serverInfo?.capabilities.includes('mls-encrypted-group-calls')) return null;
  if (!status)
    return (
      <div className="room-actions">
        <button title="Start or join voice call" onClick={() => void join('audio')}>
          <Icon name="phone" />
        </button>
        {session.serverInfo.capabilities.includes('video-calls') && (
          <button title="Start or join video call" onClick={() => void join('video')}>
            <Icon name="video" />
          </button>
        )}
      </div>
    );
  const room = active.current?.room;
  return (
    <section className="call-panel">
      <strong>
        {status} · {call?.participants.length || 0}
      </strong>
      <p>{call?.participants.map((p) => p.name).join(' · ')}</p>
      <div ref={media} />
      <div>
        <button
          disabled={!me?.microphone || !room}
          onClick={() =>
            void room?.localParticipant
              .setMicrophoneEnabled(!mic)
              .then(() => M(!mic))
              .catch(() => session.setError('Microphone unavailable'))
          }
        >
          {mic ? 'Mute' : 'Unmute'}
        </button>
        <button
          disabled={!me?.camera || !room}
          onClick={() =>
            void room?.localParticipant
              .setCameraEnabled(!video)
              .then(() => V(!video))
              .catch(() => session.setError('Camera unavailable'))
          }
        >
          {video ? 'Stop video' : 'Camera'}
        </button>
        <button onClick={() => void room?.startAudio()}>Listen</button>
        <button className="hangup" onClick={leave}>
          Leave
        </button>
        {call && me && ['owner', 'admin'].includes(me.role) && (
          <button
            className="hangup"
            onClick={() => {
              if (confirm('End call for everyone?'))
                void request('control', { callId: call.id, action: 'end', expectedRevision: call.revision })
                  .then(leave)
                  .catch(() => session.setError('Call changed. Try again.'));
            }}
          >
            End for everyone
          </button>
        )}
      </div>
    </section>
  );
}
