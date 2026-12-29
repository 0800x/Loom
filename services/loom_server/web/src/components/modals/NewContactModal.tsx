import { useState, type FormEvent } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { errorText } from '../../lib/loom/session';
import { Icon } from '../ui/Icon';
import { FormField } from '../ui/FormField';
import { Modal } from '../ui/Modal';
import { Avatar } from '../ui/Avatar';

export function NewContactModal({
  contactsOnly,
  session,
  onClose,
  onOpened,
}: {
  contactsOnly?: boolean;
  session: LoomSession;
  onClose: () => void;
  onOpened: (conversationId: string) => void;
}) {
  const [adding, add] = useState(!contactsOnly);
  const [alias, setAlias] = useState('');
  const [address, setAddress] = useState('');
  const [search, setSearch] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function submit(e: FormEvent) {
    e.preventDefault();
    setError(null);
    setBusy(true);
    try {
      await session.addContact(address, true, alias);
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

  const filteredContacts = session.contacts
    .slice()
    .sort((a, b) => a.displayName.localeCompare(b.displayName))
    .filter((c) => {
      const q = search.trim().replace(/^@/, '').toLowerCase();
      return !q || c.displayName.toLowerCase().includes(q) || c.address.toLowerCase().includes(q);
    });

  return (
    <Modal title={contactsOnly ? 'Contacts' : 'New message or contact'} onClose={onClose} width="30rem">
      <section className="contact-directory">
        {contactsOnly && (
          <button className="menu-item" onClick={() => add(!adding)}>
            <Icon name={adding ? 'close' : 'add-user'} />
            {adding ? 'Cancel' : 'Add contact'}
          </button>
        )}
        {adding && (
          <form onSubmit={submit}>
            <FormField
              label="Username or @user:domain"
              icon="user"
              value={address}
              onChange={(e) => setAddress(e.target.value)}
              autoCapitalize="none"
              spellCheck={false}
              required
            />
            <FormField
              label="Contact name"
              icon="user"
              dir="auto"
              maxLength={80}
              value={alias}
              onChange={(e) => setAlias(e.target.value)}
            />
            {error && (
              <div className="auth-error" role="alert">
                <Icon name="warning" />
                <span>{error}</span>
              </div>
            )}
            <div style={{ display: 'flex', gap: '0.5rem', marginBottom: '1rem' }}>
              <button type="submit" className="btn btn-primary" disabled={busy}>
                {busy ? <span className="spinner" /> : <Icon name="send" size={18} />} Add & message
              </button>
              <button
                type="button"
                className="btn btn-secondary"
                disabled={busy || !address.trim()}
                onClick={() => void openAddress(address)}
              >
                Open chat only
              </button>
            </div>
          </form>
        )}
      </section>

      <div className="modal-section">
        <h4>Contacts ({session.contacts.length})</h4>
        {session.contacts.length > 0 && (
          <div className="search-input" style={{ marginBottom: '0.5rem' }}>
            <input
              placeholder="Filter contacts"
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              aria-label="Filter contacts"
            />
          </div>
        )}
        {filteredContacts.length === 0 ? (
          <p style={{ fontSize: '0.875rem', color: 'var(--color-text-secondary)' }}>
            {session.contacts.length === 0
              ? 'Contacts you add here are pinned with their verified Loom identity fingerprint. (Contact lists are stored locally per browser.)'
              : 'No matching contacts.'}
          </p>
        ) : (
          filteredContacts.map((contact, i) => (
            <div key={contact.address}>
              {(!i ||
                filteredContacts[i - 1].displayName[0]?.toUpperCase() !==
                  contact.displayName[0]?.toUpperCase()) && (
                <h4 className="letter">{contact.displayName[0]?.toUpperCase()}</h4>
              )}
              <div className="contact-row">
                <Avatar name={contact.displayName} seed={contact.identityId} size={42} />
                <button
                  type="button"
                  className="contact-info"
                  style={{ border: 0, background: 'transparent', textAlign: 'left', padding: 0 }}
                  onClick={() => void openAddress(contact.address)}
                >
                  <div className="contact-title">{contact.displayName}</div>
                  <div className="contact-sub">{contact.address}</div>
                </button>
                <button
                  type="button"
                  className="ui-icon-btn"
                  aria-label={`Remove ${contact.displayName}`}
                  title="Remove contact"
                  onClick={() => void session.removeContact(contact.address)}
                >
                  <Icon name="delete" size={18} />
                </button>
              </div>
            </div>
          ))
        )}
      </div>

      <div className="modal-section">
        <button
          type="button"
          className="btn btn-text"
          onClick={() => {
            void session.openSavedMessages().then(() => {
              onOpened(session.activeConversationId!);
              onClose();
            });
          }}
        >
          <Icon name="bookmark" size={17} /> Open Saved Messages
        </button>
      </div>
    </Modal>
  );
}
