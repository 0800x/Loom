import { renderAlbums } from './Album';
// Web A sender group and sticky avatar, with Loom addresses and decrypted attachments.
import styles from './SenderGroupContainer.module.scss';
import { Avatar } from '../../../../src/components/ui/Avatar';
import { dayLabel } from '../../../../src/lib/clipboard';
import type { LoomSession, VisibleMessage } from '../../../../src/lib/loom/session';
import { MediaAttachment } from '../../../../src/components/messenger/MediaAttachment';
import { LinkifiedText } from '../../../../src/components/messenger/Format';
export function SenderGroupContainer({
  messages,
  date,
  session,
  highlight,
}: {
  messages: VisibleMessage[];
  date?: string;
  session: LoomSession;
  highlight: string | null;
}) {
  const { senderAddress: address, outgoing } = messages[0];
  const name = session.contacts.find((c) => c.address === address)?.displayName || address.split(':')[0];
  let hash = 0;
  for (let i = 0; i < address.length; i++) hash = (hash * 31 + address.charCodeAt(i)) | 0;
  return (
    <>
      {date && <div className="date-divider">{dayLabel(date)}</div>}
      <div className={styles.root + (outgoing ? '' : ' sender-stack')}>
        {!outgoing && (
          <div className={styles.avatarContainer}>
            <div className={styles.senderAvatar} title={address}>
              <Avatar image={session.peerPhoto(address)} name={name} seed={address} size={34} />
            </div>
          </div>
        )}
        {renderAlbums(messages, (m, i) => (
          <div
            key={m.id}
            data-client-id={m.clientId}
            className={
              'message-row ' +
              (outgoing ? 'own' : 'incoming') +
              (i === messages.length - 1 ? ' group-end' : '') +
              (highlight === m.clientId ? ' highlighted' : '')
            }
          >
            <div className="bubble">
              {!outgoing && i === 0 && (
                <strong dir="auto" title={address} className={'sender-name tone-' + (Math.abs(hash) % 6)}>
                  {name}
                </strong>
              )}
              {m.content.attachment && <MediaAttachment message={m} session={session} />}
              <LinkifiedText text={m.content.text} />
              <time className="message-meta">
                {new Date(m.createdAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
              </time>
            </div>
          </div>
        ))}
      </div>
    </>
  );
}
