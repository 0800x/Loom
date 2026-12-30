// Adapted from Ajaxy/telegram-tt@205684bc643666f9b8897a705d88a4b00aa69532
// src/components/left/main/ChatFolders.tsx and LeftMain.scss (GPL-3.0-or-later).
// Loom supplies each rendered folder and handles its own navigation.
import { useLayoutEffect, useRef, type ReactNode } from 'react';
import { WebA } from '../../../../src/components/messenger/WebA';
import './ChatFolders.scss';

type Props = {
  labels: string[];
  counts: number[];
  activeChatFolder: number;
  select: (index: number) => void;
  children: ReactNode;
};

export function ChatFolders({ labels, counts, activeChatFolder, select, children }: Props) {
  const transitionRef = useRef<HTMLDivElement>(null);
  const from = useRef<{ x: number; y: number } | null>(null);
  const last = useRef(activeChatFolder);
  const positions = useRef(new Map<number, number>());
  const list = () => transitionRef.current?.querySelector<HTMLElement>('.chat-list');
  function openFolder(index: number) {
    if (activeChatFolder === index) {
      list()?.scrollTo({ top: 0, behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth' });
      return;
    }
    positions.current.set(activeChatFolder, list()?.scrollTop ?? 0);
    select(index);
  }
  useLayoutEffect(() => {
    const delta = activeChatFolder - last.current;
    last.current = activeChatFolder;
    const element = list();
    if (!element || !delta) return;
    element.scrollTop = positions.current.get(activeChatFolder) ?? 0;
    if (document.body.classList.contains('no-page-transitions')
      || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    const animation = element.animate?.([
      { transform: 'translate3d(' + (delta > 0 ? 100 : -100) + '%,0,0)' },
      { transform: 'translate3d(0,0,0)' },
    ], { duration: 250, easing: 'cubic-bezier(.33,1,.68,1)' });
    return () => animation?.cancel();
  }, [activeChatFolder]);

  return (
    <div className="ChatFolders">
      <div className="ChatFolders-content with-tabs" ref={transitionRef}
        onTouchStart={event => {
          const touch = event.touches[0];
          from.current = event.touches.length === 1 && touch.clientX > 24
            && touch.clientX < window.innerWidth - 24 && (event.target as Element).closest('.chat-list')
            ? { x: touch.clientX, y: touch.clientY } : null;
        }}
        onTouchCancel={() => { from.current = null; }}
        onTouchEnd={event => {
          const origin = from.current;
          from.current = null;
          if (!origin || event.touches.length) return;
          const dx = event.changedTouches[0].clientX - origin.x;
          const dy = event.changedTouches[0].clientY - origin.y;
          if (Math.abs(dx) < Math.max(50, Math.abs(dy) * 2)) return;
          const next = dx < 0 ? Math.min(activeChatFolder + 1, labels.length - 1) : Math.max(0, activeChatFolder - 1);
          if (next !== activeChatFolder) openFolder(next);
        }}>
        <WebA kind="folders" labels={labels} counts={counts} index={activeChatFolder} select={openFolder} />
        {children}
      </div>
    </div>
  );
}
