import { ChatFolders } from '../../../web-a/components/left/main/ChatFolders';
import { ReadingControl } from '../../speech/Reader';
import { SearchInput } from '../../../web-a/components/ui/SearchInput';
import { useChatLinks, useUnreadAlerts } from "../../lib/browserFeatures";
import useHistoryBack from "../../../web-a/hooks/useHistoryBack";
import { registerSlot } from '../../lib/loom/accounts';
import { Accounts } from './Accounts';
import { WebA } from './WebA';
import { Player } from './Player';
import { NewGroup } from '../../../web-a/components/left/newChat/NewChat';
import { withMLS } from '../../lib/loom/mls';
import { useEffect, useRef, useState } from 'react';
import type { LoomSession } from '../../lib/loom/session';
import { applyTheme, getStoredTheme } from '../../lib/theme';
import { Icon } from '../ui/Icon';
import { ConfirmDialog } from '../ui/Modal';
import { NewContactModal } from '../modals/NewContactModal';
import { SettingsModal } from '../modals/SettingsModal';
import { LinkDeviceModal } from '../modals/LinkDeviceModal';
import { RecoveryRevealModal } from '../modals/RecoveryRevealModal';
import { NodeInfoModal } from '../modals/NodeInfoModal';
import { ConversationView } from './ConversationView';
import { RightPanel } from './RightPanel';

export function MessengerLayout({ session }: { session: LoomSession }) {
  useEffect(() => {
    const prepare = () =>
      withMLS(session, (m) => m.provision()).catch(() =>
        session.setNotice('Group setup unavailable. Reopen Loom to retry.'),
      );
    void prepare();
    const timer = setInterval(prepare, 3600000);
    return () => clearInterval(timer);
  }, [session]);
  const [search, setSearch] = useState('');
  const [filter, setFilter] = useState<'all' | 'personal' | 'unread' | 'group'>('all');
  const [menuOpen, setMenuOpen] = useState(false);
  const [theme, setTheme] = useState(getStoredTheme());
  const [modal, setModal] = useState<
    'contacts' | 'newGroup' | 'newChat' | 'settings' | 'link' | 'recovery' | 'nodeInfo' | null
  >(null);
  const [logoutConfirm, setLogoutConfirm] = useState(false);
  const [logoutBusy, setLogoutBusy] = useState(false);
  const [rightOpen, setRightOpen] = useState(false);
  const draftsRef = useRef(new Map<string, string>());

  useChatLinks(session);
  useUnreadAlerts(session.conversations.reduce((n, c) => n + (c.isMuted ? 0 : c.unreadCount), 0));
  const activeId = session.activeConversationId;
  useHistoryBack({ isActive: !!activeId, onBack: () => void session.selectConversation(null) });
  useHistoryBack({ isActive: rightOpen, onBack: () => setRightOpen(false) });
  useHistoryBack({ isActive: menuOpen, shouldBeReplaced: true, onBack: () => setMenuOpen(false) });
  const activeConv = session.conversations.find((c) => c.id === activeId);
  const all = session.chatList(search, 'all');
  const buckets = {
    all,
    personal: all.filter((i) => i.kind === 'direct'),
    group: all.filter((i) => i.kind === 'group'),
    unread: all.filter((i) => i.unreadCount > 0),
  };
  const items = buckets[filter];
  useEffect(() => {
    const update = () => setTheme(getStoredTheme());
    window.addEventListener('loom-theme', update);
    return () => window.removeEventListener('loom-theme', update);
  }, []);
  useEffect(() => {
    if (activeId) setRightOpen(false);
  }, [activeId]);

  useEffect(() => {
    if (!menuOpen) return;
    const onKey = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setMenuOpen(false);
    };
    document.addEventListener('keydown', onKey);
    return () => document.removeEventListener('keydown', onKey);
  }, [menuOpen]);

  const openChat = (id: string) => {
    setRightOpen(false);
    void session.selectConversation(id);
  };

  return (
    <Player session={session}>
      <ReadingControl />
      <div
        id="Main"
        className={`messenger-root ${activeId ? 'chat-open' : ''} ${rightOpen && activeConv ? 'has-right-panel' : ''}`}
      >
        <div className="wallpaper" aria-hidden="true" />
        <aside id="LeftColumn" aria-label="Chat list">
          {modal === 'newGroup' ? <NewGroup session={session} close={() => setModal(null)} /> : <>
          <div className="left-header">
            {activeId && (
              <button
                type="button"
                className="ui-icon-btn mobile-only mobile-header-menu"
                onClick={() => session.selectConversation(null)}
                aria-label="Show chat list"
              >
                <Icon name="arrow-left" />
              </button>
            )}
            <div style={{ position: 'relative' }}>
              <button
                type="button"
                className="ui-icon-btn"
                aria-label="Main menu"
                aria-expanded={menuOpen}
                onClick={() => setMenuOpen((v) => !v)}
              >
                <Icon name="hamburger" />
              </button>
              {menuOpen && (
                <>
                  <div
                    style={{ position: 'fixed', inset: 0, zIndex: 60 }}
                    onClick={() => setMenuOpen(false)}
                  />
                  <div className="menu-popover left-menu" role="menu">
                    <Accounts ready remembered={session.savedSession} />
                    <button
                      type="button"
                      className="menu-item"
                      onClick={() => {
                        setMenuOpen(false);
                        setModal('newChat');
                      }}
                    >
                      <Icon name="edit" size={20} /> <span className="menu-item-label">New message</span>
                    </button>
                    <button
                      className="menu-item"
                      onClick={() => {
                        setMenuOpen(false);
                        setModal('newGroup');
                      }}
                    >
                      <Icon name="group" /> New group
                    </button>
                    <button
                      type="button"
                      className="menu-item"
                      onClick={() => {
                        setMenuOpen(false);
                        setModal('contacts');
                      }}
                    >
                      <Icon name="user" size={20} /> <span className="menu-item-label">Contacts</span>
                    </button>
                    <button
                      type="button"
                      className="menu-item"
                      onClick={() => {
                        setMenuOpen(false);
                        void session.openSavedMessages();
                      }}
                    >
                      <Icon name="bookmark" size={19} />{' '}
                      <span className="menu-item-label">Saved Messages</span>
                    </button>
                    <button
                      type="button"
                      className="menu-item"
                      onClick={() => {
                        setMenuOpen(false);
                        setModal('settings');
                      }}
                    >
                      <Icon name="settings" size={20} /> <span className="menu-item-label">Settings</span>
                    </button>
                    <button
                      type="button"
                      className="menu-item"
                      onClick={() => {
                        setMenuOpen(false);
                        setModal('link');
                      }}
                    >
                      <Icon name="qr" size={20} /> <span className="menu-item-label">Link a device</span>
                    </button>
                    <div className="menu-separator" />
                    <button
                      type="button"
                      className="menu-item"
                      onClick={() => {
                        const next = theme === 'dark' ? 'light' : 'dark';
                        setTheme(next);
                        applyTheme(next);
                        setMenuOpen(false);
                      }}
                    >
                      <Icon name={theme === 'dark' ? 'sun' : 'moon'} size={19} />{' '}
                      <span className="menu-item-label">
                        {theme === 'dark' ? 'Light mode' : 'Night mode'}
                      </span>
                      <span className={`menu-switch ${theme === 'dark' ? 'on' : ''}`} />
                    </button>
                    <button
                      type="button"
                      className="menu-item"
                      onClick={() => {
                        setMenuOpen(false);
                        setModal('nodeInfo');
                      }}
                    >
                      <Icon name="shield-check" size={19} />{' '}
                      <span className="menu-item-label">Server security</span>
                    </button>
                    <div className="menu-separator" />
                    <button
                      type="button"
                      className="menu-item menu-item-danger"
                      onClick={() => {
                        setMenuOpen(false);
                        setLogoutConfirm(true);
                      }}
                    >
                      <Icon name="logout" size={20} /> <span className="menu-item-label">Log out</span>
                    </button>
                  </div>
                </>
              )}
            </div>

            <SearchInput placeholder="Search" label="Search chats and messages" value={search} onChange={setSearch} resultsItemSelector="#LeftColumn .chat-list button" />
            <button
              className="ui-icon-btn"
              title="Lock Loom"
              aria-label="Lock Loom"
              onClick={async () => {
                if (
                  'hasLock' in session.store &&
                  typeof session.store.hasLock === 'function' &&
                  (await session.store.hasLock())
                ) {
                  location.reload();
                } else {
                  setModal('settings');
                  session.setNotice('Set a passcode in Security & data first.');
                }
              }}
            >
              <Icon name="lock" />
            </button>
          </div>
          <div id="LoomPlayerHost" />
          <ChatFolders
            labels={['All', 'Personal', 'Groups', 'Unread']}
            counts={Object.values(buckets).map((rows) => rows.filter((row) => row.unreadCount > 0).length)}
            activeChatFolder={Object.keys(buckets).indexOf(filter)}
            select={(i) => setFilter((Object.keys(buckets) as (keyof typeof buckets)[])[i])}
          >
            {(session.syncStatus === 'reconnecting' ||
              session.syncStatus === 'offline' ||
              session.syncStatus === 'syncing') && (
              <div className="connection-banner">
                <span className="spinner spinner-dark" style={{ width: '0.95rem', height: '0.95rem' }} />
                <span>
                  {session.syncStatus === 'offline'
                    ? 'Offline — messages stay queued'
                    : session.syncStatus === 'reconnecting'
                      ? 'Reconnecting realtime…'
                      : 'Syncing encrypted history…'}
                </span>
              </div>
            )}

            {items.length === 0 ? (
              <div className="chat-list" role="list" aria-label="Conversations">
                <div
                  style={{
                    textAlign: 'center',
                    padding: '3rem 1.5rem',
                    color: 'var(--color-text-secondary)',
                    fontSize: '0.875rem',
                  }}
                >
                  <p>{search || filter === 'unread' ? 'No chats match this view.' : 'No conversations yet.'}</p>
                  {!search && filter === 'all' && (
                    <button type="button" className="btn btn-primary" onClick={() => setModal('newChat')}>
                      Start a conversation
                    </button>
                  )}
                </div>
              </div>
            ) : (
              <WebA
                kind="chats"
                active={activeId}
                open={openChat}
                rows={items.map((item) => ({ ...item, photo: session.peerPhoto(item.peerAddress) }))}
              />
            )}
          </ChatFolders>

          <button
            type="button"
            className="compose-fab"
            aria-label="New message"
            title="New message"
            onClick={() => setModal('newChat')}
          >
            <Icon name="edit" size={23} />
          </button>
          </>}
        </aside>

        <main id="MiddleColumn" aria-label="Conversation">
          <WebA kind="resize" />
          {activeConv && activeId ? (
            <ConversationView
              key={activeId}
              session={session}
              conversationId={activeId}
              drafts={draftsRef.current}
              onBack={() => void session.selectConversation(null)}
              onOpenInfo={() => setRightOpen((v) => !v)}
              onOpenSettings={() => setModal('settings')}
            />
          ) : (
            <div className="messages-empty-state" />
          )}
        </main>

        {rightOpen && activeConv && activeId && (
          <RightPanel
            key={activeId}
            session={session}
            conversationId={activeId}
            onClose={() => setRightOpen(false)}
          />
        )}


        {(modal === 'newChat' || modal === 'contacts') && (
          <NewContactModal
            contactsOnly={modal === 'contacts'}
            session={session}
            onClose={() => setModal(null)}
            onOpened={() => {
              setRightOpen(false);
            }}
          />
        )}
        {modal === 'settings' && (
          <SettingsModal
            session={session}
            onClose={() => setModal(null)}
            onOpenLink={() => setModal('link')}
            onOpenRecovery={() => setModal('recovery')}
            onLogout={() => setLogoutConfirm(true)}
          />
        )}
        {modal === 'link' && <LinkDeviceModal session={session} onClose={() => setModal(null)} />}
        {modal === 'recovery' && <RecoveryRevealModal session={session} onClose={() => setModal(null)} />}
        {modal === 'nodeInfo' && <NodeInfoModal session={session} onClose={() => setModal(null)} />}

        {logoutConfirm && (
          <ConfirmDialog
            title="Log out of Loom Web?"
            body="This removes this browser's session, cached encrypted history and locally stored device keys. Your account on Loom Node and other devices are unaffected. Make sure you have your 24 recovery words or a linked device to sign in again."
            confirmLabel="Log out & wipe keys"
            danger
            busy={logoutBusy}
            onCancel={() => setLogoutConfirm(false)}
            onConfirm={() => {
              setLogoutBusy(true);
              void session
                .logout(true)
                .then(() => {
                  if (session.savedSession) registerSlot(false);
                })
                .catch(() => {
                  session.phase = 'auth';
                  session.setError('Local wipe could not be confirmed. Reload Loom and retry before leaving this browser.');
                })
                .finally(() => {
                  setLogoutBusy(false);
                  setLogoutConfirm(false);
                  setModal(null);
                });
            }}
          />
        )}
      </div>
    </Player>
  );
}
