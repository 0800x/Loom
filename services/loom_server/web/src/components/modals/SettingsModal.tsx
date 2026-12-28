import {papers,restoreAppearance} from '../../lib/theme';
import { Passcode } from "./Passcode";
import { useEffect, useState } from 'react';
import type { DeviceBundle } from '../../lib/loom/crypto';
import type { LoomSession } from '../../lib/loom/session';
import { errorText } from '../../lib/loom/session';
import { copyTextToClipboard } from '../../lib/clipboard';
import { applyReduceMotion, applyTheme, getReduceMotion, getStoredTheme, type ThemeMode } from '../../lib/theme';
import { Icon } from '../ui/Icon';
import { Avatar } from '../ui/Avatar';
import { FormField } from '../ui/FormField';
import { Modal, ConfirmDialog } from '../ui/Modal';

export function SettingsModal({ session, onClose, onOpenLink, onOpenRecovery, onLogout }: {
  session: LoomSession; onClose: () => void; onOpenLink: () => void; onOpenRecovery: () => void; onLogout: () => void;
}) {
  const [tab, setTab] = useState<'profile' | 'appearance' | 'devices' | 'data'>('profile');
  const [displayName, setDisplayName] = useState(session.selfProfile?.displayName ?? session.vault?.username ?? '');
  const [theme, setTheme] = useState<ThemeMode>(getStoredTheme());
  const [reduceMotion, setReduceMotion] = useState(getReduceMotion());
  const [devices, setDevices] = useState<DeviceBundle[] | null>(null);
  const [deviceError, setDeviceError] = useState<string | null>(null);
  const [copied, setCopied] = useState<string | null>(null);
  const [confirmAction, setConfirmAction] = useState<'resync' | 'revoke' | null>(null);
  const [revokeId, setRevokeId] = useState('');
  const [working, setWorking] = useState(false);
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    if (tab !== 'devices') return;
    let cancelled = false;
    session.listDevices().then((list) => { if (!cancelled) setDevices(list); }).catch((e) => { if (!cancelled) setDeviceError(errorText(e)); });
    return () => { cancelled = true; };
  }, [tab, session]);

  function showCopied(key: string, value: string) {
    void copyTextToClipboard(value).then(() => { setCopied(key); setTimeout(() => setCopied(null), 1800); });
  }

  return (
    <>
      <Modal title="Settings" onClose={onClose} width="34rem">
        <div className="settings-tabs" role="tablist" aria-label="Settings sections">
          {([['profile', 'Profile'], ['appearance', 'Appearance'], ['devices', 'Devices'], ['data', 'Security & data']] as const).map(([id, label]) => (
            <button type="button" key={id} role="tab" aria-selected={tab === id} className={tab === id ? 'active' : ''} onClick={() => setTab(id)}>{label}</button>
          ))}
        </div>
        {message && <div className="security-callout" style={{ marginTop: 0 }}>{message}</div>}

        {tab === 'profile' && (
          <>
            <div className="profile-hero">
              <Avatar name={displayName || '@'} seed={session.vault?.identityId} size={88} />
              <h3>{displayName || session.vault?.username}</h3>
              <p>{session.vault?.address}</p>
            </div>
            <FormField label="Display name" value={displayName} onChange={(e) => setDisplayName(e.target.value)} maxLength={80} />
            <button type="button" className="btn btn-primary btn-block" disabled={working || displayName.trim() === session.selfProfile?.displayName} onClick={() => {
              setWorking(true); setMessage(null);
              void session.updateDisplayName(displayName).then(() => setMessage('Profile saved to Loom Node.')).catch((e) => setMessage(errorText(e))).finally(() => setWorking(false));
            }}>Save profile</button>
            <div className="info-rows" style={{ marginTop: '1rem' }}>
              <div className="info-row"><span className="label">Loom address</span><span className="value">{session.vault?.address}</span></div>
              <div className="info-row"><span className="label">Home Node</span><span className="value">{session.vault?.homeNode}</span></div>
              <div className="info-row"><span className="label">Account ID</span><span className="value">{session.vault?.accountId.slice(0, 18)}…</span></div>
            </div>
            <div style={{ display: 'flex', flexWrap: 'wrap', gap: '0.5rem', marginTop: '1rem' }}>
              <button type="button" className="btn btn-secondary" onClick={() => session.vault && showCopied('addr', session.vault.address)}><Icon name="copy" size={16} /> {copied === 'addr' ? 'Copied address' : 'Copy address'}</button>
              <button type="button" className="btn btn-secondary" onClick={() => { onClose(); onOpenLink(); }}><Icon name="qr" size={16} /> Link another device</button>
            </div>
          </>
        )}

        {tab === 'appearance' && (
          <>
            <div className="modal-section">
              <h4>Theme</h4>
              <div className="theme-options">
                {(['light', 'dark'] as const).map((mode) => (
                  <button type="button" key={mode} className={`theme-${mode} ${theme === mode ? 'active' : ''}`} onClick={() => { setTheme(mode); applyTheme(mode); }}>
                    <div className="theme-preview"><div className="preview-bubble" /><div className="preview-bubble own" /></div>
                    {mode === 'light' ? 'Light' : 'Dark'}
                  </button>
                ))}
              </div>
            </div>
            <label className="auth-check">
              <input type="checkbox" checked={reduceMotion} onChange={(e) => { setReduceMotion(e.target.checked); applyReduceMotion(e.target.checked); }} />
              <span>Reduce interface animations (disables bubbles and panel transitions)</span>
            </label>
            <div className="modal-section"><h4>Chat appearance</h4>
              <div className="sample-chat"><span>See you soon!</span><span>تا چند دقیقه دیگه می‌رسم</span></div>
              {([['font','Message size',13,24,16],['radius','Message corners',4,22,14],['pattern','Wallpaper intensity',0,30,11]] as const).map(([key,title,min,max,start])=>
                <label key={key} className="adjust">{title}<input type="range" min={min} max={max} defaultValue={localStorage.getItem('loom.'+key)??start} onChange={e=>{localStorage.setItem('loom.'+key,e.target.value);restoreAppearance();}}/></label>)}
              <h4>Wallpaper</h4><div className="swatches">
              {papers.map((bg,i)=><button type="button" key={bg} aria-label={'Wallpaper '+(i+1)} style={{background:bg}} onClick={()=>{localStorage.setItem('loom.paper',String(i));restoreAppearance();}}/>)}</div>
              <button className="btn btn-text" onClick={()=>{for(const k of ['font','radius','pattern','paper'])localStorage.removeItem('loom.'+k);restoreAppearance();onClose();}}>Reset chat appearance</button>
            </div>
          </>
        )}

        {tab === 'devices' && (
          <>
            <div className="modal-section">
              <h4>Active devices for your identity</h4>
              <p>Sessions are bound to device keys signed by your long-term identity. Revoking a device blocks it from authenticating on this Node.</p>
              {deviceError && <div className="auth-error">{deviceError}</div>}
              {!devices && !deviceError && <p>Loading devices…</p>}
              {devices?.map((device) => (
                <div className="device-row" key={device.deviceId}>
                  <Avatar name={device.deviceName} seed={device.deviceId} size={40} kind={device.deviceId === session.vault?.deviceId ? 'self' : 'group'} />
                  <div className="device-info">
                    <div className="device-title">{device.deviceName} {device.deviceId === session.vault?.deviceId && <span className="status-pill">This browser</span>}</div>
                    <div className="device-sub">{device.deviceId.slice(0, 18)}… · {device.fingerprint.slice(0, 14)}…</div>
                  </div>
                  {device.deviceId !== session.vault?.deviceId && (
                    <button type="button" className="btn btn-text" style={{ color: 'var(--color-critical)', minHeight: '2.25rem' }} onClick={() => { setRevokeId(device.deviceId); setConfirmAction('revoke'); }}>Revoke</button>
                  )}
                </div>
              ))}
            </div>
            <button type="button" className="btn btn-secondary" onClick={() => { onClose(); onOpenLink(); }}><Icon name="qr" size={17} /> Link a new device</button>
          </>
        )}

        {tab === 'data' && (
          <>
            <div className="modal-section">
              <Passcode store={session.store}/>
              <h4>Identity & end-to-end encryption</h4>
              <p>Identity ID</p>
              <div className="code-box">{session.vault?.identityId}</div>
              <p>Identity fingerprint</p>
              <div className="code-box">{session.identityFingerprint()}</div>
              <div style={{ display: 'flex', flexWrap: 'wrap', gap: '0.5rem' }}>
                <button type="button" className="btn btn-secondary" onClick={() => showCopied('fp', session.identityFingerprint())}><Icon name="copy" size={16} /> {copied === 'fp' ? 'Copied' : 'Copy fingerprint'}</button>
                <button type="button" className="btn btn-primary" onClick={() => { onClose(); onOpenRecovery(); }}><Icon name="key" size={16} /> View 24 recovery words</button>
              </div>
            </div>
            <div className="modal-section">
              <h4>Browser storage & synchronization</h4>
              <p>Sync state: <strong>{session.syncStatus}</strong> · Queued outgoing items: <strong>{session.outboxCount}</strong>. Loom Web stores only ciphertext sync events, device keys and contacts in IndexedDB. Decrypted message text is kept in memory only.</p>
              <button type="button" className="btn btn-secondary" style={{ marginRight: '0.5rem' }} onClick={() => setConfirmAction('resync')}>Resync message history</button>
              <button type="button" className="btn btn-text" style={{ color: 'var(--color-critical)', marginTop: '0.75rem' }} onClick={() => { onClose(); onLogout(); }}><Icon name="logout" size={16} /> Log out & wipe local keys</button>
            </div>
          </>
        )}
      </Modal>

      {confirmAction === 'resync' && (
        <ConfirmDialog title="Resync message history?" body="This clears the local ciphertext cache and sync cursor on this browser, then downloads and decrypts history again from Loom Node. Keys and contacts are kept." confirmLabel="Resync history" busy={working} onCancel={() => setConfirmAction(null)} onConfirm={() => {
          setWorking(true);
          void session.resyncHistory().then(() => { setConfirmAction(null); setMessage('Message history resynced from Loom Node.'); }).finally(() => setWorking(false));
        }} />
      )}
      {confirmAction === 'revoke' && (
        <ConfirmDialog title="Revoke this device?" body="That device will no longer be able to authenticate or receive new messages for your Loom identity." confirmLabel="Revoke device" danger busy={working} onCancel={() => setConfirmAction(null)} onConfirm={() => {
          setWorking(true);
          void session.revokeDevice(revokeId).then(async () => {
            setDevices(await session.listDevices());
            setConfirmAction(null);
          }).catch((e) => setDeviceError(errorText(e))).finally(() => setWorking(false));
        }} />
      )}
    </>
  );
}
