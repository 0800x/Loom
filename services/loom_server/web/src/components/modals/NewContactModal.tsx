import { useState, type FormEvent } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { errorText } from '../../lib/loom/session';
import { Icon } from '../ui/Icon';
import { FormField } from '../ui/FormField';
import { Modal } from '../ui/Modal';
import { Avatar } from '../ui/Avatar';

export function NewContactModal({ session, onClose, onOpened }: { session: LoomSession; onClose: () => void; onOpened: (conversationId: string) => void }) {
  const [address, setAddress] = useState('');
  const [search, setSearch] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setBusy(true);
    try {
      await session.addContact(address, true);
      onOpened(session.activeConversationId!);
      onClose();
    } catch (err) {
      setError(errorText(err));
    } finally {
      setBusy(false);
    }
  }

  async function openAddress(value: string) {
    setError(null);
    setBusy(true);
    try {
      const id = await session.openChatWith(value);
      onOpened(id);
      onClose();
    } catch (err) {
      setError(errorText(err));
    } finally {
      setBusy(false);
    }
  }

  const filteredContacts = session.contacts.filter((c) => {
    const q = search.trim().toLowerCase();
    return !q || c.displayName.toLowerCase().includes(q) || c.address.toLowerCase().includes(q);
  });

  return (
    <Modal title="New message or contact" subtitle="Resolve a Loom address to verify its encryption keys and start an end-to-end encrypted chat." onClose={onClose} width="30rem">
      <form onSubmit={submit}>
        <FormField label="Username or @user:domain" icon="user" value={address} onChange={(e) => setAddress(e.target.value)} autoCapitalize="none" spellCheck={false} required />
        {error && <div className="auth-error" role="alert"><Icon name="warning" /><span>{error}</span></div>}
        <div style={{ display: 'flex', gap: '0.5rem', marginBottom: '1rem' }}>
          <button type="submit" className="btn btn-primary" disabled={busy}>
            {busy ? <span className="spinner" /> : <Icon name="send" size={18} />} Add & message
          </button>
          <button type="button" className="btn btn-secondary" disabled={busy || !address.trim()} onClick={() => void openAddress(address)}>Open chat only</button>
        </div>
      </form>

      <div className="modal-section">
        <h4>Contacts ({session.contacts.length})</h4>
        {session.contacts.length > 0 && (
          <div className="search-input" style={{ marginBottom: '0.5rem' }}>
            <input placeholder="Filter contacts" value={search} onChange={(e) => setSearch(e.target.value)} aria-label="Filter contacts" />
          </div>
        )}
        {filteredContacts.length === 0 ? (
          <p style={{ fontSize: '0.875rem', color: 'var(--color-text-secondary)' }}>
            {session.contacts.length === 0 ? 'Contacts you add here are pinned with their verified Loom identity fingerprint. (Contact lists are stored locally per browser.)' : 'No matching contacts.'}
          </p>
        ) : filteredContacts.map((contact) => (
          <div className="contact-row" key={contact.address}>
            <Avatar name={contact.displayName} seed={contact.identityId} size={42} />
            <button type="button" className="contact-info" style={{ border: 0, background: 'transparent', textAlign: 'left', padding: 0 }} onClick={() => void openAddress(contact.address)}>
              <div className="contact-title">{contact.displayName}</div>
              <div className="contact-sub">{contact.address}</div>
            </button>
            <button type="button" className="ui-icon-btn" aria-label={`Remove ${contact.displayName}`} title="Remove contact" onClick={() => void session.removeContact(contact.address)}>
              <Icon name="delete" size={18} />
            </button>
          </div>
        ))}
      </div>

      <div className="modal-section">
        <button type="button" className="btn btn-text" onClick={() => { void session.openSavedMessages().then(() => { onOpened(session.activeConversationId!); onClose(); }); }}>
          <Icon name="bookmark" size={17} /> Open Saved Messages
        </button>
      </div>
    </Modal>
  );
}
