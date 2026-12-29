// Adapted from telegram-tt AudioPlayer. Decryption, queue and source lifetime stay in Loom.
import { useEffect, useRef, type ReactNode } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import styles from './AudioPlayer.module.scss';
export function AudioPlayer({
  playing,
  loading,
  toggle,
  move,
  close,
  expanded,
  expand,
  title,
  artist,
  cover,
  position,
  children,
  queue,
}: {
  playing: boolean;
  loading: boolean;
  toggle: () => void;
  move: (step: number) => void;
  close: () => void;
  expanded: boolean;
  expand: (open: boolean) => void;
  title: string;
  artist: string;
  cover?: string;
  position: string;
  children: ReactNode;
  queue: ReactNode;
}) {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!expanded) return;
    function dismiss(event: PointerEvent) {
      if (!ref.current?.contains(event.target as Node)) expand(false);
    }
    function key(event: KeyboardEvent) {
      if (event.key === 'Escape') expand(false);
    }
    document.addEventListener('pointerdown', dismiss);
    document.addEventListener('keydown', key);
    return () => {
      document.removeEventListener('pointerdown', dismiss);
      document.removeEventListener('keydown', key);
    };
  }, [expanded, expand]);
  return (
    <div ref={ref} className="web-player">
      <div className={[styles.root, styles.fullWidthPlayer, styles.islandPlayer, 'player-strip'].join(' ')}>
        <button className="ui-icon-btn" aria-label="Previous track" onClick={() => move(-1)}>
          <Icon name="skip-previous" />
        </button>
        <button className="ui-icon-btn" aria-label="Toggle playback" onClick={toggle}>
          {loading ? <span className="spinner" /> : <Icon name={playing ? 'pause' : 'play'} />}
        </button>
        <button className="ui-icon-btn" aria-label="Next track" onClick={() => move(1)}>
          <Icon name="skip-next" />
        </button>
        {cover && <img src={cover} width={32} height={32} alt="" />}
        <button
          className={'track-title ' + styles.content}
          aria-expanded={expanded}
          onClick={() => expand(!expanded)}
        >
          <strong dir="auto">{title}</strong>
          <small dir="auto">
            {artist} · {position}
          </small>
        </button>
        <button className="ui-icon-btn" aria-label="Queue" onClick={() => expand(!expanded)}>
          <Icon name="list" />
        </button>
        <button className="ui-icon-btn" aria-label="Close player" onClick={close}>
          <Icon name="close" />
        </button>
        {children}
      </div>
      {expanded && queue}
    </div>
  );
}
