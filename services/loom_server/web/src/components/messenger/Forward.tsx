import { useState } from 'react';
import { Modal } from '../ui/Modal';
import { Avatar } from '../ui/Avatar';
import { attachmentFile } from './MediaAttachment';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { withMLS } from '../../lib/loom/mls';
export function Forward({
  session,
  messages,
  close,
  done,
}: {
  session: LoomSession;
  messages: VisibleMessage[];
  close: () => void;
  done: () => void;
}) {
  const [query, search] = useState(''),
    [progress, advance] = useState(0),
    [busy, wait] = useState(false),
    [error, fail] = useState(''),
    [target, choose] = useState('');
  async function send() {
    wait(true);
    fail('');
    try {
      for (let i = progress; i < messages.length; i++) {
        const m = messages[i];
        if (m.content.attachment) await session.sendFile(target, await attachmentFile(m, session), m.content.text);
        else if (session.conversations.find((c) => c.id === target)?.kind === 'group')
          await withMLS(session, (mls) => mls.send(target, { text: m.content.text, forwarded: true }));
        else await session.sendText(target, m.content.text);
        advance(i + 1);
      }
      session.setNotice('Forwarded');
      done();
    } catch (e) {
      fail(String(e));
    } finally {
      wait(false);
    }
  }
  return (
    <Modal
      title={'Forward · ' + messages.length}
      onClose={() => {
        if (!busy) close();
      }}
      footer={
        <button disabled={!target || busy} className="btn btn-primary" onClick={send}>
          {busy ? progress + ' / ' + messages.length : 'Forward'}
        </button>
      }
    >
      <div className="search-input">
        <input placeholder="Search chats" value={query} onChange={(e) => search(e.target.value)} />
      </div>
      {error && <p role="alert">{error}</p>}
      {session.chatList(query, 'all').map((c) => (
        <button
          key={c.id}
          disabled={busy || progress > 0}
          aria-pressed={c.id === target}
          className={'chat-row ' + (c.id === target ? 'active' : '')}
          onClick={() => choose(c.id)}
        >
          <Avatar seed={c.id} name={c.title} kind={c.kind} size={40} />
          {c.title}
        </button>
      ))}
    </Modal>
  );
}
