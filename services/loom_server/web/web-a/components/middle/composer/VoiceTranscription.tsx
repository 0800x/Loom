// Adapted from Ajaxy/telegram-tt@205684bc643666f9b8897a705d88a4b00aa69532 (GPL-3.0-or-later).
// VoiceTranscription.tsx and util/speech/liveTranscription.ts. The Loom worker owns the
// local FA/EN model. No browser speech service, Telegram API or server rewrite route.
import { useEffect, useRef, useState } from 'react';
import { currentSlot } from '../../../../src/lib/loom/accounts';
import SpeechWorker from '../../../../src/speech/worker?worker&inline';
import { Icon } from '../../../../src/components/ui/Icon';
import { SAMPLE_RATE, tapAudioTrack } from '../../../util/speech/speechAudio';
import styles from './VoiceTranscription.module.scss';

export const speechLanguage = () => localStorage.getItem('loom.speech.' + currentSlot());
const MAX_CAPTURE_SAMPLES = SAMPLE_RATE * 5 * 60;
const INITIAL_CAPTURE_SAMPLES = SAMPLE_RATE * 10;

type Props = {
  stream: MediaStream;
  paused?: boolean;
  solo?: boolean;
  close: () => void;
  insert: (text: string) => void;
};

export function VoiceTranscription({stream, paused, solo, close, insert}: Props) {
  const [lang, choose] = useState(speechLanguage);
  const [status, report] = useState('Loading TinyASR…');
  const [text, show] = useState('');
  const [closed, hide] = useState(false);
  const scroller = useRef<HTMLDivElement>(null);
  const pausedRef = useRef(paused);
  pausedRef.current = paused;
  const control = useRef<{change(language: string): void; finish(): void} | null>(null);
  const onInsert = useRef(insert);
  onInsert.current = insert;
  useEffect(() => {
    const target = scroller.current;
    if (target) target.scrollTop = target.scrollHeight;
  }, [text]);
  useEffect(() => {
    if (!speechLanguage() || closed) return;
    let active = true;
    let release: (() => void) | undefined;
    let worker: Worker | undefined;
    let capture = new Float32Array(INITIAL_CAPTURE_SAMPLES);
    let captureLength = 0, pushedLength = 0;
    let ready = false, inFlight = false, finishing = false;
    function dispose() {
      active = false;
      release?.();
      worker?.terminate();
      capture.fill(0);
      if (solo) stream.getTracks().forEach(t => t.stop());
      control.current = null;
    }
    function fail(e: unknown) {
      if (!active) return;
      dispose();
      report(String(e));
    }
    // One push at a time, retaining samples that arrived during model loading or inference.
    function push() {
      if (!worker || !active || !ready || inFlight) return;
      if (pushedLength < captureLength) {
        const end = Math.min(captureLength,pushedLength + SAMPLE_RATE * 5);
        const pcm = capture.slice(pushedLength,end);
        pushedLength = end;
        inFlight = true;
        worker.postMessage({live:'push',pcm},[pcm.buffer]);
      } else if (finishing) {
        ready = false;
        worker.postMessage({live:'finish'});
      }
    }
    function capturePcm(pcm: Float32Array) {
      if (!active || pausedRef.current || finishing) return;
      if (captureLength + pcm.length > MAX_CAPTURE_SAMPLES) return control.current?.finish();
      if (captureLength + pcm.length > capture.length) {
        const grown = new Float32Array(Math.min(MAX_CAPTURE_SAMPLES,capture.length * 2));
        grown.set(capture.subarray(0,captureLength));
        capture = grown;
      }
      capture.set(pcm,captureLength);
      captureLength += pcm.length;
      push();
    }
    function change(language: string) {
      if (finishing || !active) return;
      worker?.terminate();
      ready = inFlight = false;
      pushedLength = 0;
      choose(language);
      show('');
      report('Loading TinyASR…');
      try {
        const current = worker = new SpeechWorker();
        current.onerror = () => { if (worker === current) fail('Local transcription unavailable'); };
        current.onmessage = ({data}) => {
          if (!active || worker !== current) return;
          if (data.error) return fail(data.error);
          if (data.ready) {
            ready = true;
            if (!finishing) report('Listening…');
          } else if ('partial' in data) {
            inFlight = false;
            show(data.partial);
          } else {
            dispose();
            if (data.text) onInsert.current(data.text);
            else { show(''); report('No speech detected'); }
            return;
          }
          push();
        };
        current.postMessage({live:'open',lang:language});
      } catch (e) { fail(e); }
    }
    control.current = {change,finish() {
      if (finishing || !active) return;
      finishing = true;
      release?.();
      if (solo) stream.getTracks().forEach(t => t.stop());
      report('Finishing…');
      push();
    }};
    change(speechLanguage()!);
    void tapAudioTrack(stream.getAudioTracks()[0],capturePcm).then(stop => {
      if (!active || finishing) stop();
      else release = stop;
    }).catch(fail);
    const removed = () => { if (!speechLanguage()) {dispose(); hide(true); if (solo) close();} };
    window.addEventListener('loom-speech',removed);
    window.addEventListener('storage',removed);
    return () => {
      window.removeEventListener('loom-speech',removed);
      window.removeEventListener('storage',removed);
      dispose();
    };
  },[stream,closed,solo]);
  if (!lang || closed) return null;
  const live = status === 'Listening…';
  return (
    <div data-live-speech className={[styles.root,'open',solo ? styles.solo : ''].join(' ')}>
      <div className={styles.status}>
        <button type="button" className={styles.roundButton} aria-label={solo ? 'Cancel dictation' : 'Hide live transcript'}
          onClick={() => {hide(true); if (solo) close();}}><Icon name="close"/></button>
        <select className={styles.pill} aria-label="Recording language" value={lang} disabled={!live}
          onChange={event => control.current?.change(event.target.value)}>
          <option value="fa">فارسی</option><option value="en">English</option>
        </select>
        {(solo || !!text) && live && <button type="button" className={styles.pill}
          title={solo ? 'Insert in message' : 'Use text instead of recording'}
          onClick={() => control.current?.finish()}>{solo ? 'Insert' : 'Use text'}</button>}
      </div>
      <div className={[styles.field, live && !paused ? styles.listening : ''].join(' ')}>
        <div className={styles.halo} aria-hidden><div className={styles.haloRing}><div className={styles.haloGradient}/></div></div>
        <div className={styles.edge} aria-hidden><div className={styles.haloGradient}/></div>
        <div className={styles.transcript} dir="auto" ref={scroller} role="status">
          {text && live ? text : <span className={styles.draftWords}>{live && paused ? 'Paused' : status}</span>}
        </div>
      </div>
    </div>
  );
}
