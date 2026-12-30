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
  finish: () => void;
};

export function Recorder({ choose, error }: { choose: (files: File[]) => void; error: (msg: string) => void }) {
  const request = useRef<AbortController | null>(null);
  const [capture, setCapture] = useState<Capture>();
  const [mode, setMode] = useState<'voice' | 'video'>();
  const [paused, setPaused] = useState(false);
  const [locked, setLocked] = useState(false);
  const drag = useRef<{ x: number; y: number; start: number } | null>(null);
  const finishing = useRef(false);
  useHistoryBack({ isActive: !!mode, onBack: () => cancel() });

  function cancel() {
    request.current?.abort();
    request.current = null;
    setCapture(undefined);
    setMode(undefined);
    setPaused(false);
    setLocked(false);
    drag.current = null;
  }

  useEffect(() => {
    const escape = (e: KeyboardEvent) => {
      if (e.key === 'Escape' && request.current) { e.stopPropagation(); cancel(); }
    };
    window.addEventListener('keydown', escape, true);
    return () => {
      window.removeEventListener('keydown', escape, true);
      request.current?.abort();
    };
  }, []);

  async function start(video: boolean) {
    if (request.current) return;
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
      const camera = video ? await videoStream(raw, signal, interrupted) : undefined;
      const stream = camera?.stream ?? raw;
      const switchCamera = camera && (async () => {
        try {
          await camera.switchCamera();
        } catch {
          if (!signal.aborted) error('Could not switch cameras. Recording continues with the current camera.');
        }
      });
      if (signal.aborted) return;
      const recorder = new MediaRecorder(stream, video ? { videoBitsPerSecond: 1500000 } : {});
      const parts: Blob[] = [];
      const limit = video ? 60000 : 300000;
      let since = performance.now(), total = 0, finished = false;
      const elapsed = () => total + (recorder.state === 'recording' ? performance.now() - since : 0);
      const finish = () => {
        if (recorder.state === 'inactive') return;
        total = elapsed();
        finished = true;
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
        choose([recording(file, total)]);
      };
      recorder.start();
      setCapture({ recorder, switchCamera, elapsed, progress: () => Math.min(1, elapsed() / limit), toggle, finish });

    } catch (e) {
      fail(e instanceof DOMException && e.name === 'NotAllowedError'
        ? 'Allow microphone' + (video ? ' and camera' : '') + ' access in your browser and retry.'
        : 'Recording unavailable. Check your browser and input devices.');
    }
  }

  return <>
    {capture && <VoiceRecordBar stream={capture.recorder.stream} elapsed={capture.elapsed} isPaused={paused}
      locked={locked} onCancel={cancel} onToggle={capture.toggle} />}
    {mode === 'video' && capture && <RoundVideoRecorder previewStream={capture.recorder.stream}
      getProgress={capture.progress} switchCamera={capture.switchCamera} isPaused={paused} />}
    {mode && !capture && <button type="button" className="menu-item cancel-recording" onClick={cancel}>Cancel recording</button>}
    {(['video', 'voice'] as const).map(kind => {
      const video = kind === 'video';
      if (mode && mode !== kind) return null;
      return <button key={kind} type="button" style={{ touchAction: 'none', userSelect: 'none' }}
        className={mode ? 'send-button recording' : video ? 'ui-icon-btn' : 'send-button'}
        aria-label={mode ? 'Finish recording' : 'Record ' + kind + ' message'}
        aria-busy={!!mode && !capture}
        title="Tap to record. Hold and slide up to lock or left to cancel."
        onContextMenu={e => e.preventDefault()}
        onPointerDown={e => {
          if (!e.isPrimary || e.button !== 0) return;
          finishing.current = !!capture;
          if (mode) return;
          e.currentTarget.setPointerCapture(e.pointerId);
          drag.current = { x: e.clientX, y: e.clientY, start: performance.now() };
          void start(video);
        }}
        onPointerMove={e => {
          const point = drag.current;
          if (!point || !e.isPrimary) return;
          if (point.x - e.clientX > 72) cancel();
          else if (point.y - e.clientY > 60) { drag.current = null; setLocked(true); }
        }}
        onPointerCancel={() => { if (drag.current) cancel(); }}
        onPointerUp={e => {
          if (!e.isPrimary || e.button !== 0) return;
          const point = drag.current;
          drag.current = null;
          if (point && performance.now() - point.start > 350) {

            if (capture) capture.finish();
            else cancel();
          } else if (finishing.current) capture?.finish();
        }}
        onClick={e => {
          if (e.detail !== 0) return;
          if (capture) capture.finish();
          else void start(video);
        }}>
        {capture ? <WebA kind="levels" stream={capture.recorder.stream} /> :
          <Icon name={video ? 'round-video' : 'microphone'} size={25} />}
      </button>;
    })}
  </>;
}
