import { Dictation } from '../../speech/Dictation';
import { groupMessages } from '../../../web-a/components/middle/helpers/groupMessages';
import { SenderGroupContainer } from '../../../web-a/components/middle/message/SenderGroupContainer';
import { FormatInput } from './Format';
import { GroupQueue } from './Player';
import { MediaStudio } from './MediaStudio';
import { Recorder } from './Recorder';
import { GroupRoom } from './Room';
import { useEffect, useRef, useState } from 'react';
import { withMLS } from '../../lib/loom/mls';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { Modal } from '../ui/Modal';
import { Icon } from '../ui/Icon';

export function NewGroup({ session, close }: { session: LoomSession; close: () => void }) {
  const [picked, pick] = useState<string[]>([]);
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
                [...picked, String(fields.get('peers'))]
                  .join(',')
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
        {session.contacts.length > 0 && (
          <div className="group-picker">
            {session.contacts.map((c) => (
              <button
                type="button"
                className="menu-item"
                key={c.address}
                aria-pressed={picked.includes(c.address)}
                onClick={() =>
                  pick((p) => (p.includes(c.address) ? p.filter((a) => a !== c.address) : [...p, c.address]))
                }
              >
                <Icon name={picked.includes(c.address) ? 'check' : 'user'} />
                <bdi>{c.displayName}</bdi>
              </button>
            ))}
          </div>
        )}
        <p>Members need an MLS device registered on this server.</p>
        <button className="btn btn-primary" disabled={busy}>
          {busy ? 'Creating…' : 'Create group'}
        </button>
        <p role="alert">{error}</p>
      </form>
    </Modal>
  );
}
export function GroupChat({
  session,
  id,
  items,
  set,
  displayed,
  pane,
  highlight,
}: {
  session: LoomSession;
  id: string;
  items: VisibleMessage[];
  set: React.Dispatch<React.SetStateAction<VisibleMessage[]>>;
  displayed: VisibleMessage[];
  pane: React.RefObject<HTMLDivElement | null>;
  highlight: string | null;
}) {
  const [error, fail] = useState(''),
    [busy, wait] = useState(false);
  const [text, write] = useState(''),
    [files, pick] = useState<File[]>([]);
  const file = files[0];
  const [below, showBelow] = useState(false);
  const mounted = useRef(false);
  const last = useRef(0);
  useEffect(() => {
    if (items.length) session.previewGroup(id, items.at(-1));
  }, [session, id, items]);
  async function refresh() {
    try {
      const entries = await withMLS(session, (m) => m.sync(id));
      if (!mounted.current) return;
      last.current = entries.at(-1)?.seq ?? 0;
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
    mounted.current = true;
    let timer = 0,
      running = false,
      idle = 0;
    async function poll() {
      clearTimeout(timer);
      if (running || document.hidden || !navigator.onLine || !mounted.current) return;
      running = true;
      const before = last.current;
      try {
        await refresh();
      } finally {
        running = false;
      }
      idle = before === last.current ? Math.min(idle + 1, 5) : 0;
      if (mounted.current) timer = window.setTimeout(poll, 1200 + idle * 600);
    }
    const resume = () => {
      idle = 0;
      void poll();
    };
    document.addEventListener('visibilitychange', resume);
    window.addEventListener('online', resume);
    void poll();
    return () => {
      mounted.current = false;
      window.removeEventListener('online', resume);
      document.removeEventListener('visibilitychange', resume);
      clearTimeout(timer);
    };
  }, [id]);
  return (
    <>
      <GroupRoom id={id} session={session} />
      <div
        className="messages-pane"
        ref={pane}
        onScroll={(e) => {
          const el = e.currentTarget;
          showBelow(el.scrollHeight - el.scrollTop - el.clientHeight > 180);
        }}
      >
        <div className="messages-inner">
          {!displayed.length && (
            <div className="date-divider">
              {items.length ? 'No messages match your search' : 'MLS · Encrypted group'}
            </div>
          )}
          <GroupQueue.Provider value={items}>
            {groupMessages(displayed).map((g) => (
              <SenderGroupContainer {...g} key={g.messages[0].id} session={session} highlight={highlight} />
            ))}
          </GroupQueue.Provider>
        </div>
      </div>
      {below && (
        <button
          className="scroll-down-fab"
          aria-label="Latest group messages"
          onClick={() => {
            const el = pane.current;
            if (el) el.scrollTop = el.scrollHeight;
          }}
        >
          <Icon name="arrow-down" />
        </button>
      )}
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
              file={file} files={files} update={pick}
              close={() => pick([])}
              send={async (f, caption, progress, signal, album) => {
                await session.sendFile(id, f, caption, null, progress, signal, album);
                void refresh();
              }}
            />
          )}
          <form hidden={!!file} className="composer-main"
            onSubmit={async (e) => {
              e.preventDefault();
              if (busy || file || !text.trim()) return;
              const submitted = text;
              write('');
              wait(true);
              fail('');
              try {
                await withMLS(session, (m) => m.send(id, { text: submitted.trim() }));
                pick([]);
                await refresh();
              } catch (e) {
                write(current => current || submitted);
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
                type="file" multiple
                disabled={busy}
                onChange={(e) => {
                  pick(Array.from(e.target.files || []));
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
              onChange={(e) => write(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) {
                  e.preventDefault();
                  e.currentTarget.form?.requestSubmit();
                }
              }}
            />
            {!file && <Dictation key={id} insert={part => write(t => [t, part].filter(Boolean).join(' ').slice(0, 32000))} />}
            {!text.trim() ? (
              <Recorder choose={(fs) => pick(Array.from(fs))} error={fail} />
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
