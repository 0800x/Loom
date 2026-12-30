import {callCode} from '../../lib/loom/callIdentity';
import { Avatar } from '../ui/Avatar';
import { useEffect, useRef, useState } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { Icon } from '../ui/Icon';
type Frame = {
  kind: string;
  callId: string;
  conversationId: string;
  senderIdentityId: string;
  senderAddress: string;
  mediaKind: 'audio' | 'video';
  sdp: string;
  candidate: string;
  sdpMid: string;
  sdpMLineIndex: number;
};
type Active = {
  id: string;
  chat: string;
  peer: string;
  name: string;
  video: boolean;
  seq: number;
  offer?: Frame;
  pc?: RTCPeerConnection;
  local?: MediaStream;
  inbound?: MediaStream;
  display?: MediaStream;
  switching?: boolean;
  facing?: string;
  pending: RTCIceCandidateInit[];
  timer?: number;
};
export function Calls({ session }: { session: LoomSession }) {
  const [phase, show] = useState(''),
    [muted, mute] = useState(false),
    [hidden, hide] = useState(false);
  const [blocked, block] = useState(false),
    [sharing, share] = useState(false);
  const audio = useRef<HTMLAudioElement>(null);
  const remote = useRef<HTMLVideoElement>(null),
    preview = useRef<HTMLVideoElement>(null);
  const current = useRef<Active | null>(null),
    socket = useRef<WebSocket | null>(null);
  function send(c: Active, kind: string, fields: object = {}) {
    if (socket.current?.readyState !== 1) throw Error('Call service reconnecting');
    socket.current.send(
      JSON.stringify({
        kind: 'call.' + kind,
        callId: c.id,
        conversationId: c.chat,
        targetIdentityId: c.peer,
        sequence: ++c.seq,
        ...fields,
      }),
    );
  }
  function end(kind = 'end', reason = '') {
    const c = current.current;
    if (!c) return;
    current.current = null;
    clearTimeout(c.timer);
    if (kind)
      try {
        send(c, kind);
      } catch {
        /* disconnected */
      }
    c.local?.getTracks().forEach((t) => t.stop());
    c.display?.getTracks().forEach((t) => t.stop());
    c.pc?.close();
    if (audio.current) audio.current.srcObject = null;
    block(false);
    share(false);
    if (remote.current) remote.current.srcObject = null;
    if (preview.current) preview.current.srcObject = null;
    mute(false);
    hide(false);
    show('');
    if (reason) session.setError(reason);
  }
  function arm(c: Active) {
    current.current = c;
    c.timer = window.setTimeout(() => {
      if (current.current === c) end('end', 'Call timed out');
    }, 45000);
  }
  function attach(c: Active) {
    if (current.current !== c) return;
    if (preview.current) {
      const local = c.display || c.local || null;
      if (preview.current.srcObject !== local) preview.current.srcObject = local;
      if (local && c.video) void preview.current.play().catch(() => {});
      preview.current.style.transform = c.display || c.facing === 'environment' ? 'none' : '';
    }
    if (!c.inbound) return;
    const stream = c.inbound;
    for (const el of [remote.current, audio.current]) {
      if (
        !el ||
        (el === remote.current
          ? !c.video || !stream.getVideoTracks().length
          : !stream.getAudioTracks().length)
      )
        continue;
      if (el.srcObject !== stream) el.srcObject = stream;
      void el
        .play()
        .then(() => {
          if (el === audio.current && current.current === c) block(false);
        })
        .catch(() => {
          if (current.current === c) block(true);
        });
    }
  }
  async function flip(c: Active) {
    const camera = c.local?.getVideoTracks()[0];
    const sender = c.pc?.getSenders().find((s) => s.track === camera);
    if (!camera || !sender || !c.local || c.switching || c.display) return;
    c.switching = true;
    let next: MediaStreamTrack | undefined;
    try {
      const facing = (camera.getSettings().facingMode || c.facing) === 'environment' ? 'user' : 'environment';
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: { exact: facing } },
        audio: false,
      });
      next = stream.getVideoTracks()[0];
      if (c !== current.current) return;
      next.enabled = camera.enabled;
      await sender.replaceTrack(next);
      if (c !== current.current) return;
      c.local.removeTrack(camera);
      c.local.addTrack(next);
      camera.stop();
      c.facing = facing;
      attach(c);
    } catch {
      if (c === current.current) session.setError('Cannot switch camera on this device');
    } finally {
      if (next && !c.local.getTracks().includes(next)) next.stop();
      c.switching = false;
    }
  }
  async function toggleShare(c: Active) {
    if (c.switching || current.current !== c) return;
    const camera = c.local?.getVideoTracks()[0];
    const sender = c.pc?.getSenders().find((s) => s.track?.kind === 'video');
    if (!camera || !sender) return;
    c.switching = true;
    const previous = c.display;
    let next: MediaStream | undefined;
    try {
      if (!previous) next = await navigator.mediaDevices.getDisplayMedia({ video: true, audio: false });
      if (current.current !== c) return;
      const track = next?.getVideoTracks()[0];
      if (previous) previous.getTracks().forEach((t) => t.stop());
      await sender.replaceTrack(track || camera);
      if (current.current !== c) return;
      c.display = next;
      camera.enabled = !next && !hidden;
      share(!!next);
      attach(c);
      if (track) {
        const restore = () => {
          if (c.display === next) void toggleShare(c);
        };
        track.addEventListener('ended', restore, { once: true });
        if (track.readyState === 'ended') queueMicrotask(restore);
      }
    } catch (e) {
      if (current.current === c && previous) end('end', 'Unable to restore the camera');
      else if (current.current === c && (e as Error).name !== 'NotAllowedError')
        session.setError('Screen sharing unavailable');
    } finally {
      if (next && (current.current !== c || c.display !== next)) next.getTracks().forEach((t) => t.stop());
      c.switching = false;
    }
  }
  useEffect(() => {
    if (current.current) attach(current.current);
  }, [phase]);
  async function connect(c: Active) {
    show('Connecting…');
    try {
      const { iceServers } = await session.api.request<RTCConfiguration>('GET', '/api/v1/calls/rtc-config');
      if (c !== current.current) return;
      const media = await navigator.mediaDevices.getUserMedia({ audio: true, video: c.video });
      if (c !== current.current) {
        media.getTracks().forEach((t) => t.stop());
        return;
      }
      c.local = media;
      if (preview.current) preview.current.srcObject = media;
      const pc = (c.pc = new RTCPeerConnection({ iceServers }));
      media.getTracks().forEach((t) => pc.addTrack(t, media));
      const inbound = (c.inbound = new MediaStream());
      pc.ontrack = ({ track }) => {
        if (c !== current.current || (track.kind === 'video' && !c.video)) return;
        for (const old of inbound.getTracks()) if (old.kind === track.kind) inbound.removeTrack(old);
        inbound.addTrack(track);
        track.onended = () => inbound.removeTrack(track);
        track.onunmute = () => attach(c);
        attach(c);
      };
      pc.onconnectionstatechange = () => {
        if (c !== current.current) return;
        if (pc.connectionState === 'connected') {
          clearTimeout(c.timer);
          show('Connected');
        }
        if (pc.connectionState === 'disconnected') {
          clearTimeout(c.timer);
          show('Reconnecting…');
          c.timer = window.setTimeout(() => {
            if (current.current === c && pc.connectionState !== 'connected') end('end', 'Media connection lost');
          }, 15000);
        }
        if (pc.connectionState === 'failed') end('end', 'Media connection failed');
      };
      const ice: RTCIceCandidateInit[] = [];
      let sent = false;
      pc.onicecandidate = ({ candidate }) => {
        if (!candidate?.candidate || current.current !== c) return;
        if (!sent) ice.push(candidate.toJSON());
        else send(c, 'ice', candidate.toJSON());
      };
      if (c.offer) await pc.setRemoteDescription({ type: 'offer', sdp: c.offer.sdp });
      const desc = c.offer ? await pc.createAnswer() : await pc.createOffer();
      await pc.setLocalDescription(desc);
      if (c !== current.current) return;
      send(c, desc.type, { sdp: desc.sdp, sdpType: desc.type, mediaKind: c.video ? 'video' : 'audio' });
      sent = true;
      ice.forEach((i) => send(c, 'ice', i));
      if (c.offer) for (const i of c.pending.splice(0)) await pc.addIceCandidate(i);
    } catch (e) {
      if (c === current.current) end('end', String(e));
    }
  }
  useEffect(() => {
    if (!session.serverInfo?.capabilities.includes('webrtc-1to1-calls')) return;
    let closed = false,
      timer = 0;
    async function receive(f: Frame) {
      const c = current.current;
      if (f.kind === 'call.offer' && !c) {
        const chat = session.conversations.find((x) => x.id === f.conversationId && x.kind === 'direct');
        if (
          !chat?.peerAddress ||
          (await session.resolvePeer(chat.peerAddress, true)).identityId !== f.senderIdentityId ||
          closed ||
          current.current
        )
          return;
        const incoming = {
          id: f.callId,
          peer: f.senderIdentityId,
          chat: f.conversationId,
          name: chat.peerAddress,
          video: f.mediaKind === 'video',
          offer: f,
          seq: 0,
          pending: [],
        };
        arm(incoming);
        send(incoming, 'ringing');
        show('Incoming');
        return;
      }
      if (!c || f.callId !== c.id || f.senderIdentityId !== c.peer || f.conversationId !== c.chat) return;
      if (['call.busy', 'call.end', 'call.error', 'call.reject'].includes(f.kind))
        end('', f.kind === 'call.end' ? '' : f.kind.slice(5));
      if (f.kind === 'call.ringing' && !c.pc?.remoteDescription) show('Ringing…');
      if (f.kind === 'call.answer' && c.pc?.signalingState === 'have-local-offer') {
        show('Connecting…');
        await c.pc.setRemoteDescription({ type: 'answer', sdp: f.sdp });
        for (const i of c.pending.splice(0)) await c.pc.addIceCandidate(i);
      }
      if (f.kind === 'call.ice') {
        const ice = { candidate: f.candidate, sdpMid: f.sdpMid, sdpMLineIndex: f.sdpMLineIndex };
        if (c.pc?.remoteDescription) await c.pc.addIceCandidate(ice);
        else if (c.pending.length < 128) c.pending.push(ice);
      }
    }
    const retry = () => {
      if (!closed) timer = window.setTimeout(start, 6000);
    };
    async function start() {
      try {
        const { ticket } = await session.api.request<{ ticket: string }>('POST', '/api/v1/realtime/tickets', {
          stream: 'calls',
        });
        if (closed) return;
        const url = new URL('/realtime/v1', location.href);
        url.protocol = url.protocol === 'https:' ? 'wss:' : 'ws:';
        url.search = new URLSearchParams({ stream: 'calls', ticket }).toString();
        const ws = (socket.current = new WebSocket(url));
        let previous = Promise.resolve();
        ws.onmessage = (e) => {
          previous = previous
            .then(() => receive(JSON.parse(e.data)))
            .catch(() => {
              if (!closed) end('end', 'Call negotiation failed');
            });
        };
        ws.onclose = () => {
          if (!closed) {
            end('', 'Call connection lost');
            retry();
          }
        };
      } catch {
        retry();
      }
    }
    async function dial(e: Event) {
      if (current.current) return;
      const { chat, address, video } = (e as CustomEvent).detail;
      try {
        if (socket.current?.readyState !== 1) throw Error('Call service reconnecting');
        const peer = await session.resolvePeer(address, true);
        if (closed || current.current) return;
        const c = {
          id: crypto.randomUUID(),
          chat,
          name: address,
          peer: peer.identityId,
          video,
          seq: 0,
          pending: [],
        };
        arm(c);
        await connect(c);
      } catch (error) {
        session.setError(String(error));
      }
    }
    void start();
    window.addEventListener('loom-dial', dial);
    return () => {
      closed = true;
      clearTimeout(timer);
      window.removeEventListener('loom-dial', dial);
      end();
      socket.current?.close();
    };
  }, [session]);
  const [mini, minimize] = useState(false),
    [elapsed, tick] = useState(0);
  useEffect(() => {
    if (phase !== 'Connected') {
      minimize(false);
      tick(0);
      return;
    }
    const start = Date.now();
    const timer = setInterval(() => tick(Math.floor((Date.now() - start) / 1000)), 1000);
    return () => clearInterval(timer);
  }, [phase]);
  const c = current.current;
  useEffect(() => {
    if (!c) return;
    const resume = () => { if (!document.hidden) attach(c); };
    resume();
    document.addEventListener('visibilitychange', resume);
    return () => document.removeEventListener('visibilitychange', resume);
  }, [c, phase, mini, hidden, sharing]);
  if (!c) return null;
  const code=callCode(c.pc?.localDescription?.sdp,c.pc?.remoteDescription?.sdp);
  return (
    <section className={'call-panel' + (mini ? ' minimized' : '')} role="dialog" aria-label="Call">
      {phase === 'Connected' && (
        <button
          aria-label={mini ? 'Expand call' : 'Minimize call'}
          className="fold-call"
          onClick={() => minimize(!mini)}
        >
          <Icon name={mini ? 'arrow-down' : 'arrow-up'} />
        </button>
      )}
      <Avatar image={session.peerPhoto(c.name)} name={session.displayNameForAddress(c.name)} size={84} />
      <strong>{session.displayNameForAddress(c.name)}</strong>
      <p>
        {phase}{' '}
        {phase === 'Connected' && Math.floor(elapsed / 60) + ':' + String(elapsed % 60).padStart(2, '0')} ·{' '}
        {c.video ? 'Video' : 'Voice'}
      </p>
      {phase==='Connected' && code && <small dir="ltr" title="Compare with the other caller">Compare · {code}</small>}
      <audio autoPlay ref={audio} />
      <video autoPlay muted playsInline ref={remote} hidden={!c.video} />
      <video
        autoPlay
        playsInline
        muted
        className="self-video"
        ref={preview}
        hidden={!c.video || (hidden && !sharing)}
      />
      <div>
        {phase === 'Incoming' ? (
          <button onClick={() => void connect(c)} className="answer">
            <Icon name="phone" />
            Answer
          </button>
        ) : (
          <>
            <button
              onClick={() => {
                attach(c);
                c.local?.getAudioTracks().forEach((t) => (t.enabled = muted));
                mute(!muted);
              }}
            >
              <Icon name={muted ? 'mute' : 'microphone'} />
              {muted ? 'Unmute' : 'Mute'}
            </button>
            {c.video && !sharing && (
              <button
                onClick={() => {
                  c.local?.getVideoTracks().forEach((t) => (t.enabled = hidden));
                  hide(!hidden);
                }}
              >
                <Icon name={hidden ? 'video-stop' : 'video'} />
                {hidden ? 'Camera on' : 'Camera off'}
              </button>
            )}
            {phase === 'Connected' && c.video && !sharing && !hidden && (
              <button onClick={() => void flip(c)}>Flip camera</button>
            )}
            {blocked && <button onClick={() => attach(c)}>Tap to listen</button>}
            {phase === 'Connected' &&
              c.video &&
              typeof navigator.mediaDevices?.getDisplayMedia === 'function' && (
                <button onClick={() => void toggleShare(c)}>
                  {sharing ? 'Stop sharing' : 'Share screen'}
                </button>
              )}
          </>
        )}
        <button className="hangup" onClick={() => end(phase === 'Incoming' ? 'reject' : 'end')}>
          <Icon name="phone-discard" /> End
        </button>
      </div>
    </section>
  );
}
