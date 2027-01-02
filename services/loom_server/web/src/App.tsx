import { Accounts } from './components/messenger/Accounts';
import { acceptNotificationSlot, currentSlot, notificationSlot, onSlotRemoved, registered, registerSlot } from './lib/loom/accounts';
import { Calls } from './components/messenger/Calls';
import { IndexedDbStore } from './lib/loom/storage';
import { useEffect, useRef, useState } from 'react';
import { LoomSession } from './lib/loom/session';
import { useSession } from './lib/useSession';
import { usesSystem, applyReduceMotion, applyTheme, getReduceMotion, getStoredTheme } from './lib/theme';
import { Icon } from './components/ui/Icon';
import { AuthScreen } from './components/auth/AuthScreen';
import { MessengerLayout } from './components/messenger/MessengerLayout';

let singleton: LoomSession | null = null;
function getSession(): LoomSession {
  if (!singleton) singleton = new LoomSession();
  return singleton;
}

export default function App() {
  const [target, setTarget] = useState(() => {
    const slot = notificationSlot(location.hash);
    return slot !== undefined && slot !== currentSlot() && registered(slot) ? slot : undefined;
  });
  if (target === undefined) return <SessionApp />;
  function dismiss() {
    history.replaceState(history.state, '', location.pathname + location.search);
    setTarget(undefined);
  }
  return (
    <main className="unlock">
      <form onSubmit={event => {
        event.preventDefault();
        if (acceptNotificationSlot(target)) setTarget(undefined);
        else dismiss();
      }}>
        <img width="80" src="/web/brand/loom-mark.svg" alt="Loom" />
        <h2>Open chat in account {target + 1}?</h2>
        <p>This changes only this tab. Your default account stays the same.</p>
        <button className="btn btn-primary" type="submit">Open chat</button>
        <button className="btn" type="button" onClick={dismiss}>Stay on current account</button>
      </form>
    </main>
  );
}

function SessionApp() {
  const session = useSession(getSession());
  useEffect(() => onSlotRemoved(() => session.onAccountWiped()), [session]);
  useEffect(() => {
    if (session.phase === 'ready' && session.savedSession) registerSlot(true);
  }, [session, session.phase]);
  const [locked, setLocked] = useState(false);
  const [failed, setFailed] = useState('');
  const started = useRef(false);

  useEffect(() => {
    const system = matchMedia('(prefers-color-scheme: dark)');
    const update = () => { if (usesSystem()) applyTheme(getStoredTheme(), false); };
    system.addEventListener('change', update);
    applyTheme(getStoredTheme(), false);
    return () => system.removeEventListener('change', update);
  }, []);
  useEffect(() => {
    applyReduceMotion(getReduceMotion());
    if (!started.current) {
      started.current = true;
      void (async () => {
        if (session.store instanceof IndexedDbStore && (await session.store.hasLock())) setLocked(true);
        else await session.init();
      })().catch(() => setFailed('Browser storage unavailable. Reload to retry.'));
    }
  }, [session]);

  useEffect(() => {
    const channel = new BroadcastChannel('loom-lock');
    channel.onmessage = () => location.reload();
    let timer: number | undefined;
    function idle() {
      clearTimeout(timer);
      if (session.phase === 'ready' && session.store instanceof IndexedDbStore) {
        const store = session.store;
        timer = window.setTimeout(async () => {
          if (document.querySelector('.call-panel,.group-room[data-active=true]')) idle();
          else if (await store.hasLock()) location.reload();
        }, 300000);
      }
    }
    const events = ['pointerdown', 'keydown', 'wheel', 'touchstart'];
    events.forEach((e) => window.addEventListener(e, idle));
    idle();
    return () => {
      clearTimeout(timer);
      channel.close();
      events.forEach((e) => window.removeEventListener(e, idle));
    };
  }, [session, session.phase]);
  if (locked || failed)
    return (
      <main className="unlock">
        <Accounts />
        <form
          onSubmit={async (e) => {
            e.preventDefault();
            const input = e.currentTarget.elements.namedItem('code') as HTMLInputElement;
            if (session.store instanceof IndexedDbStore)
              try {
                await session.store.unlock(input.value);
                input.value = '';
                await session.init();
                setFailed('');
                setLocked(false);
              } catch {
                setFailed('Could not unlock this browser. Check the passcode.');
              }
          }}
        >
          <img width="80" src="/web/brand/loom-mark.svg" alt="Loom" />
          <h2>Loom is locked</h2>
          {locked && (
            <>
              <input
                aria-label="Passcode"
                name="code"
                type="password"
                autoFocus
                required
                placeholder="Passcode"
              />
              <button className="btn btn-primary">Unlock</button>
            </>
          )}
          <p role="alert">{failed}</p>
        </form>
      </main>
    );
  return (
    <>
      {session.phase === 'loading' && (
        <div className="splash-screen">
          <img src={`${import.meta.env.BASE_URL}brand/loom-mark.svg`} alt="Loom" />
          <span className="spinner spinner-dark" style={{ width: '1.75rem', height: '1.75rem' }} />
          <span>{session.error || 'Connecting to your Loom Node…'}</span>
        </div>
      )}
      {(session.phase === 'auth' || session.phase === 'approval_pending') && (
        <>
          <Accounts />
          <AuthScreen session={session} />
        </>
      )}
      {session.phase === 'ready' && (
        <>
          <MessengerLayout session={session} />
          <Calls session={session} />
        </>
      )}

      <div className="toast-stack" aria-live="polite">
        {session.error && session.phase === 'ready' && (
          <div className="toast toast-error" role="alert">
            <Icon name="warning" size={18} />
            <span className="toast-message">{session.error}</span>
            <button
              type="button"
              className="toast-close"
              aria-label="Dismiss error"
              onClick={() => session.setError(null)}
            >
              <Icon name="close" size={16} />
            </button>
          </div>
        )}
        {session.notice && (
          <div className="toast" role="status">
            <Icon name="info" size={17} />
            <span className="toast-message">{session.notice}</span>
            <button
              type="button"
              className="toast-close"
              aria-label="Dismiss notification"
              onClick={() => session.setNotice(null)}
            >
              <Icon name="close" size={16} />
            </button>
          </div>
        )}
      </div>

      {session.busy && (
        <div className="busy-overlay" role="status" aria-label="Working">
          <div className="busy-pill">
            <span className="spinner spinner-dark" /> {session.busyLabel || 'Working…'}
          </div>
        </div>
      )}
    </>
  );
}
