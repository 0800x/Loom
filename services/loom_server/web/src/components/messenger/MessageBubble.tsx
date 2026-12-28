import { useEffect, useRef, useState, type MouseEvent } from 'react';
import { createPortal } from 'react-dom';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { isSameDay, formatBubbleTime, copyTextToClipboard } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { MediaAttachment, LocationAttachment } from './MediaAttachment';

const QUICK_EMOJI = ['😱', '❤️', '👍', '👎', '🔥', '🥰', '👏'];

function LinkifiedText({ text }: { text: string }) {
  const parts = text.split(/(https?:\/\/[^\s<>]+)/gi);
  return (
    <div dir="auto" className="bubble-text">
      {parts.map((part, index) =>
        /^https?:\/\//i.test(part) ? (
          <a key={index} href={part} target="_blank" rel="noopener noreferrer">
            {part}
          </a>
        ) : (
          <span key={index}>{part}</span>
        ),
      )}
    </div>
  );
}

export function DeliveryTick({ delivery }: { delivery: VisibleMessage['delivery'] }) {
  if (delivery === 'queued' || delivery === 'sending')
    return (
      <span className="meta-tick" title={delivery === 'sending' ? 'Sending' : 'Queued on this device'}>
        <Icon name="clock" size={14} />
      </span>
    );
  if (delivery === 'failed')
    return (
      <span className="meta-tick" style={{ color: 'var(--color-critical)' }} title="Failed to send">
        <Icon name="warning" size={14} />
      </span>
    );
  if (delivery === 'sent')
    return (
      <span className="meta-tick" title="Accepted by Loom Node">
        <Icon name="check" size={14} />
      </span>
    );
  return (
    <span
      className={`meta-tick ${delivery === 'read' ? 'read' : ''}`}
      title={delivery === 'read' ? 'Read by recipient' : 'Delivered to recipient device'}
    >
      <Icon name="message-read" size={15} />
    </span>
  );
}

export function MessageBubble({
  message,
  next,
  session,
  onReply,
  onEdit,
  onDelete,
  onScrollToClient,
  pinned,
  togglePin,
  selected,
  selecting,
  toggleSelect,
  forward,
  highlighted,
}: {
  message: VisibleMessage;
  next?: VisibleMessage;
  session: LoomSession;
  pinned: boolean;
  togglePin: () => void;
  selected: boolean;
  selecting: boolean;
  toggleSelect: () => void;
  forward: () => void;
  onReply: (message: VisibleMessage) => void;
  onEdit: (message: VisibleMessage) => void;
  onDelete: (message: VisibleMessage) => void;
  onScrollToClient: (key: string) => void;
  highlighted: boolean;
}) {
  const [menuPos, setMenuPos] = useState<{ x: number; y: number } | null>(null);
  const menuRef = useRef<HTMLDivElement>(null);
  const groupEnd = !next || next.outgoing !== message.outgoing || !isSameDay(message.createdAt, next.createdAt);

  useEffect(() => {
    if (!menuPos) return;
    const close = (e: Event) => {
      if (menuRef.current && e.target instanceof Node && menuRef.current.contains(e.target)) return;
      setMenuPos(null);
    };
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setMenuPos(null);
    };
    const timer = setTimeout(() => {
      document.addEventListener('mousedown', close);
      document.addEventListener('contextmenu', close);
      window.addEventListener('resize', close);
    }, 0);
    document.addEventListener('keydown', onKey);
    return () => {
      clearTimeout(timer);
      document.removeEventListener('mousedown', close);
      document.removeEventListener('contextmenu', close);
      window.removeEventListener('resize', close);
      document.removeEventListener('keydown', onKey);
    };
  }, [menuPos]);

  function openMenuAt(x: number, y: number) {
    setMenuPos({
      x: Math.max(8, Math.min(x, window.innerWidth - 236)),
      y: Math.max(62, Math.min(y, window.innerHeight - 298)),
    });
  }

  function onContextMenu(e: MouseEvent) {
    e.preventDefault();
    openMenuAt(e.clientX, e.clientY);
  }

  const reply = message.content.reply;
  const previewText = message.content.text;

  return (
    <div
      onClickCapture={
        selecting
          ? (e) => {
              e.preventDefault();
              e.stopPropagation();
              toggleSelect();
            }
          : undefined
      }
      className={`message-row ${selected ? 'chosen' : ''} ${message.outgoing ? 'own' : 'incoming'} ${groupEnd ? 'group-end' : ''} ${highlighted ? 'highlighted' : ''}`}
      data-client-id={message.clientId}
      data-message-id={message.id}
    >
      {selecting && (
        <button className="selection-dot" aria-label="Select message" aria-pressed={selected}>
          {selected && <Icon name="check" />}
        </button>
      )}
      <div className={`bubble ${message.readable ? '' : 'unreadable'}`} onContextMenu={onContextMenu}>
        <button
          type="button"
          className="bubble-menu-trigger"
          aria-label="Message actions"
          aria-expanded={Boolean(menuPos)}
          onClick={(e) => {
            e.stopPropagation();
            const rect = e.currentTarget.getBoundingClientRect();
            openMenuAt(rect.left - 200, rect.bottom + 4);
          }}
        >
          <Icon name="arrow-down" size={16} />
        </button>

        {reply && (
          <button type="button" className="reply-quote" onClick={() => onScrollToClient(reply.clientId)}>
            <div className="reply-author">{session.displayNameForAddress(reply.sender)}</div>
            <div className="reply-text">{reply.text}</div>
          </button>
        )}

        {message.content.forwarded && <div className="bubble-forwarded">Forwarded</div>}

        {!message.readable ? (
          <div className="bubble-text" style={{ color: 'var(--color-text-secondary)', fontStyle: 'italic' }}>
            <Icon name="lock" size={14} />{' '}
            {message.error ? `Cannot decrypt: ${message.error}` : 'Encrypted message'}
          </div>
        ) : (
          <>
            <MediaAttachment message={message} session={session} />
            {message.content.location && <LocationAttachment message={message} />}
            {previewText && <LinkifiedText text={previewText} />}
          </>
        )}

        <span className="message-meta">
          {message.edited && <span>edited</span>}
          <span>{formatBubbleTime(message.createdAt)}</span>
          {message.outgoing && <DeliveryTick delivery={message.delivery} />}
        </span>
        <div style={{ clear: 'both', height: 0 }} />

        {message.pending && message.delivery === 'failed' && (
          <div className="media-error" style={{ marginTop: '0.25rem' }}>
            <span style={{ flex: 1, fontSize: '0.75rem' }}>{message.error || 'Delivery failed'}</span>
            <button
              type="button"
              className="btn btn-text"
              style={{ minHeight: '1.75rem', padding: '0.1rem 0.4rem', fontSize: '0.75rem' }}
              onClick={() => void session.retryOutboxItem(message.clientId)}
            >
              Retry
            </button>
            <button
              type="button"
              className="btn btn-text"
              style={{ minHeight: '1.75rem', padding: '0.1rem 0.4rem', fontSize: '0.75rem' }}
              onClick={() => void session.discardOutboxItem(message.clientId)}
            >
              Discard
            </button>
          </div>
        )}

        {message.reactions.length > 0 && (
          <div className="reaction-chips">
            {message.reactions.map((reaction) => (
              <button
                type="button"
                key={reaction.emoji}
                className={`reaction-chip ${reaction.own ? 'chosen' : ''}`}
                onClick={() => void session.reactToMessage(message, reaction.emoji)}
              >
                <span>{reaction.emoji}</span>
                <span>{reaction.count}</span>
              </button>
            ))}
          </div>
        )}
      </div>

      {menuPos &&
        createPortal(
          <div
            className="menu-popover message-context-menu"
            ref={menuRef}
            style={{ left: menuPos.x, top: menuPos.y }}
            role="menu"
            onMouseDown={(e) => e.stopPropagation()}
          >
            <div
              className="reaction-quick-bar"
              style={{ left: Math.max(6 - menuPos.x, Math.min(-48, window.innerWidth - menuPos.x - 268)) }}
            >
              {QUICK_EMOJI.map((emoji) => (
                <button
                  type="button"
                  key={emoji}
                  onClick={() => {
                    setMenuPos(null);
                    void session.reactToMessage(message, emoji);
                  }}
                  aria-label={`React ${emoji}`}
                >
                  {emoji}
                </button>
              ))}
            </div>
            <button
              type="button"
              className="menu-item"
              onClick={() => {
                setMenuPos(null);
                onReply(message);
              }}
            >
              <Icon name="reply" size={19} /> <span className="menu-item-label">Reply</span>
            </button>
            {previewText && (
              <button
                type="button"
                className="menu-item"
                onClick={() => {
                  setMenuPos(null);
                  void copyTextToClipboard(previewText);
                }}
              >
                <Icon name="copy" size={19} /> <span className="menu-item-label">Copy text</span>
              </button>
            )}
            {message.outgoing && message.readable && message.content.text && (
              <button
                type="button"
                className="menu-item"
                onClick={() => {
                  setMenuPos(null);
                  onEdit(message);
                }}
              >
                <Icon name="edit" size={19} /> <span className="menu-item-label">Edit message</span>
              </button>
            )}
            {message.readable && (
              <>
                <button
                  className="menu-item"
                  onClick={() => {
                    setMenuPos(null);
                    togglePin();
                  }}
                >
                  <Icon name={pinned ? 'unpin' : 'pin'} />
                  {pinned ? 'Unpin' : 'Pin'}
                </button>
                {(previewText || message.content.attachment) && (
                  <button
                    className="menu-item"
                    onClick={() => {
                      setMenuPos(null);
                      forward();
                    }}
                  >
                    <Icon name="forward" />
                    Forward
                  </button>
                )}
                <button
                  className="menu-item"
                  onClick={() => {
                    setMenuPos(null);
                    toggleSelect();
                  }}
                >
                  <Icon name="select" />
                  Select
                </button>
              </>
            )}
            {message.outgoing && !message.pending && (
              <button
                type="button"
                className="menu-item menu-item-danger"
                onClick={() => {
                  setMenuPos(null);
                  onDelete(message);
                }}
              >
                <Icon name="delete" size={19} /> <span className="menu-item-label">Delete for everyone</span>
              </button>
            )}
            {!message.readable && message.error && (
              <div
                style={{
                  fontSize: '0.75rem',
                  color: 'var(--color-text-secondary)',
                  padding: '0.35rem 0.75rem',
                  maxWidth: '14rem',
                }}
              >
                {message.error}
              </div>
            )}
          </div>,
          document.body,
        )}
    </div>
  );
}
