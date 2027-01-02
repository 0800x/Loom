import { VoiceTranscription } from '../../../web-a/components/middle/composer/VoiceTranscription';
import { profilePeaks } from '../../../web-a/util/voiceRecording/liveWaveformRenderer';
import { recordingPeaks } from '../../lib/loom/media';
import useHistoryBack from '../../../web-a/hooks/useHistoryBack';
import { useEffect, useRef, useState } from 'react';
import { WebA } from './WebA';
import { recording } from '../../lib/loom/media';
import { Icon } from '../ui/Icon';
import { RoundVideoRecorder } from '../../../web-a/components/middle/composer/RoundVideoRecorder';
import { VoiceRecordBar } from '../../../web-a/components/middle/composer/VoiceRecordBar';
import { VIDEO_CONSTRAINTS, videoStream } from '../../../web-a/util/videoRecording/videoRecording';

type Capture = {
  recorder: MediaRecorder;
  switchCamera?: () => Promise<void>;
  elapsed: () => number;
  progress: () => number;
  toggle: () => void;
  finish: (direct?: boolean) => void;
};

export function Recorder({ choose, error, insert, sendRecording }: { sendRecording: (file: File) => Promise<void>; insert: (text: string) => void; choose: (files: File[]) => void; error: (msg: string) => void }) {
  const request = useRef<AbortController | null>(null);
  const [capture, setCapture] = useState<Capture>();
  const [mode, setMode] = useState<'voice' | 'video'>();
  const [paused, setPaused] = useState(false);
  const [locked, setLocked] = useState(false);
  const drag = useRef<{ x: number; y: number; pointerId: number } | null>(null);
  const [video, selectVideo] = useState(false);
  const hold = useRef<number | undefined>(undefined);
  const mounted = useRef(false);
  const finishing = useRef(false);
  const reviewOnHide = useRef<(() => void) | null>(null);
  const pending = useRef(false);
  function resetPress() {
    clearTimeout(hold.current);
    pending.current = false;
    drag.current = null;
  }
  useHistoryBack({ isActive: !!mode, onBack: () => cancel() });

  function cancel() {
    request.current?.abort();
    request.current = null;
    reviewOnHide.current = null;
    setCapture(undefined);
    setMode(undefined);
    setPaused(false);
    setLocked(false);
    resetPress();
  }

  useEffect(() => {
    mounted.current = true;
    const escape = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && request.current) { e.stopPropagation(); cancel(); }
    };
    const background = () => {
      // Pointer-up may never arrive after an app switch. Never start a
      // delayed permission grant in the background or treat it as Send.
      if (reviewOnHide.current) {
        resetPress();
        reviewOnHide.current();
      } else if (request.current || pending.current) cancel();
    };
    const visibility = () => { if (document.hidden) background(); };
    document.addEventListener('visibilitychange', visibility);
    window.addEventListener('pagehide', background);
    window.addEventListener('keydown', escape, true);
    return () => {
      mounted.current = false;
      document.removeEventListener('visibilitychange', visibility);
      window.removeEventListener('pagehide', background);
      window.removeEventListener('keydown', escape, true);
      resetPress();
      request.current?.abort();
    };
  }, []);

  async function start(video: boolean) {
    if (request.current || document.hidden) return;
    finishing.current = false;
    const controller = request.current = new AbortController();
    const { signal } = controller;
    setMode(video ? 'video' : 'voice');
    const fail = (message: string) => {
      if (signal.aborted) return;
      cancel();
      error(message);
    };
    try {
      const raw = await navigator.mediaDevices.getUserMedia({ audio: true, video: video && VIDEO_CONSTRAINTS });
      const stopTracks = () => raw.getTracks().forEach(t => t.stop());
      if (signal.aborted) return stopTracks();
      signal.addEventListener('abort', stopTracks, { once: true });
      const interrupted = () => fail('Recording interrupted. Try again.');
      raw.getTracks().forEach(t => t.addEventListener('ended', interrupted, { signal }));
      // Stop an in-flight camera switch independently of the queued
      // MediaRecorder data and stop events needed to create the preview.
      const inputs = new AbortController();
      signal.addEventListener('abort', () => inputs.abort(), { once: true });
      const camera = video ? await videoStream(raw, inputs.signal, interrupted) : undefined;
      const stream = camera?.stream ?? raw;
      const switchCamera = camera && (async () => {
        try {
          await camera.switchCamera();
        } catch {
          if (!inputs.signal.aborted) error('Could not switch cameras. Recording continues with the current camera.');
        }
      });
      if (signal.aborted) return;
      const recorder = new MediaRecorder(stream, video ? { videoBitsPerSecond: 1500000 } : {});
      const parts: Blob[] = [];
      const limit = video ? 60000 : 300000;
      let since = performance.now(), total = 0, finished = false, autoSend = false;
      const elapsed = () => total + (recorder.state === 'recording' ? performance.now() - since : 0);
      const finish = (direct = false) => {
        if (recorder.state === 'inactive') return;
        total = elapsed();
        finished = true;
        autoSend = direct;
        recorder.stop();
      };
      const toggle = () => {
        if (recorder.state === 'paused') {
          since = performance.now();
          recorder.resume();
          setPaused(false);
        } else if (recorder.state === 'recording') {
          total = elapsed();
          recorder.pause();
          setPaused(true);
        }
      };
      const timer = setInterval(() => { if (elapsed() >= limit) finish(); }, 100);
      signal.addEventListener('abort', () => {
        clearInterval(timer);
        if (recorder.state !== 'inactive') recorder.stop();
      }, { once: true });
      recorder.ondataavailable = e => { if (e.data.size) parts.push(e.data); };
      recorder.onerror = () => fail('Recording failed. Check your device and try again.');
      recorder.onstop = () => {
        if (signal.aborted) return;
        if (!finished || !parts.length) return fail('Recording interrupted or empty. Try again.');
        const mime = (recorder.mimeType || parts[0].type).split(';')[0];
        const ext = mime.endsWith('mp4') && !video ? 'm4a' : mime.split('/')[1];
        const file = new File(parts, (video ? 'Video.' : 'Voice.') + ext, { type: mime });
        const profile = profilePeaks.get(recorder.stream);
        if (profile?.length) recordingPeaks.set(file, profile.slice());
        cancel();
        recording(file, total);
        if (!autoSend) choose([file]);
        else if (total >= 300) void sendRecording(file).catch(() => {
          // A keyed composer may have been replaced while uploading. Never
          // insert an earlier chat's private clip into the new conversation.
          if (!mounted.current) return;
          error('Recording upload failed. Review before retrying.');
          choose([file]);
        });
      };
      recorder.start();
      reviewOnHide.current = () => {
        finish();
        // Do not wait for the queued stop event: the page may freeze.
        inputs.abort();
        stopTracks();
      };
      setCapture({ recorder, switchCamera, elapsed, progress: () => Math.min(1, elapsed() / limit), toggle, finish });

    } catch (e) {
      fail(e instanceof DOMException && e.name === 'NotAllowedError'
        ? 'Allow microphone' + (video ? ' and camera' : '') + ' access in your browser and retry.'
        : 'Recording unavailable. Check your browser and input devices.');
    }
  }

  return <>
    {capture && mode==='voice' && <VoiceTranscription stream={capture.recorder.stream} paused={paused}
      close={cancel} insert={part=>{cancel();insert(part);}} />}
    {capture && <VoiceRecordBar stream={capture.recorder.stream} elapsed={capture.elapsed} isPaused={paused}
      locked={locked} onCancel={cancel} onToggle={capture.toggle} />}
    {mode === 'video' && capture && <RoundVideoRecorder previewStream={capture.recorder.stream}
      getProgress={capture.progress} switchCamera={capture.switchCamera} isPaused={paused} />}
    {mode && !capture && <button type="button" className="menu-item cancel-recording" onClick={cancel}>Cancel recording</button>}
    <button type="button" style={{touchAction:'none',userSelect:'none',WebkitTouchCallout:'none'}}
      className={mode ? 'send-button recording' : 'send-button'}
      aria-label={mode ? 'Finish recording' : 'Record ' + (video ? 'video' : 'voice') + ' message'}
      aria-busy={!!mode && !capture}
      title="Tap to switch voice/video. Hold to record. Slide up to lock or left to cancel."
      onContextMenu={e => e.preventDefault()}
      onPointerDown={e => {
        if (!e.isPrimary || e.button !== 0) return;
        if (drag.current) return;
        finishing.current = !!capture;
        if (mode) return;
        e.currentTarget.setPointerCapture(e.pointerId);
        drag.current = { x: e.clientX, y: e.clientY, pointerId: e.pointerId };
        pending.current = true;
        hold.current = window.setTimeout(() => {
          pending.current = false;
          if (drag.current) void start(video);
        }, 240);
      }}
      onPointerMove={e => {
        const point = drag.current;
        if (!point || point.pointerId !== e.pointerId || !e.isPrimary) return;
        if (point.x - e.clientX > 72) cancel();
        else if (point.y - e.clientY > 60) {
          if (pending.current) { resetPress(); return; }
          drag.current = null;
          setLocked(true);
        }
      }}
      onLostPointerCapture={e => { if (drag.current?.pointerId === e.pointerId) cancel(); }}
      onPointerCancel={e => { if (drag.current?.pointerId === e.pointerId) cancel(); }}
      onPointerUp={e => {
        if (!e.isPrimary || e.button !== 0) return;
        if (drag.current && drag.current.pointerId !== e.pointerId) return;
        const point = drag.current, tap = pending.current;
        resetPress();
        if (point && tap) selectVideo(v=>!v);
        else if (point && !capture) cancel();
        else if (point || finishing.current) capture?.finish(!!point && !locked);
      }}
      onKeyDown={e=>{
        if (!mode && e.key.toLowerCase()==='v') {
          e.preventDefault();
          selectVideo(v=>!v);
        }
      }}
      aria-keyshortcuts="V"
      onClick={e => {
        if (e.detail !== 0) return;
        if (capture) capture.finish();
        else { setLocked(true); void start(video); }
      }}>
      {capture ? <WebA kind="levels" stream={capture.recorder.stream} /> :
        <Icon key={String(video)} name={video ? 'round-video' : 'microphone'} size={25} />}
    </button>
  </>;
}
