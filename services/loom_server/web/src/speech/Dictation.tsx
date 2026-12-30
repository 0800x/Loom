import { useEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { currentSlot } from '../lib/loom/accounts';
import SpeechWorker from './worker?worker&inline';

const language = () => localStorage.getItem('loom.speech.' + currentSlot());

export function Dictation({insert}: {insert: (text: string) => void}) {
  const [lang, choose] = useState(language);
  const [status, report] = useState('');
  const [text, show] = useState('');
  const cancel = useRef(() => {});
  const finish = useRef(() => {});
  function close() {
    cancel.current();
    report('');
    show('');
  }
  useEffect(() => {
    const change = () => { if (language() !== lang) { close(); choose(language()); } };
    const hide = () => { if (document.hidden) close(); };
    window.addEventListener('loom-speech', change);
    window.addEventListener('storage', change);
    document.addEventListener('visibilitychange', hide);
    return () => {
      cancel.current();
      window.removeEventListener('loom-speech', change);
      window.removeEventListener('storage', change);
      document.removeEventListener('visibilitychange', hide);
    };
  }, [lang]);
  if (!lang || !navigator.mediaDevices || !window.AudioContext) return null;
  function start() {
    close();
    report('Loading TinyASR…');
    let active = true;
    let audio: AudioContext | undefined;
    let mic: MediaStream | undefined;
    let worker: Worker | undefined;
    let timer: number | undefined;
    let processor: ScriptProcessorNode | undefined;
    const stop = () => {
      clearTimeout(timer);
      mic?.getTracks().forEach(track => track.stop());
      processor?.disconnect();
      if (processor) processor.onaudioprocess = null;
      void audio?.close().catch(() => {});
      audio = undefined;
    };
    const dispose = cancel.current = () => { active = false; stop(); worker?.terminate(); };
    const fail = (error: unknown) => {
      if (active) { dispose(); report(String(error)); }
    };
    finish.current = () => {
      stop();
      report('Finishing…');
      worker?.postMessage({live:'finish'});
    };
    try {
      audio = new AudioContext({sampleRate:16000});
      void audio.resume().catch(fail);
      worker = new SpeechWorker();
      worker.onerror = () => fail('TinyASR unavailable');
      worker.onmessage = async ({data}) => {
        if (!active) return;
        if (data.error) return fail(data.error);
        if (data.ready) {
          try {
            const stream = await navigator.mediaDevices.getUserMedia({audio:true});
            if (!active || !audio) { stream.getTracks().forEach(t => t.stop()); return; }
            mic = stream;
            // Keep the processor local even under strict script-src. The output buffer stays silent.
            processor = audio.createScriptProcessor(4096, 1, 1);
            processor.onaudioprocess = event => {
              const pcm = event.inputBuffer.getChannelData(0).slice();
              worker?.postMessage({live:'push',pcm}, [pcm.buffer]);
            };
            audio.createMediaStreamSource(stream).connect(processor).connect(audio.destination);
            report('Listening…');
            timer = window.setTimeout(finish.current, 120000);
          } catch (e) { fail(e); }
        } else if ('partial' in data) show(data.partial);
        else {
          dispose();
          show(data.text);
          report(data.text ? 'Review dictation' : 'No speech detected');
        }
      };
      worker.postMessage({live:'open',lang});
    } catch (e) { fail(e); }
  }
  return <>
    <button className="ui-icon-btn" type="button" onClick={start} title="Dictate message" aria-label="Dictate message">
      <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
        <path d="M3 9v6m4-10v14m4-12v10m4-14v18m4-12v6"/>
      </svg>
    </button>
    {status && createPortal(<section role="dialog" aria-label="Dictation" style={{
      position:'fixed', bottom:'calc(5rem + env(safe-area-inset-bottom))', left:'50%', transform:'translateX(-50%)',
      zIndex:10000, width:'min(90vw, 26rem)', padding:'1rem', borderRadius:18,
      background:'var(--color-background, Canvas)', color:'var(--color-text, CanvasText)', boxShadow:'0 4px 30px #0004',
    }}>
      <div role="status">{status}</div>
      <p dir="auto" style={{maxHeight:'25vh',overflowY:'auto'}}>{text}</p>
      <div style={{display:'flex',justifyContent:'space-between'}}>
        <button type="button" onClick={close}>Cancel</button>
        {status === 'Listening…' && <button type="button" onClick={finish.current}>Stop</button>}
        {status === 'Review dictation' && <button type="button" onClick={() => {insert(text); close();}}>Insert</button>}
      </div>
    </section>, document.body)}
  </>;
}
