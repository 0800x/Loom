import ReaderWorker from './synthesis.worker?worker&inline';
import { useState, useEffect } from 'react';
import { currentSlot } from '../lib/loom/accounts';
import { speechChunks, type Pack } from './synthesis';

const key = () => 'loom.web.' + currentSlot() + '.voice';
let generation = 0;
let release = () => {};
const status = (text: string) => window.dispatchEvent(new CustomEvent('loom-reading', {detail:text}));
export function stopReading() {
  generation++;
  release();
  release = () => {};
  status('');
}
export function localVoice() {
  const name = localStorage.getItem(key());
  if (name && ['pack:auto','pack:fa','pack:en-us'].includes(name)) return name.slice(5) as Pack;
  return name && 'speechSynthesis' in window
    ? speechSynthesis.getVoices().find(v => v.localService && v.voiceURI === name) : undefined;
}
export function readMessage(text: string) {
  stopReading();
  const voice = localVoice();
  if (!voice || !text.trim()) return;
  const token = generation;
  const failed = () => {
    if (generation !== token) return;
    stopReading();
    status('Local playback unavailable');
  };
  status('Preparing speech…');
  try {
    if (typeof voice !== 'string') {
      const persian = /^fa(?:-|_|$)/i.test(voice.lang);
      const chunks = speechChunks(text, persian ? 'fa' : 'en-us');
      const next = () => {
        if (generation !== token) return;
        const chunk = chunks.shift();
        if (!chunk) return stopReading();
        const line = new SpeechSynthesisUtterance(chunk.text);
        line.voice = voice;
        line.lang = voice.lang;
        if (persian) line.rate = 0.94;
        line.onstart = () => { if (generation === token) status('Reading aloud'); };
        line.onend = next;
        line.onerror = failed;
        try { speechSynthesis.speak(line); } catch { failed(); }
      };
      release = () => speechSynthesis.cancel();
      next();
      return;
    }
    const chunks = speechChunks(text, voice);
    const context = new AudioContext();
    release = () => { void context.close(); };
    void context.resume().catch(failed);
    const worker = new ReaderWorker();
    release = () => { worker.terminate(); void context.close(); };
    const next = () => {
      if (generation !== token) return;
      const chunk = chunks.shift();
      if (chunk) worker.postMessage(chunk);
      else stopReading();
    };
    worker.onerror = failed;
    worker.onmessage = async ({data}) => {
      if (generation !== token) return;
      try {
        if (!data) return failed();
        if (typeof data.percent === 'number') {
          status('Loading speech · ' + data.percent + '%');
          return;
        }
        const buffer = await context.decodeAudioData(data);
        if (generation !== token) return;
        const source = context.createBufferSource();
        source.buffer = buffer;
        source.connect(context.destination);
        source.onended = next;
        source.start();
        status('Reading aloud');
      } catch { failed(); }
    };
    next();
  } catch { failed(); }
}
export function ReadingControl() {
  const [label, set] = useState('');
  useEffect(() => {
    const listener = (e: Event) => set((e as CustomEvent<string>).detail);
    window.addEventListener('loom-reading', listener);
    window.addEventListener('pagehide', stopReading);
    return () => {
      window.removeEventListener('loom-reading', listener);
      window.removeEventListener('pagehide', stopReading);
      stopReading();
    };
  }, []);
  return label ? <button className="reading-control" onClick={stopReading} aria-live="polite">
    {label} · {label.includes('unavailable') ? 'Dismiss' : 'Stop'}
  </button> : null;
}
