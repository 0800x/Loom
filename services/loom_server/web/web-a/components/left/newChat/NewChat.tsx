// Adapted from Ajaxy/telegram-tt@205684bc NewChatStep1 and NewChatStep2, GPL-3.0-or-later.
// Loom resolves selected device addresses through its own MLS session.
import { useState } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import { Avatar } from '../../../../src/components/ui/Avatar';
import type { LoomSession } from '../../../../src/lib/loom/session';
import { withMLS } from '../../../../src/lib/loom/mls';
import useHistoryBack from '../../../hooks/useHistoryBack';
import './NewChat.scss';

export function NewGroup({ session, close }: { session: LoomSession; close: () => void }) {
  const [picked, pick] = useState<string[]>([]);
  const [query, filter] = useState('');
  const [title, rename] = useState('');
  const [next, advance] = useState(false);
  const [error, fail] = useState('');
  const [busy, wait] = useState(false);
  const contacts = session.contacts;
  const displayed = contacts.filter((c) =>
    [c.address, c.displayName].some((s) => s.toLowerCase().includes(query.trim().toLowerCase())),
  );
  const byAddress = new Map(contacts.map((c) => [c.address, c]));
  function toggle(address: string) {
    pick((p) => (p.includes(address) ? p.filter((a) => a !== address) : [...p, address]));
    filter('');
  }
  function back() {
    if (busy) return;
    fail('');
    if (next) advance(false);
    else close();
  }
  useHistoryBack({ isActive: true, onBack: close });
  useHistoryBack({ isActive: next, onBack: back });
  async function submit() {
    if (busy) return;
    fail('');
    if (!next) {
      const typed = query
        .trim()
        .split(/[,،\s]+/)
        .filter(Boolean);
      const members = Array.from(new Set([...picked, ...typed]));
      if (!members.length) return fail('Select a contact or enter a username.');
      pick(members);
      filter('');
      advance(true);
      return;
    }
    if (!title.trim()) return;
    wait(true);
    try {
      const id = await withMLS(session, (m) => m.create(title.trim(), picked));
      await session.syncNow();
      await session.selectConversation(id);
      close();
    } catch (e) {
      fail(String(e));
    } finally {
      wait(false);
    }
  }
  const peers = next ? picked : displayed.map((c) => c.address);
  return (
    <form
      className="NewChat"
      onSubmit={(e) => {
        e.preventDefault();
        void submit();
      }}
      onKeyDown={(e) => {
        if (e.key === 'Escape') {
          e.stopPropagation();
          back();
        }
      }}
    >
      <div className="left-header">
        <button type="button" className="ui-icon-btn" aria-label="Back" onClick={back} disabled={busy}>
          <Icon name="arrow-left" />
        </button>
        <h3>{next ? 'New group' : 'Add members'}</h3>
      </div>
      <div className={'NewChat-inner step-' + (next ? 2 : 1)} key={String(next)}>
        {next ? (
          <>
            <Avatar name={title || 'Group'} kind={title.trim() ? 'direct' : 'group'} size={92} />
            <input
              autoFocus
              placeholder="Group name"
              maxLength={100}
              dir="auto"
              value={title}
              onChange={(e) => rename(e.target.value)}
            />
            <h3 className="chat-members-heading">
              {picked.length} {picked.length === 1 ? 'member' : 'members'}
            </h3>
          </>
        ) : (
          <div className="new-group-picker">
            {picked.map((a) => (
              <button type="button" key={a} className="new-group-chip" onClick={() => toggle(a)}>
                <bdi>{byAddress.get(a)?.displayName || a}</bdi>
                <Icon name="close" size={16} />
              </button>
            ))}
            <input
              id="new-group-picker-search"
              autoFocus
              autoComplete="off"
              dir="auto"
              placeholder="Usernames, separated by commas"
              value={query}
              onChange={(e) => filter(e.target.value)}
            />
          </div>
        )}
        {error && (
          <div role="alert" className="error">
            {error}
          </div>
        )}
        <div className="chat-members-list custom-scroll">
          {peers.map((a) => {
            const name = byAddress.get(a)?.displayName || a;
            const row = (
              <>
                <Avatar name={name} image={session.peerPhoto(a)} size={42} />
                <span>
                  <bdi>{name}</bdi>
                  {name !== a && <small>{a}</small>}
                </span>
              </>
            );
            return next ? (
              <div key={a} className="member">
                {row}
              </div>
            ) : (
              <button
                type="button"
                className="member"
                key={a}
                aria-pressed={picked.includes(a)}
                onClick={() => toggle(a)}
              >
                {row}
                <Icon name={picked.includes(a) ? 'check' : 'user'} />
              </button>
            );
          })}
        </div>
      </div>
      <button
        className="group-continue"
        disabled={busy || (next && !title.trim())}
        aria-label={next ? 'Create group' : 'Continue to group name'}
      >
        {busy ? <span className="spinner" /> : <Icon name={next ? 'check' : 'arrow-right'} size={24} />}
      </button>
    </form>
  );
}
