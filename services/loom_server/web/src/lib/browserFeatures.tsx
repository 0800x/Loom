import { useEffect, useRef, useState } from 'react';
import { currentSlot } from './loom/accounts';

let promptEvent: (Event & { prompt(): Promise<void> }) | undefined;
window.addEventListener('beforeinstallprompt', event => {
  event.preventDefault();
  promptEvent = event as typeof promptEvent;
  window.dispatchEvent(new Event('loom-install'));
});
window.addEventListener('appinstalled', () => {
  promptEvent = undefined;
  window.dispatchEvent(new Event('loom-install'));
});
const key = (name: string) => 'loom.web.' + currentSlot() + '.' + name;
export function localVoice() {
  const name = localStorage.getItem(key('voice'));
  return name && 'speechSynthesis' in window
    ? speechSynthesis.getVoices().find(v => v.localService && v.voiceURI === name) : undefined;
}
export function readMessage(text: string) {
  const voice = localVoice();
  if (!voice) return;
  const line = new SpeechSynthesisUtterance(text);
  line.voice = voice;
  line.lang = voice.lang;
  speechSynthesis.cancel();
  speechSynthesis.speak(line);
}

export function useUnreadAlerts(unread: number) {
  const previous = useRef(unread);
  useEffect(() => {
    const increased = unread > previous.current;
    previous.current = unread;
    if (!('serviceWorker' in navigator) || !('Notification' in window)) return;
    if (Notification.permission !== 'granted' || localStorage.getItem(key('alerts')) !== '1') return;
    if ('setAppBadge' in navigator)
      void (unread ? navigator.setAppBadge(unread) : navigator.clearAppBadge()).catch(() => {});
    if (increased && document.hidden)
      void navigator.serviceWorker.getRegistration().then(reg => reg?.showNotification('Loom', {
        tag: 'loom-inbox', body: 'New messages', icon: '/web/brand/icon-192.png',
      })).catch(() => {});
  }, [unread]);
  useEffect(() => () => {
    if ('speechSynthesis' in window) speechSynthesis.cancel();
    if ('clearAppBadge' in navigator) void navigator.clearAppBadge().catch(() => {});
  }, []);
}

export function BrowserFeatures() {
  const [available, setAvailable] = useState(!!promptEvent);
  const [voices, setVoices] = useState<SpeechSynthesisVoice[]>([]);
  const [voice, select] = useState(localStorage.getItem(key('voice')) ?? '');
  const [alerts, enable] = useState(localStorage.getItem(key('alerts')) === '1' &&
    'Notification' in window && Notification.permission === 'granted');
  const [status, report] = useState('');
  useEffect(() => {
    const refresh = () => setAvailable(!!promptEvent);
    const list = () => setVoices(speechSynthesis.getVoices().filter(v => v.localService));
    window.addEventListener('loom-install', refresh);
    if ('speechSynthesis' in window) {
      list();
      speechSynthesis.addEventListener('voiceschanged', list);
    }
    return () => {
      window.removeEventListener('loom-install', refresh);
      if ('speechSynthesis' in window) speechSynthesis.removeEventListener('voiceschanged', list);
    };
  }, []);
  return <section className="modal-section">
    <h4>Browser &amp; accessibility</h4>
    {available && <button className="menu-item" onClick={async () => {
      const event = promptEvent;
      promptEvent = undefined;
      setAvailable(false);
      try { await event?.prompt(); } catch { report('Use the browser install menu.'); }
    }}>Install Loom</button>}
    {!available && !matchMedia('(display-mode: standalone)').matches &&
      <p>On iPhone or iPad, use Share → Add to Home Screen in Safari.</p>}
    {'serviceWorker' in navigator && 'Notification' in window &&
      <button className="menu-item" aria-pressed={alerts} onClick={async () => {
        try {
          const next = !alerts && await Notification.requestPermission() === 'granted';
          localStorage.setItem(key('alerts'), next ? '1' : '0');
          enable(next);
          if (!next && 'clearAppBadge' in navigator) void navigator.clearAppBadge().catch(() => {});
          report(!alerts && !next ? 'Allow notifications in browser settings.' : '');
        } catch { report('Notifications unavailable in this browser.'); }
      }}>Message alerts while Loom is open · {alerts ? 'On' : 'Off'}</button>}
    <label>Read aloud on this device
      <select value={voice} onChange={event => {
        const value = event.target.value;
        speechSynthesis.cancel();
        select(value);
        localStorage.setItem(key('voice'), value);
      }}>
        <option value="">Off</option>
        {voices.map(v => <option key={v.voiceURI} value={v.voiceURI}>{v.name} ({v.lang})</option>)}
      </select>
    </label>
    {!voices.length && <p>No local speech voices detected.</p>}
    <p role="status">{status}</p>
  </section>;
}
