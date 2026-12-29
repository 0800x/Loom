import { WebA } from './WebA';
import { recording as markRecording } from '../../lib/loom/media';
import { useEffect, useRef, useState } from 'react';
import { Icon } from '../ui/Icon';
export function Recorder({
  choose,
  error,
}: {
  choose: (files: File[]) => void;
  error: (msg: string) => void;
}) {
  const [recording, set] = useState(false),
    rec = useRef<MediaRecorder | null>(null),
    alive = useRef(true);
  useEffect(() => {
    alive.current = true;
    return () => {
      alive.current = false;
      const r = rec.current;
      if (r) {
        r.onstop = null;
        r.stream.getTracks().forEach((t) => t.stop());
      }
    };
  }, []);
  async function toggle() {
    if (rec.current) {
      if (rec.current.state === 'recording') rec.current.stop();
      return;
    }
    let stream: MediaStream | undefined;
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      if (!alive.current || rec.current) {
        stream.getTracks().forEach((t) => t.stop());
        return;
      }
      const r = (rec.current = new MediaRecorder(stream));
      const parts: Blob[] = [];
      r.ondataavailable = (e) => parts.push(e.data);
      r.onstop = () => {
        rec.current = null;
        set(false);
        r.stream.getTracks().forEach((t) => t.stop());
        const mime = r.mimeType.split(';')[0];
        if (alive.current && parts.length)
          choose([
            markRecording(
              new File(parts, 'Voice.' + (mime.includes('mp4') ? 'm4a' : mime.split('/')[1]), { type: mime }),
            ),
          ]);
      };
      r.start();
      set(true);
      setTimeout(() => {
        if (r.state === 'recording') r.stop();
      }, 300000);
    } catch {
      stream?.getTracks().forEach((t) => t.stop());
      rec.current = null;
      error('Microphone unavailable. Check your browser permissions.');
    }
  }
  return (
    <button
      type="button"
      className={'send-button' + (recording ? ' recording' : '')}
      onClick={() => void toggle()}
      aria-label={recording ? 'Finish recording' : 'Record voice message'}
    >
      {recording && rec.current ? (
        <WebA kind="levels" stream={rec.current.stream} />
      ) : (
        <Icon name="microphone" size={25} />
      )}
    </button>
  );
}
