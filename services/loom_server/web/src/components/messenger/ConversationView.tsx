import { useEffect, useMemo, useRef, useState, type FormEvent } from 'react';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { errorText, messagePreview } from '../../lib/loom/session';
import { dayLabel, formatBytes, isSameDay } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { Avatar } from '../ui/Avatar';
import { ConfirmDialog, Modal } from '../ui/Modal';
import { MessageBubble } from './MessageBubble';
import { EmojiPicker } from './EmojiPicker';

export function ConversationView({ session, conversationId, onBack, onOpenInfo, onOpenSettings, drafts }: {
  session: LoomSession;
  conversationId: string;
  onBack: () => void;
  onOpenInfo: () => void;
  onOpenSettings: () => void;
  drafts: Map<string, string>;
}) {
  const conv = session.conversations.find((c) => c.id === conversationId);
  const kind = conv?.kind === 'self' ? 'self' : conv?.kind === 'group' ? 'group' : 'direct';
  const [text, setText] = useState(() => drafts.get(conversationId) ?? '');
  const [replyTarget, setReplyTarget] = useState<VisibleMessage | null>(null);
  const [editingMessage, setEditingMessage] = useState<VisibleMessage | null>(null);
  const [showEmoji, setShowEmoji] = useState(false);
  const [showAttachMenu, setShowAttachMenu] = useState(false);
  const [composerError, setComposerError] = useState<string | null>(null);
  const [deleteTarget, setDeleteTarget] = useState<VisibleMessage | null>(null);
  const [deleteBusy, setDeleteBusy] = useState(false);

  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [fileCaption, setFileCaption] = useState('');
  const [uploadProgress, setUploadProgress] = useState<number | null>(null);
  const [fileError, setFileError] = useState<string | null>(null);

  const [locationModal, setLocationModal] = useState(false);
  const [latText, setLatText] = useState('');
  const [lonText, setLonText] = useState('');
  const [locating, setLocating] = useState(false);
  const [locError, setLocError] = useState<string | null>(null);

  const [searchOpen, setSearchOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [matchIndex, setMatchIndex] = useState(0);
  const [highlightId, setHighlightId] = useState<string | null>(null);
  const [renderLimit, setRenderLimit] = useState(400);
  const [showScrollDown, setShowScrollDown] = useState(false);
  const [moreMenu, setMoreMenu] = useState(false);
  const [showMembers, setShowMembers] = useState(false);

  const paneRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLTextAreaElement>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const nearBottomRef = useRef(true);
  const previousCountRef = useRef(0);
  const dragDepth = useRef(0);
  const [dragActive, setDragActive] = useState(false);

  // Compute directly every render from the mutable session store.
  const liveMessages = session.visibleMessages(conversationId);

  const matches = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q || !searchOpen) return [];
    return liveMessages.filter((m) => (m.content.text || messagePreview(m.content, m.readable)).toLowerCase().includes(q));
  }, [searchQuery, searchOpen, liveMessages]);

  const displayed = searchOpen && searchQuery.trim()
    ? matches
    : liveMessages.slice(-renderLimit);
  const hiddenEarlier = searchOpen && searchQuery.trim() ? 0 : Math.max(0, liveMessages.length - renderLimit);

  const isGroup = kind === 'group';
  const groupDetail = session.groupDetails[conversationId];
  const peerAddress = conv?.peerAddress ?? null;
  const title = kind === 'self' ? 'Saved Messages' : kind === 'group'
    ? groupDetail?.title || conv?.title || 'Loom group'
    : (conv?.peerAddress ? session.displayNameForAddress(conv.peerAddress) : conv?.title) || peerAddress || 'Conversation';

  let subtitle = 'Loom conversation';
  let subtitleClass = '';
  if (kind === 'self') subtitle = 'End-to-end encrypted Saved Messages';
  else if (kind === 'group') subtitle = groupDetail ? `${groupDetail.members.length} member devices · MLS Group` : 'MLS encrypted group';
  else if (session.isTypingIn(conversationId)) { subtitle = 'typing…'; subtitleClass = 'typing'; }
  else {
    const p = session.presenceForConversation(conversationId);
    if (p?.online) { subtitle = 'online'; subtitleClass = 'online'; }
    else if (p?.lastSeenAt) {
      const date = new Date(p.lastSeenAt);
      subtitle = `last seen ${date.toLocaleDateString([], { month: 'short', day: 'numeric' })} at ${date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}`;
    } else subtitle = peerAddress || 'Loom address';
  }

  function scrollToBottom(smooth = false) {
    requestAnimationFrame(() => {
      const pane = paneRef.current;
      if (!pane) return;
      pane.scrollTo({ top: pane.scrollHeight, behavior: smooth ? 'smooth' : 'auto' });
      nearBottomRef.current = true;
      setShowScrollDown(false);
    });
  }

  useEffect(() => {
    scrollToBottom(false);
    inputRef.current?.focus();
    return () => { drafts.set(conversationId, text); };
  }, [conversationId]); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    const count = liveMessages.length;
    if (count !== previousCountRef.current) {
      if (nearBottomRef.current || (count > 0 && liveMessages[count - 1]?.outgoing)) scrollToBottom(false);
      else setShowScrollDown(true);
      previousCountRef.current = count;
    }
  }, [liveMessages.length]);

  useEffect(() => {
    const el = inputRef.current;
    if (!el) return;
    el.style.height = 'auto';
    el.style.height = `${Math.min(el.scrollHeight, 160)}px`;
  }, [text]);

  function scrollToClient(clientId: string) {
    const index = liveMessages.findIndex((m) => m.clientId === clientId || m.id === clientId);
    if (index >= 0) {
      const fromEnd = liveMessages.length - index;
      if (fromEnd > renderLimit) setRenderLimit(fromEnd + 20);
    }
    requestAnimationFrame(() => {
      const node = paneRef.current?.querySelector<HTMLElement>(`[data-client-id="${CSS.escape(clientId)}"]`)
        ?? paneRef.current?.querySelector<HTMLElement>(`[data-message-id="${CSS.escape(clientId)}"]`);
      node?.scrollIntoView({ behavior: 'smooth', block: 'center' });
      setHighlightId(clientId);
      setTimeout(() => setHighlightId((current) => current === clientId ? null : current), 1600);
    });
  }

  async function handleSend(e?: FormEvent) {
    e?.preventDefault();
    if (uploadProgress !== null) return;
    setComposerError(null);
    try {
      if (editingMessage) {
        await session.editMessage(editingMessage, text);
        setEditingMessage(null);
        setText('');
        drafts.delete(conversationId);
        return;
      }
      if (!text.trim()) return;
      const outgoingText = text;
      setText('');
      drafts.delete(conversationId);
      const reply = replyTarget;
      setReplyTarget(null);
      inputRef.current?.focus();
      await session.sendText(conversationId, outgoingText, reply);
      scrollToBottom(true);
    } catch (err) {
      setComposerError(errorText(err));
    }
  }

  function insertEmoji(emoji: string) {
    const el = inputRef.current;
    if (!el) { setText((t) => t + emoji); return; }
    const start = el.selectionStart ?? text.length;
    const end = el.selectionEnd ?? text.length;
    const next = text.slice(0, start) + emoji + text.slice(end);
    setText(next);
    drafts.set(conversationId, next);
    requestAnimationFrame(() => {
      el.focus();
      const pos = start + emoji.length;
      el.setSelectionRange(pos, pos);
    });
  }

  function chooseFiles(files: FileList | File[]) {
    const file = Array.from(files)[0];
    if (!file) return;
    setSelectedFile(file);
    setFileCaption('');
    setFileError(null);
    setUploadProgress(null);
    setShowAttachMenu(false);
  }

  async function sendSelectedFile() {
    if (!selectedFile) return;
    setFileError(null);
    setUploadProgress(0);
    try {
      await session.sendFile(conversationId, selectedFile, fileCaption, replyTarget, (fraction) => setUploadProgress(Math.min(1, fraction)));
      setSelectedFile(null);
      setFileCaption('');
      setReplyTarget(null);
      setUploadProgress(null);
      scrollToBottom(true);
    } catch (err) {
      setFileError(errorText(err));
      setUploadProgress(null);
    }
  }

  function startLocationShare() {
    setShowAttachMenu(false);
    setLocError(null);
    setLocationModal(true);
    setLocating(true);
    if (!navigator.geolocation) {
      setLocError('Geolocation is not supported by this browser. Enter latitude and longitude manually.');
      setLocating(false);
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => { setLatText(pos.coords.latitude.toFixed(6)); setLonText(pos.coords.longitude.toFixed(6)); setLocating(false); },
      (err) => { setLocError(`Location permission unavailable (${err.message}). You can enter coordinates manually.`); setLocating(false); },
      { enableHighAccuracy: false, timeout: 10_000, maximumAge: 60_000 },
    );
  }

  const menuButton = (icon: string, label: string, action: () => void, danger = false) => (
    <button type="button" className={`menu-item ${danger ? 'menu-item-danger' : ''}`} onClick={() => { setMoreMenu(false); action(); }}>
      <Icon name={icon} size={19} /> <span className="menu-item-label">{label}</span>
    </button>
  );

  return (
    <div className="chat-stage" style={{ display: 'flex', flexDirection: 'column', height: '100%', position: 'relative' }}
      onDragEnter={(e) => { if (!isGroup && e.dataTransfer.types.includes('Files')) { e.preventDefault(); dragDepth.current += 1; setDragActive(true); } }}
      onDragOver={(e) => { if (!isGroup) e.preventDefault(); }}
      onDragLeave={(e) => { e.preventDefault(); dragDepth.current = Math.max(0, dragDepth.current - 1); if (dragDepth.current === 0) setDragActive(false); }}
      onDrop={(e) => { e.preventDefault(); dragDepth.current = 0; setDragActive(false); if (!isGroup && e.dataTransfer.files.length) chooseFiles(e.dataTransfer.files); }}
    >
      <div className="middle-header">
        <button type="button" className="ui-icon-btn mobile-only" onClick={onBack} aria-label="Back to chats"><Icon name="arrow-left" /></button>
        <button type="button" className="middle-header-peer" onClick={onOpenInfo} aria-label="Open conversation info">
          <Avatar name={title} seed={peerAddress || conversationId} size={42} kind={kind} online={kind === 'direct' && subtitleClass === 'online'} />
          <div className="peer-header-text">
            <div className="peer-header-title">{title}</div>
            <div className={`peer-header-subtitle ${subtitleClass}`}>{subtitle}</div>
          </div>
        </button>
        <button type="button" className="ui-icon-btn" onClick={() => { setSearchOpen((v) => !v); setMoreMenu(false); }} aria-label="Search in chat" title="Search in chat">
          <Icon name="search" />
        </button>
        <button type="button" className="ui-icon-btn" onClick={onOpenInfo} aria-label="Conversation info" title="Conversation info">
          <Icon name="info" />
        </button>
        <div style={{ position: 'relative' }}>
          <button type="button" className="ui-icon-btn" aria-label="More conversation options" aria-expanded={moreMenu} onClick={() => { setMoreMenu((v) => !v); setShowEmoji(false); }}>
            <Icon name="more-vertical" />
          </button>
          {moreMenu && (
            <>
              <div style={{ position: 'fixed', inset: 0, zIndex: 75 }} onClick={() => setMoreMenu(false)} />
              <div className="menu-popover" style={{ position: 'absolute', top: '2.7rem', right: 0, zIndex: 80 }}>
                {menuButton('check', 'Mark as read', () => {
                  const visible = session.visibleMessages(conversationId);
                  const maxOrder = visible.reduce((m, msg) => Math.max(m, msg.serverOrder), 0);
                  if (maxOrder > 0 && conv && kind !== 'group') void session.api.markRead(conversationId, maxOrder).then(() => { conv.unreadCount = 0; session.emit(); });
                })}
                {peerAddress && menuButton('copy', 'Copy Loom address', () => void navigator.clipboard?.writeText(peerAddress))}
                {menuButton('user', kind === 'self' ? 'Saved Messages info' : 'Contact & encryption info', onOpenInfo)}
                {menuButton('arrow-down', 'Jump to latest message', () => scrollToBottom(true))}
                {menuButton('settings', 'Open Loom settings', () => window.dispatchEvent(new CustomEvent('loom-open-settings')))}
              </div>
            </>
          )}
        </div>
      </div>

      {searchOpen && (
        <div className="chat-search-bar">
          <Icon name="search" size={18} />
          <input placeholder="Search messages in this chat" value={searchQuery} onChange={(e) => { setSearchQuery(e.target.value); setMatchIndex(0); }} autoFocus aria-label="Search messages in this chat" />
          <span className="search-match-count">{searchQuery.trim() ? `${matches.length} match${matches.length === 1 ? '' : 'es'}` : 'Type to filter'}</span>
          <button type="button" className="ui-icon-btn" disabled={!matches.length} aria-label="Next match" onClick={() => {
            const next = (matchIndex + 1) % matches.length; setMatchIndex(next); scrollToClient(matches[next].clientId);
          }}><Icon name="arrow-down" size={18} /></button>
          <button type="button" className="ui-icon-btn" aria-label="Close chat search" onClick={() => { setSearchOpen(false); setSearchQuery(''); }}><Icon name="close" size={18} /></button>
        </div>
      )}

      {isGroup ? (
        <div className="messages-pane" ref={paneRef} style={{ position: 'relative', overflowY: 'auto' }}>
          <div className="wallpaper" />
          <div className="group-info-card">
            <div className="group-card-header">
              <Avatar name={title} seed={conversationId} size={76} kind="group" />
              <h2>{title}</h2>
              <div className="group-member-count">{groupDetail ? `${groupDetail.members.length} member devices` : 'Loom MLS group'}</div>
            </div>
            <div className="security-callout" style={{ display: 'flex', gap: '0.625rem', alignItems: 'flex-start' }}>
              <Icon name="lock-shield" size={26} />
              <span><strong>OpenMLS group encryption is not yet implemented in Loom Web.</strong> Loom’s Android/Desktop clients encrypt MLS groups with native Rust OpenMLS state. This browser can list and inspect the group from Loom Node, but cannot decrypt its MLS ciphertext or send group messages without faking encryption. Direct messages, Saved Messages and attachments are fully supported.</span>
            </div>
            <button type="button" className="btn btn-secondary btn-block" onClick={() => {
              setShowMembers((v) => !v);
              if (!groupDetail) void session.api.getGroup(conversationId).then((g) => { session.groupDetails[conversationId] = g; session.emit(); }).catch(() => {});
            }}>{showMembers ? 'Hide member devices' : 'Show member devices'}</button>
            {showMembers && groupDetail && (
              <div className="member-list">
                {groupDetail.members.map((member, index) => (
                  <div className="member-row" key={`${member.deviceId}-${index}`}>
                    <Icon name={member.deviceId === session.vault?.deviceId ? 'user' : 'document'} size={18} />
                    <span>{member.deviceId === session.vault?.deviceId ? 'This device' : `Device ${member.deviceId.slice(0, 14)}…`}</span>
                    {member.role && <span className="status-pill" style={{ marginLeft: 'auto' }}>{member.role}</span>}
                  </div>
                ))}
              </div>
            )}
          </div>
        </div>
      ) : (
        <>
          <div className="messages-pane" ref={paneRef} onScroll={() => {
            const pane = paneRef.current;
            if (!pane) return;
            const near = pane.scrollHeight - pane.scrollTop - pane.clientHeight < 220;
            nearBottomRef.current = near;
            if (near && showScrollDown) setShowScrollDown(false);
          }} style={{ position: 'relative' }}>
            <div className="wallpaper" />
            <div className="messages-inner" style={{ position: 'relative' }}>
              {hiddenEarlier > 0 && (
                <div style={{ alignSelf: 'center', marginBottom: '0.5rem' }}>
                  <button type="button" className="btn btn-secondary" style={{ minHeight: '2.125rem', fontSize: '0.8125rem' }} onClick={() => setRenderLimit((n) => n + 400)}>Load {Math.min(400, hiddenEarlier)} earlier messages</button>
                </div>
              )}
              {displayed.length === 0 && (
                <div className="empty-pill" style={{ margin: '3rem auto 0', display: 'flex', width: 'fit-content' }}>
                  <Icon name="lock" size={16} /> {searchQuery ? 'No messages match your search' : kind === 'self' ? 'Saved Messages — encrypted notes only you can read' : 'No messages yet. Send an encrypted message below.'}
                </div>
              )}
              {displayed.map((message, index) => {
                const next = displayed[index + 1];
                const showDay = index === 0 || !isSameDay(displayed[index - 1].createdAt, message.createdAt);
                return (
                  <div key={message.clientId} style={{ display: 'contents' }}>
                    {showDay && <div className="date-divider">{dayLabel(message.createdAt)}</div>}
                    <MessageBubble
                      message={message} next={next} session={session} highlighted={highlightId === message.clientId}
                      onReply={(target) => { setEditingMessage(null); setReplyTarget(target); inputRef.current?.focus(); }}
                      onEdit={(target) => { setReplyTarget(null); setEditingMessage(target); setText(target.content.text); inputRef.current?.focus(); }}
                      onDelete={(target) => setDeleteTarget(target)}
                      onScrollToClient={scrollToClient}
                    />
                  </div>
                );
              })}
            </div>
          </div>

          {showScrollDown && (
            <button type="button" className="scroll-down-fab" aria-label="Scroll to latest messages" onClick={() => scrollToBottom(true)}><Icon name="arrow-down" /></button>
          )}

          <div className="composer-dock">
            {composerError && (
              <div className="auth-error" role="alert" style={{ maxWidth: '46rem', margin: '0 auto 0.5rem' }}>
                <Icon name="warning" size={16} /><span style={{ flex: 1 }}>{composerError}</span>
                <button type="button" className="btn btn-text" style={{ minHeight: '1.5rem', padding: 0, color: 'inherit' }} onClick={() => setComposerError(null)}>Dismiss</button>
              </div>
            )}
            <div className="composer">
              {(replyTarget || editingMessage || selectedFile) && (
                <div className="composer-bars">
                  {replyTarget && (
                    <div className="composer-top-bar">
                      <span className="composer-bar-icon"><Icon name="reply" size={20} /></span>
                      <div className="composer-bar-text">
                        <div className="composer-bar-title">Reply to {session.displayNameForAddress(replyTarget.senderAddress)}</div>
                        <div className="composer-bar-subtitle">{messagePreview(replyTarget.content, replyTarget.readable).slice(0, 120)}</div>
                      </div>
                      <button type="button" className="ui-icon-btn" style={{ width: '2rem', height: '2rem' }} aria-label="Cancel reply" onClick={() => setReplyTarget(null)}><Icon name="close" size={17} /></button>
                    </div>
                  )}
                  {editingMessage && (
                    <div className="composer-top-bar">
                      <span className="composer-bar-icon"><Icon name="edit" size={20} /></span>
                      <div className="composer-bar-text">
                        <div className="composer-bar-title">Edit message</div>
                        <div className="composer-bar-subtitle">{editingMessage.content.text.slice(0, 120)}</div>
                      </div>
                      <button type="button" className="ui-icon-btn" style={{ width: '2rem', height: '2rem' }} aria-label="Cancel edit" onClick={() => { setEditingMessage(null); setText(''); }}><Icon name="close" size={17} /></button>
                    </div>
                  )}
                  {selectedFile && (
                    <div className="composer-top-bar" style={{ alignItems: 'flex-start' }}>
                      <span className="file-ext-badge" style={{ width: '2.4rem', height: '2.4rem', fontSize: '0.55rem' }}>{(selectedFile.name.split('.').pop() || 'FILE').slice(0, 4)}</span>
                      <div className="composer-bar-text" style={{ flex: 1 }}>
                        <div className="composer-bar-title" style={{ color: 'var(--color-text)' }}>{selectedFile.name}</div>
                        <div className="composer-bar-subtitle">{formatBytes(selectedFile.size)} · encrypted before upload</div>
                        <input
                          type="text" placeholder="Add a caption…" value={fileCaption} disabled={uploadProgress !== null}
                          onChange={(e) => setFileCaption(e.target.value)} maxLength={30000}
                          style={{ width: '100%', marginTop: '0.35rem', border: 0, borderBottom: '1px solid var(--color-borders-input)', background: 'transparent', padding: '0.2rem 0', outline: 'none', fontSize: '0.875rem' }}
                        />
                        {fileError && <div style={{ color: 'var(--color-critical)', fontSize: '0.78rem', marginTop: '0.25rem' }}>{fileError}</div>}
                      </div>
                      <div style={{ display: 'flex', alignItems: 'center', gap: '0.25rem' }}>
                        <button type="button" className="btn btn-primary" style={{ minHeight: '2.25rem', padding: '0.3rem 0.75rem' }} disabled={uploadProgress !== null} onClick={() => void sendSelectedFile()}>
                          {uploadProgress !== null ? 'Sending…' : 'Send'}
                        </button>
                        <button type="button" className="ui-icon-btn" style={{ width: '2rem', height: '2rem' }} disabled={uploadProgress !== null} aria-label="Cancel attachment" onClick={() => { setSelectedFile(null); setFileError(null); }}><Icon name="close" size={17} /></button>
                      </div>
                    </div>
                  )}
                </div>
              )}

              {uploadProgress !== null && (
                <div className="upload-progress" aria-label="Upload progress"><div style={{ width: `${Math.max(4, Math.round(uploadProgress * 100))}%` }} /></div>
              )}

              <form className="composer-main" onSubmit={handleSend}>
                {!selectedFile && (
                  <>
                    <div style={{ position: 'relative' }}>
                      <button type="button" className="ui-icon-btn" aria-label="Attach file or location" title="Attach" onClick={() => { setShowAttachMenu((v) => !v); setShowEmoji(false); }} aria-expanded={showAttachMenu}>
                        <Icon name="attach" />
                      </button>
                      {showAttachMenu && (
                        <>
                          <div style={{ position: 'fixed', inset: 0, zIndex: 70 }} onClick={() => setShowAttachMenu(false)} />
                          <div className="menu-popover" style={{ bottom: '3.1rem', left: 0, zIndex: 80, minWidth: '13.5rem' }}>
                            <button type="button" className="menu-item" onClick={() => { setShowAttachMenu(false); fileInputRef.current?.click(); }}><Icon name="document" size={19} /> <span className="menu-item-label">File or photo</span></button>
                            <button type="button" className="menu-item" onClick={startLocationShare}><Icon name="location" size={19} /> <span className="menu-item-label">Share location</span></button>
                          </div>
                        </>
                      )}
                    </div>
                    <input ref={fileInputRef} type="file" hidden onChange={(e) => { if (e.target.files) chooseFiles(e.target.files); e.target.value = ''; }} />
                  </>
                )}

                {!selectedFile && (
                  <textarea
                    ref={inputRef}
                    rows={1}
                    placeholder={editingMessage ? 'Edit message…' : 'Write a message…'}
                    aria-label="Message text"
                    value={text}
                    onChange={(e) => { setText(e.target.value); drafts.set(conversationId, e.target.value); if (!editingMessage) void session.sendTyping(conversationId); }}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) { e.preventDefault(); void handleSend(); }
                      if (e.key === 'Escape') { setReplyTarget(null); setEditingMessage(null); setShowEmoji(false); }
                    }}
                    onPaste={(e) => { if (e.clipboardData.files.length) { e.preventDefault(); chooseFiles(e.clipboardData.files); } }}
                  />
                )}
                {selectedFile && <div style={{ flex: 1 }} />}

                {!selectedFile && (
                  <button type="button" className="ui-icon-btn" aria-label="Open emoji picker" title="Emoji" aria-expanded={showEmoji} onClick={() => { setShowEmoji((v) => !v); setShowAttachMenu(false); }}>
                    <Icon name="smile" />
                  </button>
                )}
                <button type="submit" className="send-button" disabled={editingMessage ? !text.trim() : (!text.trim() && !selectedFile) || uploadProgress !== null} aria-label={editingMessage ? 'Save edited message' : 'Send message'} title={editingMessage ? 'Save edit' : 'Send message'}>
                  <Icon name={editingMessage ? 'check' : 'send'} size={21} />
                </button>
              </form>
              {showEmoji && <EmojiPicker onSelect={insertEmoji} onClose={() => setShowEmoji(false)} />}
            </div>
          </div>
        </>
      )}

      {dragActive && <div className="drop-overlay"><div className="drop-pill"><Icon name="attach" /> Drop to encrypt and send</div></div>}

      {deleteTarget && (
        <ConfirmDialog title="Delete message for everyone?" body="This sends Loom’s encrypted delete control to your peer. Your peer client must apply it on sync." confirmLabel="Delete" danger busy={deleteBusy} onCancel={() => setDeleteTarget(null)} onConfirm={() => {
          const target = deleteTarget;
          setDeleteBusy(true);
          void session.deleteMessage(target).then(() => setDeleteTarget(null)).catch((e) => setComposerError(errorText(e))).finally(() => { setDeleteBusy(false); setDeleteTarget(null); });
        }} />
      )}

      {locationModal && (
        <Modal title="Share location" subtitle="Location coordinates travel inside Loom’s encrypted content envelope." onClose={() => setLocationModal(false)} width="27rem" footer={
          <>
            <button type="button" className="btn btn-text" onClick={() => setLocationModal(false)}>Cancel</button>
            <button type="button" className="btn btn-primary" disabled={locating || !latText.trim() || !lonText.trim()} onClick={() => {
              void session.sendLocation(conversationId, Number(latText), Number(lonText)).then(() => setLocationModal(false)).catch((e) => setLocError(errorText(e)));
            }}>Send location</button>
          </>
        }>
          {locError && <div className="auth-error"><Icon name="warning" size={16} /> {locError}</div>}
          <div className="inline-action-row">
            <div className="form-field"><input value={latText} onChange={(e) => setLatText(e.target.value)} placeholder=" " aria-label="Latitude" /><label>Latitude</label></div>
            <div className="form-field"><input value={lonText} onChange={(e) => setLonText(e.target.value)} placeholder=" " aria-label="Longitude" /><label>Longitude</label></div>
          </div>
        </Modal>
      )}
    </div>
  );
}
