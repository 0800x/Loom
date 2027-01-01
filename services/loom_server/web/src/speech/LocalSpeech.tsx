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
  const [status, report] = useState('');
  const [busy, setBusy] = useState(false);
  function cancel() {
    running.current?.terminate();
    running.current = null;
  }
  useEffect(() => cancel, []);
  function start(action: object, done: (value: string) => void, transfer: Transferable[] = []) {
    cancel();
    const worker = running.current = new SpeechWorker();
    setBusy(true);
    function finish(error = '') {
      cancel();
      setBusy(false);
      report(error);
    }
    worker.onerror = () => finish('Local speech unavailable on this device');
    worker.onmessage = ({ data }) => {
      if (data.progress) { report(data.progress); return; }
      finish(data.error);
      if (!data.error) done(data.text);
    };
    worker.postMessage(action, transfer);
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
  const alive = useRef(true);
  const task = useTask();
  useEffect(() => {
    alive.current = true;
    const update = () => { select(localStorage.getItem(key())); show(''); collapse(false); task.stop(); };
    window.addEventListener('loom-speech', update);
    window.addEventListener('storage', update);
    return () => {
      alive.current = false;
      window.removeEventListener('loom-speech', update);
      window.removeEventListener('storage', update);
    };
  }, []);
  const [setup, openSetup] = useState(false);
  if (!available() || (insert && !language)) return null;
  async function transcribe(lang = language) {
    try {
      setDecoding(true);
      task.report('Decoding…');
      const audio = await source();
      if (audio.size > 24 * 1024 * 1024) throw Error('Clip too large for local transcription');
      const decoder = new OfflineAudioContext(1, 1, 16000);
      const decoded = await decoder.decodeAudioData(await audio.arrayBuffer());
      if (decoded.duration > 300) throw Error('Choose a clip under five minutes');
      if (!alive.current || lang !== localStorage.getItem(key())) return;
      const pcm = decoded.getChannelData(0).slice();
      task.report('Transcribing…');
      task.start({lang, pcm}, result => show(result || 'No speech detected'), [pcm.buffer]);
    } catch (e) {
      task.report(e instanceof Error ? e.message : 'Audio decoding unavailable');
    } finally { setDecoding(false); }
  }
  const expanded = !!text && !collapsed;
  const label = task.busy ? 'Cancel transcription' : expanded ? 'Hide transcript' : text ? 'Show transcript' : 'Transcribe';
  return <div className="voice-transcript" onClick={e => e.stopPropagation()}>
    <button type="button" className="asr-toggle" aria-label={label} title={label}
      aria-expanded={expanded || setup} disabled={decoding}
      onClick={task.busy ? task.stop : !language ? () => openSetup(!setup) : text ? () => collapse(!collapsed) : () => transcribe()}>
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
