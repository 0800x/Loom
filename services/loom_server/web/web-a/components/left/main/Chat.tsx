/** @jsxImportSource ../../../lib/teact */
// Web A Chat / ListItem / LastMessageMeta adapted for a LoomSession snapshot.
import buildClassName from '../../../util/buildClassName';
import RippleEffect from '../../ui/RippleEffect';
import type { Chat as Row } from '../../../model';
import { formatChatTime } from '../../../../src/lib/clipboard';
import '../../ui/ListItem.scss';
import '../../common/LastMessageMeta.scss';
import './Chat.scss';

const colors = ['#dc6761', '#e29a50', '#9677e7', '#63b864', '#45a7cf', '#5b89cf', '#d96899'];

function Avatar({ item }: { item: Row }) {
  const seed = item.peerAddress || item.id;
  let hash = 0;
  for (let i = 0; i < seed.length; i++) hash = (hash * 31 + seed.charCodeAt(i)) | 0;
  const name = item.title.trim();
  const initials = name.startsWith('@')
    ? name.slice(1).split(':')[0].slice(0, 2)
    : name
        .split(/\s+/)
        .slice(0, 2)
        .map((s) => Array.from(s)[0])
        .join('');
  return (
    <div className="status" aria-hidden>
      <div className="avatar-wrapper">
        <div className={buildClassName('Avatar', 'avatar-' + item.kind)}>
          {item.photo ? (
            <img src={item.photo} alt="" />
          ) : item.kind === 'direct' ? (
            <span
              className="avatar-fill"
              style={'background-color:' + colors[Math.abs(hash) % colors.length]}
            >
              {initials.toUpperCase() || '?'}
            </span>
          ) : (
            <span className={'icon icon-' + (item.kind === 'self' ? 'saved-messages' : 'group')} />
          )}
        </div>
        <span
          className={buildClassName('avatar-badge avatar-online', item.online && 'avatar-online-shown')}
        />
      </div>
    </div>
  );
}

export default function Chat({
  item,
  selected,
  open,
}: {
  item: Row;
  selected: boolean;
  open: (id: string) => void;
}) {
  const typing = item.preview === 'typing…';
  const delivery = item.lastDelivery || 'sent';
  const tick =
    delivery === 'queued' || delivery === 'sending'
      ? 'clock'
      : delivery === 'failed'
        ? 'warning'
        : delivery === 'sent'
          ? 'check'
          : 'message-read';
  return (
    <div
      role="listitem"
      className={buildClassName(
        'Chat ListItem standalone chat-item-clickable has-ripple',
        selected && 'selected',
      )}
    >
      <button
        type="button"
        className={buildClassName('ListItem-button chat-row', selected && 'active')}
        aria-label={'Open chat ' + item.title}
        aria-current={selected ? 'true' : undefined}
        onClick={() => open(item.id)}
      >
        <Avatar item={item} />
        <div className="info">
          <div className="info-row">
            <span className="title" dir="auto">
              {item.title}
            </span>
            {item.isMuted && <span className="icon icon-mute icon-muted" />}
            <div className="separator" />
            <div className="LastMessageMeta">
              {item.outgoing && item.preview && !typing && (
                <span title={delivery} className={'icon icon-' + tick} />
              )}
              <span className="time">{formatChatTime(item.updatedAt)}</span>
            </div>
          </div>
          <div className="subtitle">
            <span dir="auto" className={typing ? 'typing-status' : 'last-message'}>
              {item.preview || (item.kind === 'group' ? 'MLS encrypted group' : 'No messages yet')}
            </span>
            {item.unreadCount > 0 ? (
              <span className="unread-badge">{item.unreadCount > 999 ? '999+' : item.unreadCount}</span>
            ) : (
              item.isPinned && <span className="icon icon-pin" />
            )}
          </div>
        </div>
        <RippleEffect />
      </button>
    </div>
  );
}
