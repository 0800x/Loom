import { useEffect, useRef, useState, type FormEvent } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { errorText } from '../../lib/loom/session';
import { copyTextToClipboard, downloadTextFile } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { FormField, TextAreaField } from '../ui/FormField';
import { Modal } from '../ui/Modal';
import { NodeInfoModal } from '../modals/NodeInfoModal';
import type { DeviceBundle } from '../../lib/loom/crypto';

interface PendingRegistration {
  username: string;
  displayName: string;
  deviceName: string;
  material: { entropy: Uint8Array<ArrayBuffer>; identity: { identityId: string; publicKey: string; fingerprint: string } };
  mnemonic: string;
  words: string[];
}

export function AuthScreen({ session }: { session: LoomSession }) {
  const [tab, setTab] = useState<'signin' | 'register'>('signin');
  const [method, setMethod] = useState<'words' | 'link'>('words');
  const [username, setUsername] = useState('');
  const [displayName, setDisplayName] = useState('');
  const [password, setPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [deviceName, setDeviceName] = useState('');
  const [mnemonic, setMnemonic] = useState('');
  const [linkQr, setLinkQr] = useState('');
  const [remember, setRemember] = useState(true);
  const [showPassword, setShowPassword] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);
  const [localBusy, setLocalBusy] = useState(false);
  const [backupStep, setBackupStep] = useState<PendingRegistration | null>(null);
  const [backupConfirmed, setBackupConfirmed] = useState(false);
  const [copied, setCopied] = useState(false);
  const [showNodeInfo, setShowNodeInfo] = useState(false);
  const [showForgot, setShowForgot] = useState(false);
  const [pendingApprovalMnemonic, setPendingApprovalMnemonic] = useState('');
  const [registrationStarted, setRegistrationStarted] = useState(false);
  const qrFileRef = useRef<HTMLInputElement>(null);

  const registrationClosed = session.serverInfo?.registration === 'closed';

  useEffect(() => {
    if (registrationClosed && tab === 'register') setTab('signin');
  }, [registrationClosed, tab]);

  useEffect(() => {
    if (session.phase !== 'approval_pending') setRegistrationStarted(false);
  }, [session.phase]);

  async function runAction(fn: () => Promise<void>, busyLabel?: string) {
    setFormError(null);
    setLocalBusy(true);
    if (busyLabel) session.setNotice(busyLabel);
    try {
      await fn();
    } catch (err) {
      setFormError(errorText(err));
    } finally {
      setLocalBusy(false);
    }
  }

  function onSignInSubmit(e: FormEvent) {
    e.preventDefault();
    if (localBusy || session.busy) return;
    void runAction(async () => {
      if (method === 'words') {
        await session.loginWithRecovery({ username, password, mnemonic, remember });
      } else {
        await session.loginWithDeviceLink({ username, password, qrPayload: linkQr, remember });
      }
    });
  }

  function onRegisterContinue(e: FormEvent) {
    e.preventDefault();
    setFormError(null);
    if (password !== confirmPassword) { setFormError('Passwords do not match.'); return; }
    void runAction(async () => {
      const prepared = await session.prepareRegistration(username, displayName, password);
      setBackupStep({
        username: username.trim().toLowerCase(), displayName: displayName.trim(), deviceName,
        material: prepared.material, mnemonic: prepared.mnemonic, words: prepared.words,
      });
      setBackupConfirmed(false);
    });
  }

  function finishRegistration() {
    if (!backupStep || !backupConfirmed) return;
    void runAction(async () => {
      await session.completeRegistration({
        username: backupStep.username, displayName: backupStep.displayName, password,
        deviceName: backupStep.deviceName || undefined, material: backupStep.material,
        mnemonic: backupStep.mnemonic, remember,
      });
      setRegistrationStarted(true);
      if (session.phase === 'approval_pending') setPendingApprovalMnemonic(backupStep.mnemonic);
      else setBackupStep(null);
    });
  }

  async function decodeQrImage(file: File) {
    setFormError(null);
    try {
      const bitmap = await createImageBitmap(file);
      const canvas = document.createElement('canvas');
      canvas.width = bitmap.width;
      canvas.height = bitmap.height;
      const ctx = canvas.getContext('2d');
      if (!ctx) throw new Error('Canvas unavailable');
      ctx.drawImage(bitmap, 0, 0);
      bitmap.close();
      const image = ctx.getImageData(0, 0, canvas.width, canvas.height);
      const { default: jsQR } = await import('jsqr');
      const result = jsQR(image.data, image.width, image.height, { inversionAttempts: 'attemptBoth' });
      if (!result?.data) throw new Error('No QR code found in that image. Try a sharper screenshot or paste the link code.');
      setLinkQr(result.data);
    } catch (err) {
      setFormError(errorText(err));
    }
  }

  if (session.phase === 'approval_pending' && session.approvalRequest) {
    return (
      <div className="auth-screen">
        <div className="auth-pattern" />
        <div className="auth-layout">
          <div className="auth-form pending-card">
            <div className="pending-icon"><Icon name="clock" size={34} /></div>
            <h1>{session.approvalRequest.status === 'approved' ? 'Registration approved' : 'Waiting for approval'}</h1>
            <p className="note">
              {session.approvalRequest.status === 'approved'
                ? `Your Loom account @${session.approvalRequest.username} is ready. Sign in to publish this browser's encryption keys.`
                : `The operator of this Loom Node must approve @${session.approvalRequest.username} before it can be created.`}
            </p>
            <div className="request-id-box">Request ID: {session.approvalRequest.requestId}</div>
            {session.approvalRequest.status === 'rejected' && (
              <div className="auth-error"><Icon name="warning" /> Request rejected{session.approvalRequest.reason ? `: ${session.approvalRequest.reason}` : '.'}</div>
            )}
            <p className="note">Keep your 24-word recovery phrase safe. It is required to derive your encryption keys on this browser.</p>
            <div style={{ display: 'flex', flexDirection: 'column', gap: '0.5rem' }}>
              <button type="button" className="btn btn-primary btn-block" onClick={() => {
                session.backToAuth();
                setTab('signin');
                setMethod('words');
                setUsername(session.approvalRequest?.username ?? username);
                setMnemonic(pendingApprovalMnemonic || mnemonic);
                setBackupStep(null);
              }}>Continue to sign in</button>
              <button type="button" className="btn btn-text btn-block" onClick={() => { void session.checkRegistrationStatus().catch(() => {}); }}>Check status now</button>
            </div>
          </div>
        </div>
      </div>
    );
  }

  if (backupStep) {
    return (
      <div className="auth-screen">
        <div className="auth-pattern" />
        <div className="auth-layout">
          <div className="auth-form">
            <img id="logo" src={`${import.meta.env.BASE_URL}brand/loom-mark.svg`} alt="Loom" />
            <h1>Save your recovery phrase</h1>
            <p className="note">These 24 words are your Loom identity. Anyone with them can read your encrypted messages.</p>
            <div className="mnemonic-grid" aria-label="24-word recovery phrase">
              {backupStep.words.map((word, index) => (
                <div className="mnemonic-word" key={`${index}-${word}`}>
                  <span className="word-index">{index + 1}.</span>
                  <span className="word-text">{word}</span>
                </div>
              ))}
            </div>
            <div className="recovery-actions">
              <button type="button" className="btn btn-secondary" onClick={() => {
                void copyTextToClipboard(backupStep.mnemonic).then(() => { setCopied(true); setTimeout(() => setCopied(false), 2000); });
              }}><Icon name="copy" size={17} /> {copied ? 'Copied!' : 'Copy words'}</button>
              <button type="button" className="btn btn-secondary" onClick={() => downloadTextFile(
                `Loom 24-word recovery phrase for @${backupStep.username}\nKeep this file private and offline.\n\n${backupStep.mnemonic}\n`,
                `loom-recovery-${backupStep.username}.txt`,
              )}><Icon name="download" size={17} /> Download</button>
            </div>
            <label className="auth-check">
              <input type="checkbox" checked={backupConfirmed} onChange={(e) => setBackupConfirmed(e.target.checked)} />
              <span>I saved my recovery phrase in a safe place and understand Loom cannot reset it.</span>
            </label>
            {(formError || session.error) && <div className="auth-error" role="alert"><Icon name="warning" /><span>{formError || session.error}</span></div>}
            <div style={{ display: 'flex', flexDirection: 'column', gap: '0.25rem' }}>
              <button type="button" className="btn btn-primary btn-block" disabled={!backupConfirmed || localBusy || session.busy} onClick={finishRegistration}>
                {(localBusy || session.busy) ? <span className="spinner" /> : null}
                {session.serverInfo?.registration === 'approval' ? 'Submit registration for approval' : 'Create Loom account'}
              </button>
              <button type="button" className="btn btn-text btn-block" disabled={localBusy || session.busy} onClick={() => setBackupStep(null)}>Back to details</button>
            </div>
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="auth-screen">
      <div className="auth-pattern" />
      <div className="auth-layout">
        <form className="auth-form" onSubmit={tab === 'signin' ? onSignInSubmit : onRegisterContinue}>
          <img id="logo" src={`${import.meta.env.BASE_URL}brand/loom-mark.svg`} alt="Loom logo" />
          <small style={{display:"block",textAlign:"center",marginBottom:"0.6rem",opacity:0.76}}>Loom Web · {__LOOM_VERSION__}</small>
          <h1>{tab === 'signin' ? 'Sign in to Loom' : 'Create your Loom account'}</h1>
          <p className="note">
            {tab === 'signin'
              ? `Self-hosted, end-to-end encrypted messaging on ${session.serverInfo?.domain || 'your Loom Node'}.`
              : 'Your keys are generated in this browser before anything is registered.'}
          </p>

          <div className="auth-tabs" role="tablist" aria-label="Authentication mode">
            <button type="button" role="tab" aria-selected={tab === 'signin'} className={tab === 'signin' ? 'active' : ''} onClick={() => { setTab('signin'); setFormError(null); }}>Sign in</button>
            <button type="button" role="tab" aria-selected={tab === 'register'} className={tab === 'register' ? 'active' : ''} disabled={registrationClosed} title={registrationClosed ? 'Registration is closed on this Node' : undefined} onClick={() => { setTab('register'); setFormError(null); }}>Create account</button>
          </div>

          {tab === 'register' && registrationClosed && (
            <div className="auth-error"><Icon name="lock" /><span>New account registration is closed on this Loom Node.</span></div>
          )}

          {tab === 'signin' && (
            <>
              <div className="auth-method-switch">
                <button type="button" className={method === 'words' ? 'active' : ''} onClick={() => { setMethod('words'); setFormError(null); }}>
                  <Icon name="key" size={17} /> 24 recovery words
                </button>
                <button type="button" className={method === 'link' ? 'active' : ''} onClick={() => { setMethod('link'); setFormError(null); }}>
                  <Icon name="qr" size={17} /> Link QR code
                </button>
              </div>
              <FormField label="Username" icon="user" autoComplete="username" autoCapitalize="none" spellCheck={false}
                value={username} onChange={(e) => setUsername(e.target.value)} required />
              <FormField label="Password" type={showPassword ? 'text' : 'password'} autoComplete="current-password"
                value={password} onChange={(e) => setPassword(e.target.value)} required minLength={10}
                trailing={
                  <button type="button" className="ui-icon-btn" style={{ width: '2.4rem', height: '2.4rem' }} onClick={() => setShowPassword((v) => !v)} aria-label={showPassword ? 'Hide password' : 'Show password'}>
                    <Icon name={showPassword ? 'eye-crossed' : 'eye'} size={19} />
                  </button>
                } />
              {method === 'words' ? (
                <>
                  <TextAreaField label="24-word recovery phrase" rows={4} value={mnemonic} onChange={(e) => setMnemonic(e.target.value)} spellCheck={false} autoCapitalize="none" required />
                  <div className="word-count-bar">
                    <span>{mnemonic.trim() ? mnemonic.trim().split(/\s+/).length : 0} / 24 words</span>
                    <button type="button" className="btn btn-text" style={{ minHeight: '1.75rem', padding: '0.1rem 0.5rem' }} onClick={() => {
                      void navigator.clipboard?.readText().then((text) => { if (text.trim()) setMnemonic(text.trim()); }).catch(() => setFormError('Clipboard access blocked. Paste with Ctrl+V / long-press into the field.'));
                    }}>Paste from clipboard</button>
                  </div>
                </>
              ) : (
                <>
                  <TextAreaField label="loom-device-link:… code" rows={3} value={linkQr} onChange={(e) => setLinkQr(e.target.value)} spellCheck={false} required />
                  <div className="file-picker-row" style={{ marginTop: '-0.25rem' }}>
                    <button type="button" className="btn btn-secondary" style={{ minHeight: '2.25rem', fontSize: '0.8125rem' }} onClick={() => qrFileRef.current?.click()}>
                      <Icon name="qr" size={17} /> Decode from QR screenshot
                    </button>
                    <span className="file-name-hint">From a linked phone or desktop</span>
                    <input ref={qrFileRef} type="file" accept="image/*" hidden onChange={(e) => { const f = e.target.files?.[0]; if (f) void decodeQrImage(f); e.target.value = ''; }} />
                  </div>
                </>
              )}
            </>
          )}

          {tab === 'register' && !registrationClosed && (
            <>
              <FormField label="Username (lowercase, 3–32 characters)" icon="user" autoComplete="username" autoCapitalize="none" spellCheck={false}
                value={username} onChange={(e) => setUsername(e.target.value)} required minLength={3} maxLength={32} />
              <FormField label="Display name" icon="edit" autoComplete="name"
                value={displayName} onChange={(e) => setDisplayName(e.target.value)} required maxLength={80} />
              <FormField label="Password (at least 12 characters)" type={showPassword ? 'text' : 'password'} autoComplete="new-password"
                value={password} onChange={(e) => setPassword(e.target.value)} required minLength={12} maxLength={256}
                trailing={
                  <button type="button" className="ui-icon-btn" style={{ width: '2.4rem', height: '2.4rem' }} onClick={() => setShowPassword((v) => !v)} aria-label={showPassword ? 'Hide password' : 'Show password'}>
                    <Icon name={showPassword ? 'eye-crossed' : 'eye'} size={19} />
                  </button>
                } />
              <FormField label="Confirm password" type={showPassword ? 'text' : 'password'} autoComplete="new-password"
                value={confirmPassword} onChange={(e) => setConfirmPassword(e.target.value)} required minLength={12} />
              <FormField label={`Device name (optional, default: this browser)`} icon="document"
                value={deviceName} onChange={(e) => setDeviceName(e.target.value)} maxLength={100} />
            </>
          )}

          <label className="auth-check">
            <input type="checkbox" checked={remember} onChange={(e) => setRemember(e.target.checked)} />
            <span>{remember ? 'Remember keys on this browser (IndexedDB). Uncheck to keep keys only until this tab closes.' : 'Session-only keys: you will sign in again after closing this tab.'}</span>
          </label>

          {(formError || session.error) && <div className="auth-error" role="alert"><Icon name="warning" /><span>{formError || session.error}</span></div>}

          <button type="submit" className="btn btn-primary btn-block" disabled={localBusy || session.busy || (tab === 'register' && registrationClosed)}>
            {(localBusy || session.busy) && <span className="spinner" />}
            {tab === 'signin' ? 'Sign in' : 'Continue'}
          </button>

          <button type="button" className="auth-node-badge" onClick={() => setShowNodeInfo(true)}>
            <span className="badge-left">
              <span className="verified-shield"><Icon name="shield-check" size={20} /></span>
              <span>
                <div className="badge-domain">{session.serverInfo?.domain || 'Connecting to Loom Node…'}</div>
                <div>{session.nodeVerified ? 'Verified Loom Node signature' : session.serverInfo ? 'Node signature unverified' : 'Checking server identity…'}</div>
              </span>
            </span>
            <Icon name="arrow-right" size={16} />
          </button>

          <div className="auth-footer-links">
            <button type="button" onClick={() => setShowForgot(true)}>Why recovery words?</button>
            <button type="button" onClick={() => setShowNodeInfo(true)}>Server details</button>
          </div>
        </form>
      </div>

      {showNodeInfo && <NodeInfoModal session={session} onClose={() => setShowNodeInfo(false)} />}
      {showForgot && (
        <Modal title="How Loom protects your identity" onClose={() => setShowForgot(false)} width="28rem" footer={
          <button type="button" className="btn btn-primary" onClick={() => setShowForgot(false)}>Got it</button>
        }>
          <div className="modal-section">
            <h4>Password + identity keys</h4>
            <p>Loom separates account login (username and password) from your end-to-end encryption identity (Ed25519 keys derived from 32-byte recovery entropy).</p>
          </div>
          <div className="modal-section">
            <h4>Why password alone is not enough</h4>
            <p>Your Loom Node never receives your identity private key. A new browser must prove it owns your identity either with your <strong>24 recovery words</strong> or a <strong>device-link QR code</strong> from an already linked Loom device. This is why Loom Web does not offer password-only login that cannot decrypt messages.</p>
          </div>
          <div className="modal-section">
            <h4>Where to find the link QR</h4>
            <p>In an already signed-in Loom device: open <strong>Settings → Linked devices / Link a device</strong>. You can also generate a link QR in Loom Web after signing in to link another device.</p>
          </div>
        </Modal>
      )}
    </div>
  );
}
