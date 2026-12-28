import { useEffect, useState } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { errorText } from '../../lib/loom/session';
import { copyTextToClipboard } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { Modal } from '../ui/Modal';

export function LinkDeviceModal({ session, onClose }: { session: LoomSession; onClose: () => void }) {
  const [invite, setInvite] = useState<{ qrText: string; qrDataUrl: string; expiresAt: string } | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);
  const [remaining, setRemaining] = useState(0);

  async function generate() {
    setBusy(true);
    setError(null);
    try {
      const next = await session.createLinkInvitation();
      setInvite(next);
      setRemaining(Math.max(0, Math.floor((Date.parse(next.expiresAt) - Date.now()) / 1000)));
    } catch (err) {
      setError(errorText(err));
    } finally {
      setBusy(false);
    }
  }

  useEffect(() => { void generate(); }, []);
  useEffect(() => {
    const timer = setInterval(() => {
      if (invite) setRemaining(Math.max(0, Math.floor((Date.parse(invite.expiresAt) - Date.now()) / 1000)));
    }, 1000);
    return () => clearInterval(timer);
  }, [invite]);

  return (
    <Modal title="Link a device" subtitle="Generate a short-lived Loom device-link QR so another Loom browser, phone or desktop can join this account." onClose={onClose} width="29rem">
      <div className="modal-section">
        <p>
          On a new Loom Web browser choose <strong>Sign in → Link QR code</strong> and scan or paste this code. On Loom mobile/desktop use its QR device-link scanner.
          The link package is encrypted with a separate secret in the QR before your Node sees it and expires after 5 minutes.
        </p>
      </div>
      {invite ? (
        <div className="qr-box">
          <img src={invite.qrDataUrl} alt="Loom device-link QR code" />
          <div className="qr-expiry">{remaining > 0 ? `Expires in ${Math.floor(remaining / 60)}:${String(remaining % 60).padStart(2, '0')}` : 'Expired — refresh to generate a new QR'}</div>
        </div>
      ) : (
        <div className="image-placeholder" style={{ margin: '0 auto', width: '15rem', height: '15rem' }}>{busy ? <span className="spinner spinner-dark" /> : 'Generating…'}</div>
      )}
      {error && <div className="auth-error" role="alert"><Icon name="warning" /><span>{error}</span></div>}
      {invite && (
        <div className="modal-section">
          <h4>Link code (for Web sign-in)</h4>
          <div className="code-box" style={{ maxHeight: '5.5rem', overflowY: 'auto' }}>{invite.qrText}</div>
        </div>
      )}
      <div style={{ display: 'flex', flexWrap: 'wrap', gap: '0.5rem' }}>
        <button type="button" className="btn btn-primary" disabled={!invite || remaining <= 0} onClick={() => {
          if (invite) void copyTextToClipboard(invite.qrText).then(() => { setCopied(true); setTimeout(() => setCopied(false), 2000); });
        }}><Icon name="copy" size={16} /> {copied ? 'Copied link code' : 'Copy link code'}</button>
        <button type="button" className="btn btn-secondary" disabled={busy} onClick={() => void generate()}>New QR</button>
      </div>
    </Modal>
  );
}
