// Adapted from Ajaxy/telegram-tt@205684bc src/components/left/main/ContactList.tsx
// and src/components/ui/FloatingActionButton.tsx. GPL-3.0-or-later.
import { memo, useCallback, useMemo, useRef } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import { Avatar } from '../../../../src/components/ui/Avatar';
import type { StoredContact } from '../../../../src/lib/loom/storage';
import { contactIndex } from './contactIndex';
import './ContactList.scss';

type OwnProps = {
  contacts: StoredContact[];
  filter: string;
  busy: boolean;
  onOpen: (address: string) => void;
  onRemove: (address: string) => void;
  onAdd?: () => void;
};

const ContactList = ({ contacts, filter, busy, onOpen, onRemove, onAdd }: OwnProps) => {
  const list = useRef<HTMLDivElement>(null);
  const groups = useMemo(() => contactIndex(contacts, filter), [contacts, filter]);
  const handleClick = useCallback((address: string) => {
    if (!busy) onOpen(address);
  }, [busy, onOpen]);

  return (
    <div className="ContactList">
      <div className="contact-results custom-scroll" ref={list} onKeyDown={event => {
        if (event.key !== 'ArrowUp' && event.key !== 'ArrowDown') return;
        const rows = [...event.currentTarget.querySelectorAll<HTMLButtonElement>('.contact-info')];
        const index = rows.indexOf(event.target as HTMLButtonElement);
        if (index < 0) return;
        event.preventDefault();
        if (event.key === 'ArrowUp' && index === 0) {
          list.current?.closest('.contact-browser')?.querySelector<HTMLInputElement>('.SearchInput input')?.focus();
        } else {
          rows[index + (event.key === 'ArrowDown' ? 1 : -1)]?.focus();
        }
      }}>
        {groups.size ? [...groups].map(([initial, section]) => (
          <section key={initial} aria-label={initial}>
            <h4 className="letter">{initial}</h4>
            {section.map(contact => (
              <div key={contact.address} className="contact-row contact-list-item">
                <button type="button" className="contact-info" disabled={busy}
                  onClick={() => handleClick(contact.address)}>
                  <Avatar name={contact.displayName} seed={contact.identityId} size={44} />
                  <span className="contact-label">
                    <span className="contact-title" dir="auto">{contact.displayName}</span>
                    <span className="contact-sub" dir="ltr">{contact.address}</span>
                  </span>
                </button>
                <button type="button" className="ui-icon-btn" disabled={busy}
                  aria-label={`Remove ${contact.displayName}`} title="Remove contact"
                  onClick={() => onRemove(contact.address)}>
                  <Icon name="delete" size={18} />
                </button>
              </div>
            ))}
          </section>
        )) : (
          <p className="no-results" dir="auto">
            {contacts.length ? 'No matching contacts.' : 'Add a contact by Loom address. Contacts are saved in this browser.'}
          </p>
        )}
      </div>
      {groups.size > 1 && (
        <nav className="contact-index custom-scroll" aria-label="Contact initials">
          {[...groups.keys()].map((initial, index) => (
            <button type="button" key={initial} aria-label={`Jump to ${initial}`} onClick={() => {
              const group = list.current?.children[index];
              group?.querySelector<HTMLButtonElement>('.contact-info')?.focus({ preventScroll: true });
              group?.scrollIntoView({ block: 'nearest' });
            }}>{initial}</button>
          ))}
        </nav>
      )}
      {onAdd && (
        <button type="button" className="FloatingActionButton revealed" aria-label="Add contact"
          disabled={busy} onClick={onAdd}>
          <Icon name="add-user" size={24} />
        </button>
      )}
    </div>
  );
};
export default memo(ContactList);
