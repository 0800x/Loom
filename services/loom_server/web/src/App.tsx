import { useEffect, useRef, useState } from 'react';
import { LoomSession } from './lib/loom/session';
import { useSession } from './lib/useSession';
import { applyReduceMotion, applyTheme, getReduceMotion, getStoredTheme } from './lib/theme';
import { Icon } from './components/ui/Icon';
import { AuthScreen } from './components/auth/AuthScreen';
import { MessengerLayout } from './components/messenger/MessengerLayout';

let singleton: LoomSession | null = null;
function getSession(): LoomSession {
  if (!singleton) singleton = new LoomSession();
  return singleton;
}

export default function App() {
  const session = useSession(getSession());
  const started = useRef(false);

  useEffect(() => {
    applyTheme(getStoredTheme());
    applyReduceMotion(getReduceMotion());
    if (!started.current) {
      started.current = true;
      void session.init();
    }
  }, [session]);

  return (
    <>
      {session.phase === 'loading' && (
        <div className="splash-screen">
          <img src={`${import.meta.env.BASE_URL}brand/loom-mark.svg`} alt="Loom" />
          <span className="spinner spinner-dark" style={{ width: '1.75rem', height: '1.75rem' }} />
          <span>{session.error || 'Connecting to your Loom Node…'}</span>
        </div>
      )}
      {(session.phase === 'auth' || session.phase === 'approval_pending') && <AuthScreen session={session} />}
      {session.phase === 'ready' && <MessengerLayout session={session} />}

      <div className="toast-stack" aria-live="polite">
        {session.error && session.phase === 'ready' && (
          <div className="toast toast-error" role="alert">
            <Icon name="warning" size={18} />
            <span className="toast-message">{session.error}</span>
            <button type="button" className="toast-close" aria-label="Dismiss error" onClick={() => session.setError(null)}><Icon name="close" size={16} /></button>
          </div>
        )}
        {session.notice && (
          <div className="toast" role="status">
            <Icon name="info" size={17} />
            <span className="toast-message">{session.notice}</span>
            <button type="button" className="toast-close" aria-label="Dismiss notification" onClick={() => session.setNotice(null)}><Icon name="close" size={16} /></button>
          </div>
        )}
      </div>

      {session.busy && (
        <div className="busy-overlay" role="status" aria-label="Working">
          <div className="busy-pill"><span className="spinner spinner-dark" /> {session.busyLabel || 'Working…'}</div>
        </div>
      )}
    </>
  );
}
