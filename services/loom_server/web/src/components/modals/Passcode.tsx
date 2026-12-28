import { useEffect, useState } from 'react';
import { IndexedDbStore, type LoomBrowserStore } from '../../lib/loom/storage';
export function Passcode({ store }: { store: LoomBrowserStore }) {
  const [locked, set] = useState(false),
    [busy, wait] = useState(false),
    [message, show] = useState('');
  useEffect(() => {
    if (store instanceof IndexedDbStore) void store.hasLock().then(set);
  }, [store]);
  if (!(store instanceof IndexedDbStore)) return null;
  return (
    <form
      className="modal-section vault"
      onSubmit={async (e) => {
        e.preventDefault();
        const data = new FormData(e.currentTarget);
        const code = String(data.get('new'));
        if (code !== data.get('confirm')) return show('Passcodes do not match.');
        wait(true);
        try {
          await store.changeLock(String(data.get('current') || ''), code);
          location.reload();
        } catch {
          show('Check your current passcode and make sure this browser remembers your login.');
          wait(false);
        }
      }}
    >
      <h4>Passcode lock · {locked ? 'On' : 'Off'}</h4>
      <p>
        Encrypt this browser’s saved login and device keys. Locks after five idle minutes. Keep your recovery words
        safe. Contacts and chat metadata remain on this device.
      </p>
      {locked && (
        <>
          <button type="button" className="btn btn-secondary" onClick={() => location.reload()}>
            Lock now
          </button>
          <input
            required
            name="current"
            type="password"
            placeholder="Current passcode"
            autoComplete="current-password"
          />
        </>
      )}
      <input
        name="new"
        required={!locked}
        minLength={6}
        type="password"
        autoComplete="new-password"
        placeholder="New passcode · 6+ characters"
      />
      <input
        name="confirm"
        required={!locked}
        type="password"
        autoComplete="new-password"
        placeholder="Repeat new passcode"
      />
      {locked && <p>Leave both new fields empty to remove the lock.</p>}
      <button disabled={busy} className="btn btn-primary">
        {busy ? 'Saving…' : 'Save and reload'}
      </button>
      <span role="alert">{message}</span>
    </form>
  );
}
