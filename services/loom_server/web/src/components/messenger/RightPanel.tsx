import { WebA } from './WebA';
import { MediaAttachment, isGif } from './MediaAttachment';
import { mediaKind, isMusic } from '../../lib/loom/media';
import { useEffect, useState } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { errorText } from '../../lib/loom/session';
import type { ResolvedPeer } from '../../lib/loom/api';
import { copyTextToClipboard } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { Avatar } from '../ui/Avatar';

export function RightPanel({
  session,
  conversationId,
  onClose,
}: {
  session: LoomSession;
  conversationId: string;
  onClose: () => void;
}) {
  const sections = ['Media', 'Files', 'Links', 'Music', 'Voice', 'GIF'];
  const [section, view] = useState('Media');
  const shared = session
    .visibleMessages(conversationId)
    .filter((m) => {
      const a = m.content.attachment;
      if (section === 'Links') return /https?:\/\//.test(m.content.text || '');
      if (!a) return false;
      if (isGif(m)) return section === 'GIF';
      if (mediaKind(a) === 'audio') return section === (isMusic(a) ? 'Music' : 'Voice');
      return section === (mediaKind(a) === 'file' ? 'Files' : 'Media');
    })
    .reverse();
  const conv = session.conversations.find((c) => c.id === conversationId);
  const kind = conv?.kind === 'self' ? 'self' : conv?.kind === 'group' ? 'group' : 'direct';
  const [peer, setPeer] = useState<ResolvedPeer | null>(null);
  const [peerError, setPeerError] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);
  const [showDevices, setShowDevices] = useState(false);
  const [feedback, setFeedback] = useState<string | null>(null);

  useEffect(() => {
    let cancelled = false;
    setPeer(null);
    setPeerError(null);
    if (kind === 'direct' && conv?.peerAddress) {
      session
        .resolvePeer(conv.peerAddress)
        .then((resolved) => {
          if (!cancelled) setPeer(resolved);
        })
        .catch((err) => {
          if (!cancelled) setPeerError(errorText(err));
        });
    }
    return () => {
      cancelled = true;
    };
  }, [conversationId, kind, conv?.peerAddress, session]);

  const title =
    kind === 'self'
      ? 'Saved Messages'
      : kind === 'group'
        ? conv?.title || 'Loom group'
        : peer?.displayName ||
          (conv?.peerAddress ? session.displayNameForAddress(conv.peerAddress) : 'Conversation');
  const address = conv?.peerAddress;
  const isContact = Boolean(
    address && session.contacts.some((c) => c.address.toLowerCase() === address.toLowerCase()),
  );

  return (
    <aside id="RightColumn" aria-label="Conversation information">
      <div className="right-header">
        <h3>{kind === 'group' ? 'Group info' : kind === 'direct' ? 'User Info' : 'Saved Messages'}</h3>
        <button type="button" className="ui-icon-btn" aria-label="Close info panel" onClick={onClose}>
          <Icon name="close" />
        </button>
      </div>
      <div className="right-body">
        <div className="profile-hero">
          <Avatar
            name={title}
            seed={address || conversationId}
            image={peer?.avatar?.png ? 'data:image/png;base64,' + peer.avatar.png : null}
            size={120}
            kind={kind}
          />
          <h3>{title}</h3>
          <p>{kind === 'self' ? 'Only visible to you' : address || conversationId}</p>
        </div>

        {feedback && <div className="security-callout">{feedback}</div>}

        {kind === 'self' && (
          <div className="security-callout">
            <strong>Saved Messages</strong> are encrypted with a key derived from your 24-word recovery
            entropy (HKDF-SHA256 + AES-256-GCM). They sync across devices signed in with the same recovery
            identity.
          </div>
        )}

        {kind === 'group' && (
          <div className="security-callout">
            <strong>
              OpenMLS · {session.groupDetails[conversationId]?.members.length || 0} member devices
            </strong>
            {session.groupDetails[conversationId]?.members.map((member) => (
              <div className="member-row" key={member.deviceId}>
                <Icon name="user" />
                <span>
                  {member.accountId === session.vault?.accountId
                    ? 'You'
                    : session.contacts.find((c) => c.identityId === member.identityId)?.displayName ||
                      member.identityId.slice(0, 14)}{' '}
                  · {member.role || 'Member'}
                </span>
              </div>
            ))}
          </div>
        )}

        {kind === 'direct' && (
          <>
            {peerError && (
              <div className="auth-error">
                <Icon name="warning" size={16} /> <span>{peerError}</span>
              </div>
            )}
            <div className="modal-section">
              <div className="info-rows">
                <div className="info-row">
                  <span className="label">
                    <Icon name="user" /> Username
                  </span>
                  <span className="value">{address}</span>
                </div>
                {peer && (
                  <>
                    <div className="info-row">
                      <span className="label">
                        <Icon name="lock" /> Encryption
                      </span>
                      <span className="status-pill">Loom-Direct-v1 E2EE</span>
                    </div>
                    <div className="info-row">
                      <span className="label">
                        <Icon name="devices-filled" /> Active devices
                      </span>
                      <span className="value">{peer.devices.length}</span>
                    </div>
                  </>
                )}
              </div>
            </div>

            {peer && (
              <details className="modal-section">
                <summary>Verified identity fingerprint</summary>
                <p style={{ fontSize: '0.8rem' }}>
                  Compare this with the same code on your peer’s device to verify no man-in-the-middle.
                </p>
                <div className="code-box">{peer.identityFingerprint}</div>
                <div style={{ display: 'flex', flexWrap: 'wrap', gap: '0.4rem' }}>
                  <button
                    type="button"
                    className="btn btn-secondary"
                    onClick={() => {
                      void copyTextToClipboard(peer.identityFingerprint).then(() => {
                        setCopied(true);
                        setTimeout(() => setCopied(false), 1800);
                      });
                    }}
                  >
                    <Icon name="copy" size={15} /> {copied ? 'Copied' : 'Copy fingerprint'}
                  </button>
                  <button type="button" className="btn btn-text" onClick={() => setShowDevices((v) => !v)}>
                    {showDevices ? 'Hide keys' : 'Device keys'}
                  </button>
                </div>
                {showDevices && (
                  <div className="member-list">
                    {peer.devices.map((d) => (
                      <div className="member-row" key={d.deviceId}>
                        <Icon name="key" size={16} />
                        <div style={{ minWidth: 0 }}>
                          <div style={{ fontWeight: 500 }}>{d.deviceName}</div>
                          <div style={{ fontSize: '0.75rem', color: 'var(--color-text-secondary)' }}>
                            {d.fingerprint.slice(0, 19)}…
                          </div>
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </details>
            )}

            {address && (
              <div style={{ display: 'flex', flexDirection: 'column', gap: '0.5rem', marginTop: '1rem' }}>
                <button
                  type="button"
                  className="btn btn-secondary"
                  onClick={() => {
                    if (isContact)
                      void session.removeContact(address).then(() => {
                        setFeedback('Removed from local contacts.');
                      });
                    else
                      void session
                        .addContact(address, false)
                        .then(() => {
                          setFeedback('Added to contacts on this browser.');
                        })
                        .catch((e) => setFeedback(errorText(e)));
                  }}
                >
                  {isContact ? 'Remove from contacts' : 'Save to contacts'}
                </button>
                <button
                  type="button"
                  className="btn btn-text"
                  onClick={() => void copyTextToClipboard(address)}
                >
                  <Icon name="copy" size={16} /> Copy Loom address
                </button>
              </div>
            )}
          </>
        )}
        {kind !== 'group' && (
          <>
            <WebA
              kind="profile"
              labels={sections}
              index={sections.indexOf(section)}
              select={(i) => view(sections[i])}
            />
            <div className="shared-files">
              {!shared.length && <p>No {section.toLowerCase()} here yet</p>}
              {shared.slice(0, 60).map((m) =>
                section === 'Links' ? (
                  <p key={m.id} dir="auto">
                    {m.content.text}
                  </p>
                ) : (
                  <MediaAttachment key={m.id} session={session} message={m} />
                ),
              )}
            </div>
          </>
        )}
      </div>
    </aside>
  );
}
