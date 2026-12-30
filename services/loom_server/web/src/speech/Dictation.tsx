import { useEffect, useRef, useState } from 'react';
import { speechLanguage, VoiceTranscription } from '../../web-a/components/middle/composer/VoiceTranscription';
import useHistoryBack from '../../web-a/hooks/useHistoryBack';

export function Dictation({insert}: {insert: (text: string) => void}) {
  const [lang, choose] = useState(speechLanguage);
  const [failure, fail] = useState(false);
  const [stream,setStream] = useState<MediaStream>();
  const current = useRef<MediaStream | undefined>(undefined);
  const generation = useRef(0);
  function close() {
    generation.current++;
    current.current?.getTracks().forEach(track=>track.stop());
    current.current = undefined;
    setStream(undefined);
  }
  useHistoryBack({isActive:!!stream,onBack:close});
  useEffect(() => {
    const change = () => { if (speechLanguage() !== lang) { close(); choose(speechLanguage()); } };
    const hide = () => { if (document.hidden) close(); };
    const escape = (e:KeyboardEvent) => {if (e.key==='Escape' && current.current) {e.stopPropagation();close();}};
    window.addEventListener('loom-speech', change);
    window.addEventListener('storage', change);
    document.addEventListener('visibilitychange', hide);
    window.addEventListener('keydown',escape,true);
    return () => {
      generation.current++;
      current.current?.getTracks().forEach(track=>track.stop());
      window.removeEventListener('loom-speech', change);
      window.removeEventListener('storage', change);
      document.removeEventListener('visibilitychange', hide);
      window.removeEventListener('keydown',escape,true);
    };
  }, [lang]);
  if (!lang || !navigator.mediaDevices || !window.AudioContext) return null;
  async function start() {
    const id = ++generation.current;
    fail(false);
    try {
      const mic = await navigator.mediaDevices.getUserMedia({audio:true});
      if (id !== generation.current) return mic.getTracks().forEach(track=>track.stop());
      current.current = mic;
      setStream(mic);
    } catch { if(id===generation.current) fail(true); }
  }
  if (stream) return <VoiceTranscription solo stream={stream} close={close} insert={part=>{close();insert(part);}}/>;
  return <>
    <button className="ui-icon-btn" type="button" onClick={start} title="Dictate message" aria-label="Dictate message">
      <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round">
        <path d="M3 9v6m4-10v14m4-12v10m4-14v18m4-12v6"/>
      </svg>
    </button>
    {failure && <button type="button" className="menu-popover" role="alert" onClick={()=>fail(false)}>Allow microphone access</button>}
  </>;
}
