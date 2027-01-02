import type { LoomSession } from './loom/session';
import { fromBase64Url } from './loom/encoding';
import { readMessage, stopReading } from '../speech/Reader';
import { useEffect, useRef, useState } from 'react';
import { currentSlot, dismissAlerts, notificationSlot, registered, selectSlot } from './loom/accounts';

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
        tag: 'loom-unread-' + currentSlot(), body: 'New messages', icon: '/web/brand/icon-192.png',
      })).catch(() => {});
  }, [unread]);
  useEffect(() => () => {
    stopReading();
    if ('clearAppBadge' in navigator) void navigator.clearAppBadge().catch(() => {});
  }, []);
}

export function useChatLinks(session:LoomSession) {
  useEffect(() => {
    const open = () => {
      const params = new URLSearchParams(location.hash.slice(1));
      const id = params.get('chat');
      if (!params.has('chat')) return;
      const slot = notificationSlot(location.hash);
      if (!id || id.length > 200 || params.getAll('chat').length !== 1 ||
          (params.has('slot') && slot === undefined)) {
        history.replaceState(history.state, '', location.pathname + location.search);
        return;
      }
      if (slot !== undefined && slot !== currentSlot()) {
        if (registered(slot) && confirm('Open this notification in another Loom account?')) selectSlot(slot);
        else history.replaceState(history.state,'',location.pathname + location.search);
        return;
      }
      if (!session.conversations.some(c => c.id === id)) return;
      history.replaceState(history.state,'',location.pathname + location.search);
      void session.selectConversation(id).catch(() => session.setError('Chat unavailable'));
    };
    const clicked=(event:MessageEvent) => {
      if (!event.source || event.source !== navigator.serviceWorker.controller) return;
      if (event.data?.kind === 'loom-inbox-probe' || event.data?.kind === 'loom-inbox-probe-v2') {
        event.ports[0]?.postMessage(currentSlot());
        return;
      }
      if (event.data?.kind !== 'open-chat') return;
      const reply = event.ports[0];
      const hash = event.data.hash;
      if (typeof hash !== 'string' || !hash.startsWith('#chat=') || notificationSlot(hash) !== currentSlot()) {
        reply?.postMessage(false);
        return;
      }
      history.replaceState(history.state, '', hash);
      reply?.postMessage(true);
      open();
    };
    open();
    window.addEventListener('hashchange', open);
    navigator.serviceWorker?.addEventListener('message',clicked);
    return () => {
      window.removeEventListener('hashchange',open);
      navigator.serviceWorker?.removeEventListener('message',clicked);
    };
  },[session,session.conversations,session.conversations.length]);
}
export function BrowserFeatures({session}:{session:LoomSession}) {
  const [background, setBackground] = useState(localStorage.getItem(key('push')) === '1');
  const [busy, setBusy] = useState(false);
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
          if (!next) void dismissAlerts(currentSlot(), 'unread');
          if (!next && 'clearAppBadge' in navigator) void navigator.clearAppBadge().catch(() => {});
          report(!alerts && !next ? 'Allow notifications in browser settings.' : '');
        } catch { report('Notifications unavailable in this browser.'); }
      }}>Message alerts while Loom is open · {alerts ? 'On' : 'Off'}</button>}
    {'PushManager' in window && 'serviceWorker' in navigator && <>
      <button className="menu-item" disabled={busy} aria-pressed={background} onClick={async () => {
        setBusy(true);
        try {
          const path='/api/v1/web/push';
          let subscription:PushSubscription|null=null;
          if (!background) {
            if (await Notification.requestPermission() !== 'granted') throw Error();
            const {key:publicKey}=await session.api.request<{key:string}>('GET',path);
            const reg=await navigator.serviceWorker.ready;
            subscription=await reg.pushManager.subscribe({userVisibleOnly:true, applicationServerKey:fromBase64Url(publicKey)});
          }
          await session.api.request('POST',path,{subscription,slot:currentSlot()});
          localStorage.setItem(key('push'), background?'0':'1');
          setBackground(!background);
          if (background) void dismissAlerts(currentSlot(), 'inbox');
          report('');
        } catch {report('Push registration failed. Check this node and browser permissions.');}
        finally {setBusy(false);}
      }}>Background alerts · {background ? 'On' : 'Off'}</button>
      <p>Uses your browser’s push provider. Generic alerts may include muted chats. No message content is sent.</p>
    </>}
    <label>Read aloud on this device
      <select value={voice} onChange={event => {
        const value = event.target.value;
        stopReading();
        select(value);
        localStorage.setItem(key('voice'), value);
      }}>
        <option value="">Off</option>
        <option value="pack:auto">eSpeak NG · فارسی / English (auto)</option>
        <option value="pack:fa">eSpeak NG · فارسی</option>
        <option value="pack:en-us">eSpeak NG · English</option>
        {voices.map(v => <option key={v.voiceURI} value={v.voiceURI}>{v.name} ({v.lang})</option>)}
      </select>
    </label>
    {voice.startsWith('pack:') && <p>eSpeak NG runs locally. First playback loads up to 18 MB from this node. Auto selects Persian for Arabic-script sentences and English otherwise.</p>}
    {voice && <button className="menu-item" onClick={() => readMessage(voice === 'pack:en-us' ? 'Welcome to Loom.' : 'سلام، به لوم خوش آمدید. Welcome to Loom.')}>Test voice</button>}
    {'caches' in window && <button className="menu-item" onClick={async () => {
      stopReading();
      try {
        await caches.delete('loom-espeak-1.0.2');
        if (voice.startsWith('pack:')) { select(''); localStorage.removeItem(key('voice')); }
        report('Removed the shared eSpeak NG voice pack from this browser.');
      } catch { report('Unable to remove the voice pack.'); }
    }}>Remove eSpeak NG voice pack</button>}
    <p role="status">{status}</p>
  </section>;
}
