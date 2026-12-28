import { useState } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { copyTextToClipboard, downloadTextFile } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { Modal } from '../ui/Modal';

export function RecoveryRevealModal({ session, onClose }: { session: LoomSession; onClose: () => void }) {
  const [revealed, setRevealed] = useState(false);
  const [copied, setCopied] = useState(false);
  const mnemonic = revealed ? session.recoveryWords() : '';
  const words = mnemonic ? mnemonic.split(' ') : [];

  return (
    <Modal title="Recovery phrase" subtitle="24-word Loom Identity v1 entropy — the root of your Saved Messages key and device signing." onClose={onClose} width="32rem">
      {!revealed ? (
        <>
          <div className="security-callout">
            <strong>Anyone with these 24 words can impersonate your Loom identity and decrypt Saved Messages.</strong> Never share them with an operator, website or support agent. Loom staff never ask for them.
          </div>
          <button type="button" className="btn btn-primary btn-block" onClick={() => setRevealed(true)}>
            <Icon name="eye" size={18} /> Reveal my recovery words
          </button>
        </>
      ) : (
        <>
          <div className="mnemonic-grid">
            {words.map((w, i) => (
              <div className="mnemonic-word" key={i}><span className="word-index">{i + 1}.</span><span className="word-text">{w}</span></div>
            ))}
          </div>
          <div className="recovery-actions">
            <button type="button" className="btn btn-secondary" onClick={() => void copyTextToClipboard(mnemonic).then(() => { setCopied(true); setTimeout(() => setCopied(false), 2000); })}>
              <Icon name="copy" size={16} /> {copied ? 'Copied' : 'Copy words'}
            </button>
            <button type="button" className="btn btn-secondary" onClick={() => downloadTextFile(mnemonic + '\n', 'loom-24-word-recovery.txt')}>
              <Icon name="download" size={16} /> Download text file
            </button>
          </div>
        </>
      )}
    </Modal>
  );
}
