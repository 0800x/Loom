import { FormatInput, LinkifiedText } from './Format';
import { GroupQueue } from './Player';
import { MediaStudio } from './MediaStudio';
import { Recorder } from './Recorder';
import { GroupRoom } from './Room';
import { useEffect, useRef, useState } from 'react';
import { withMLS } from '../../lib/loom/mls';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { Modal } from '../ui/Modal';
import { Icon } from '../ui/Icon';
import { MediaAttachment } from './MediaAttachment';

export function NewGroup({ session, close }: { session: LoomSession; close: () => void }) {
  const [busy, set] = useState(false),
    [error, fail] = useState('');
  return (
    <Modal title="New group" onClose={close}>
      <form
        className="vault"
        onSubmit={async (e) => {
          e.preventDefault();
          const fields = new FormData(e.currentTarget);
          set(true);
          try {
            const title = String(fields.get('name')).trim();
            if (!title) throw Error('Enter a group name');
            const id = await withMLS(session, (m) =>
              m.create(
                title,
                String(fields.get('peers'))
                  .split(/[,\s]+/)
                  .filter(Boolean),
              ),
            );
            await session.syncNow();
            await session.selectConversation(id);
            close();
          } catch (e) {
            fail(String(e));
          } finally {
            set(false);
          }
        }}
      >
        <input required name="name" placeholder="Group name" maxLength={100} />
        <input name="peers" placeholder="Usernames, separated by commas" />
        <p>Members need an MLS device registered on this server.</p>
        <button className="btn btn-primary" disabled={busy}>
          {busy ? 'Creating…' : 'Create group'}
        </button>
        <p role="alert">{error}</p>
      </form>
    </Modal>
  );
}
export function GroupChat({ session, id, query }: { query: string; session: LoomSession; id: string }) {
  const [items, set] = useState<VisibleMessage[]>([]),
    [error, fail] = useState(''),
    [busy, wait] = useState(false);
  const [text, write] = useState(''),
    [file, pick] = useState<File | null>(null);
  const pane = useRef<HTMLDivElement>(null);
  async function refresh() {
    try {
      const entries = await withMLS(session, (m) => m.sync(id));
      const el = pane.current,
        follow = !el || el.scrollHeight - el.scrollTop - el.clientHeight < 80;
      set((prev) =>
        prev.at(-1)?.serverOrder === entries.at(-1)?.seq
          ? prev
          : entries.map((e) => ({
              id: String(e.seq),
              clientId: String(e.seq),
              conversationId: id,
              senderAddress: e.name,
              serverOrder: e.seq,
              createdAt: e.date,
              sortTime: Date.parse(e.date),
              type: 'text',
              replyToMessageId: null,
              content: e.doc,
              readable: true,
              outgoing: e.own,
              delivery: 'sent',
              reactions: [],
              ownReaction: null,
              edited: false,
            })),
      );
      if (follow)
        requestAnimationFrame(() => {
          if (el) el.scrollTop = el.scrollHeight;
        });
    } catch (e) {
      fail(String(e));
    }
  }
  useEffect(() => {
    let live = true,
      timer = 0;
    async function poll() {
      if (!document.hidden) await refresh();
      if (live) timer = window.setTimeout(poll, 4000);
    }
    void poll();
    return () => {
      live = false;
      clearTimeout(timer);
    };
  }, [id]);
  return (
    <>
      <GroupRoom id={id} session={session} />
      <div className="messages-pane" ref={pane}>
        <div className="messages-inner">
          <div className="date-divider">MLS · Encrypted group</div>
          {items
            .filter((m) => !query || m.content.text?.toLowerCase().includes(query.toLowerCase()))
            .map((m) => (
              <div key={m.id} className={'message-row group-end' + (m.outgoing ? ' own' : '')}>
                <div className="bubble">
                  {!m.outgoing && <strong>{m.senderAddress}</strong>}
                  {m.content.attachment && (
                    <GroupQueue.Provider value={items}>
                      <MediaAttachment message={m} session={session} />
                    </GroupQueue.Provider>
                  )}
                  <LinkifiedText text={m.content.text} />
                  <time className="message-meta">
                    {new Date(m.createdAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                  </time>
                </div>
              </div>
            ))}
        </div>
      </div>
      <div className="composer-dock">
        <div className="composer">
          {error && (
            <button
              className="menu-item"
              role="alert"
              onClick={() => {
                fail('');
                void refresh();
              }}
            >
              {error} · Retry
            </button>
          )}
          {file && (
            <MediaStudio
              file={file}
              close={() => pick(null)}
              send={async (f, caption, progress) => {
                await session.sendFile(id, f, caption, null, progress);
                pick(null);
                await refresh();
              }}
            />
          )}
          <form
            className="composer-main"
            onSubmit={async (e) => {
              e.preventDefault();
              if (busy || file || !text.trim()) return;
              wait(true);
              fail('');
              try {
                await withMLS(session, (m) => m.send(id, { text: text.trim() }));
                write('');
                pick(null);
                await refresh();
              } catch (e) {
                fail(String(e));
              } finally {
                wait(false);
              }
            }}
          >
            <label className="ui-icon-btn">
              <Icon name="attach" />
              <input
                hidden
                type="file"
                disabled={busy}
                onChange={(e) => {
                  pick(e.target.files?.[0] || null);
                  e.target.value = '';
                }}
              />
            </label>
            <FormatInput
              write={write}
              rows={1}
              dir="auto"
              value={text}
              placeholder="Message"
              aria-label="Group message"
              disabled={busy}
              onChange={(e) => write(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) {
                  e.preventDefault();
                  e.currentTarget.form?.requestSubmit();
                }
              }}
            />
            {!text.trim() ? (
              <Recorder choose={(fs) => pick(fs[0])} error={fail} />
            ) : (
              <button className="send-button" disabled={busy} aria-label="Send group message">
                <Icon name="send" />
              </button>
            )}
          </form>
        </div>
      </div>
    </>
  );
}
