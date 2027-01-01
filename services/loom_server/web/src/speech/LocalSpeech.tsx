import { useEffect, useRef, useState } from 'react';
import SpeechWorker from './worker?worker&inline';
import { currentSlot, slots } from '../lib/loom/accounts';

const key = () => 'loom.speech.' + currentSlot();
function available() {
  return typeof Worker !== 'undefined' && typeof WebAssembly !== 'undefined' &&
    'caches' in window && 'DecompressionStream' in window && 'OfflineAudioContext' in window;
}

function useTask() {
  const running = useRef<Worker | null>(null);
  const timeout = useRef<number | undefined>(undefined);
  const [status, report] = useState('');
  const [busy, setBusy] = useState(false);
  function cancel() {
    clearTimeout(timeout.current);
    running.current?.terminate();
    running.current = null;
  }
  useEffect(() => cancel, []);
  function start(action: object, done: (value: string) => void, transfer: Transferable[] = []) {
    cancel();
    let worker: Worker;
    try { worker = running.current = new SpeechWorker(); }
    catch {
      setBusy(false);
      report('Local speech unavailable on this device');
      return;
    }
    setBusy(true);
    function finish(error = '') {
      if (running.current !== worker) return;
      cancel();
      setBusy(false);
      report(error);
    }
    const pcm = 'pcm' in action && action.pcm instanceof Float32Array ? action.pcm : null;
    const limit = pcm ? Math.max(45000, pcm.length / 16000 * 2000) : 180000;
    timeout.current = window.setTimeout(() => finish(pcm
      ? 'Transcription timed out. Try again.'
      : 'Speech pack operation timed out. Try again.'), limit);
    worker.onerror = worker.onmessageerror = () => finish('Local speech unavailable on this device');
    worker.onmessage = ({ data }) => {
      if (running.current !== worker) return;
      if (data.progress) { report(data.progress); return; }
      finish(data.error);
      if (!data.error) done(data.text);
    };
    try { worker.postMessage(action, transfer); }
    catch { finish('Local speech unavailable on this device'); }
  }
  return {start, status, busy, report, stop: () => {cancel(); setBusy(false); report('');}};
}

export function SpeechSettings({onReady}: {onReady?: (lang: string) => void} = {}) {
  const task = useTask();
  const [language, choose] = useState(localStorage.getItem(key()) || '');
  if (!available()) return <p>Local transcription unavailable in this browser.</p>;
  function save(lang: string) {
    localStorage.setItem(key(), lang);
    choose(lang);
    window.dispatchEvent(new Event('loom-speech'));
    if (lang) onReady?.(lang);
  }
  if (onReady) return <section className="asr-setup">
    <strong>Local transcription</strong>
    <p>Download 33 MB from this node. Audio stays on this device.</p>
    {task.busy ? <button type="button" onClick={task.stop}>Cancel</button> :
      ['fa', 'en'].map(lang => <button key={lang} type="button"
        onClick={() => task.start({install:true}, () => save(lang))}>
        {lang === 'fa' ? 'فارسی' : 'English'}
      </button>)}
    <div role="status">{task.status}</div>
  </section>;
  return <section className="modal-section">
    <h4>Local transcription</h4>
    <p>English and Persian · 32.9 MB from this node. The pack is shared by accounts on this browser. Audio stays here.</p>
    <select aria-label="Transcription language" value={language} disabled={task.busy}
      onChange={event => {
        const lang = event.target.value;
        if (!lang || language) save(lang);
        else task.start({install:true}, () => save(lang));
      }}>
      <option value="">Off</option>
      <option value="fa">فارسی</option>
      <option value="en">English</option>
    </select>
    {task.busy ? <button className="menu-item" onClick={task.stop}>Cancel</button> :
      <button className="menu-item" onClick={() => task.start({remove:true}, () => {
        for (const slot of slots) localStorage.removeItem('loom.speech.' + slot);
        save('');
        task.report('Speech pack removed');
      })}>Remove pack for all accounts</button>}
    <div role="status">{task.status}</div>
  </section>;
}

export function Transcript({source, insert}: {source: () => Promise<Blob>; insert?: (text: string) => void}) {
  const [language, select] = useState(localStorage.getItem(key()));
  const [text, show] = useState('');
  const [collapsed, collapse] = useState(false);
  const [decoding, setDecoding] = useState(false);
  const revision = useRef(0);
  const deadline = useRef<number | undefined>(undefined);
  const task = useTask();
  function cancel() {
    revision.current++;
    clearTimeout(deadline.current);
    setDecoding(false);
    task.stop();
  }
  useEffect(() => {
    const update = (event: Event) => {
      if (event instanceof StorageEvent && event.key !== null && event.key !== key()) return;
      cancel();
      select(localStorage.getItem(key()));
      show('');
      collapse(false);
    };
    window.addEventListener('loom-speech', update);
    window.addEventListener('storage', update);
    return () => {
      revision.current++;
      clearTimeout(deadline.current);
      window.removeEventListener('loom-speech', update);
      window.removeEventListener('storage', update);
    };
  }, []);
  const [setup, openSetup] = useState(false);
  if (!available() || (insert && !language)) return null;
  async function transcribe(lang = language) {
    const request = ++revision.current;
    const current = () => request === revision.current;
    clearTimeout(deadline.current);
    deadline.current = window.setTimeout(() => {
      if (!current()) return;
      cancel();
      task.report('Loading audio timed out. Try again.');
    }, 45000);
    try {
      setDecoding(true);
      task.report('Decoding…');
      const audio = await source();
      if (!current()) return;
      if (audio.size > 24 * 1024 * 1024) throw Error('Clip too large for local transcription');
      const decoder = new OfflineAudioContext(1, 1, 16000);
      const bytes = await audio.arrayBuffer();
      if (!current()) return;
      const decoded = await decoder.decodeAudioData(bytes);
      if (decoded.duration > 300) throw Error('Choose a clip under five minutes');
      if (!current() || lang !== localStorage.getItem(key())) return;
      const pcm = decoded.getChannelData(0).slice();
      task.report('Transcribing…');
      task.start({lang, pcm}, result => show(result || 'No speech detected'), [pcm.buffer]);
    } catch (e) {
      if (current()) task.report(e instanceof Error ? e.message : 'Audio decoding unavailable');
    } finally {
      if (current()) {
        clearTimeout(deadline.current);
        setDecoding(false);
      }
    }
  }
  const expanded = !!text && !collapsed;
  const label = task.busy || decoding ? 'Cancel transcription' : expanded ? 'Hide transcript' : text ? 'Show transcript' : 'Transcribe';
  return <div className="voice-transcript" onClick={e => e.stopPropagation()}>
    <button type="button" className="asr-toggle" aria-label={label} title={label}
      aria-expanded={expanded || setup}
      onClick={task.busy || decoding ? cancel : !language ? () => openSetup(!setup) : text ? () => collapse(!collapsed) : () => transcribe()}>
      <span dir="ltr">{task.busy || decoding ? <span className="spinner" /> : '→A'}</span>
    </button>
    {setup && !language && <SpeechSettings onReady={lang => {
      openSetup(false);
      void transcribe(lang);
    }} />}
    {language && !task.busy && !decoding && /speech pack/i.test(task.status) &&
      <button type="button" onClick={() => task.start({install:true}, () => void transcribe())}>Repair speech pack</button>}
    <div role="status" dir="auto" aria-busy={task.busy || decoding}>{task.status || (expanded ? text : null)}</div>
    {expanded && insert && text !== 'No speech detected' && <button type="button" onClick={() => insert(text)}>Use as caption</button>}
  </div>;
}
