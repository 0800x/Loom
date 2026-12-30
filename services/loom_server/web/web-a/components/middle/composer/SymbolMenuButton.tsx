// Adapted from ResponsiveHoverButton and SymbolMenuButton in telegram-tt 205684bc.
import { useEffect, useRef } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import { EmojiPicker } from '../../../../src/components/messenger/EmojiPicker';
import type { LoomSession, VisibleMessage } from '../../../../src/lib/loom/session';
const BUTTON_ACTIVATE_DELAY = 200;

export function SymbolMenuButton({
  open,
  toggle,
  session,
  choose,
  insert,
  messages,
}: {
  open: boolean;
  toggle: (open: boolean) => void;
  session: LoomSession;
  choose: (files: File[]) => void;
  insert: (emoji: string) => void;
  messages?: VisibleMessage[];
}) {
  const timer = useRef<number>(undefined);
  const mouse = useRef(false);
  const trigger = useRef<HTMLButtonElement>(null);
  const cancel = () => clearTimeout(timer.current);
  useEffect(() => cancel, []);
  function leave() {
    cancel();
    if (mouse.current) timer.current = window.setTimeout(() => toggle(false), 300);
  }
  return (
    <>
      <button
        type="button"
        className="ui-icon-btn"
        ref={trigger}
        aria-label="Open emoji picker"
        title="Emoji"
        aria-expanded={open}
        onPointerEnter={(e) => {
          cancel();
          mouse.current = e.pointerType === 'mouse' && matchMedia('(hover: hover)').matches;
          if (mouse.current && !open)
            timer.current = window.setTimeout(() => toggle(true), BUTTON_ACTIVATE_DELAY);
        }}
        onPointerDown={(e) => {
          if (e.pointerType !== 'mouse') mouse.current = false;
        }}
        onPointerLeave={leave}
        onClick={(e) => {
          cancel();
          toggle(mouse.current && e.detail > 0 ? true : !open);
        }}
      >
        <Icon name="smile" />
      </button>
      {open && (
        <EmojiPicker
          session={session}
          messages={messages}
          onSelect={insert}
          trigger={trigger}
          onEnter={cancel}
          onLeave={leave}
          onClose={() => toggle(false)}
          choose={(files) => {
            toggle(false);
            choose(files);
          }}
        />
      )}
    </>
  );
}
