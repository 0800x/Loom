import { SearchInput } from '../../../web-a/components/ui/SearchInput';
import { useState, type FormEvent } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { errorText } from '../../lib/loom/session';
import { Icon } from '../ui/Icon';
import { FormField } from '../ui/FormField';
import { Modal } from '../ui/Modal';
import ContactList from '../../../web-a/components/left/main/ContactList';
import useHistoryBack from '../../../web-a/hooks/useHistoryBack';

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

  useHistoryBack({ isActive: Boolean(contactsOnly && adding), onBack: () => add(false) });

  async function submit(e: FormEvent) {
    e.preventDefault();
    if (busy || !address.trim()) return;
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

  async function removeAddress(value: string) {
    setError(null);
    setBusy(true);
    try {
      await session.removeContact(value);
    } catch (err) {
      setError(errorText(err));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Modal title={contactsOnly ? 'Contacts' : 'New message or contact'} onClose={onClose} width="30rem">
      {adding && <section className="contact-directory">
        {contactsOnly && (
          <button className="menu-item" onClick={() => add(false)} disabled={busy}>
            <Icon name="close" /> Cancel
          </button>
        )}
        <form onSubmit={submit}>
            <FormField
              label="Username or @user:domain"
              icon="user"
              value={address}
              onChange={(e) => setAddress(e.target.value)}
              autoFocus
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
      </section>}
      {error && (
        <div className="auth-error" role="alert">
          <Icon name="warning" />
          <span>{error}</span>
        </div>
      )}
      {(!contactsOnly || !adding) && (
        <div className="modal-section contact-browser">
          <h4>Contacts ({session.contacts.length})</h4>
          {session.contacts.length > 0 && (
            <SearchInput placeholder="Filter contacts" value={search} onChange={setSearch}
              resultsItemSelector=".contact-browser .contact-info:not(:disabled)" />
          )}
          <ContactList contacts={session.contacts} filter={search} busy={busy}
            onOpen={openAddress} onRemove={removeAddress}
            onAdd={contactsOnly ? () => { setError(null); add(true); } : undefined} />
        </div>
      )}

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
