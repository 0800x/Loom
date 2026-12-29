// Adapted from Ajaxy/telegram-tt 5ccf8da8192c3013ef64609d4624dc94b33a3c6a.
// Alexander Zinchuk and telegram-tt contributors, GPL-3.0-or-later.

import { memo, useRef, useState, type PointerEvent } from 'react';
import styles from './PlayerSeekLine.module.scss';

type OwnProps = {
  duration: number;
  time: number;
  audio: HTMLAudioElement | null;
  onSeek: (time: number) => void;
  resume: () => void;
};

const clamp = (n: number) => Math.min(1, Math.max(0, n));

// Pointer capture replaces captureEvents. Loom owns the playing element and decrypted source.
const PlayerSeekLine = ({ duration, time, audio, onSeek, resume }: OwnProps) => {
  const [previewProgress, preview] = useState<number>();
  const isSeekingRef = useRef<number | null>(null);
  const wasPlayingRef = useRef(false);
  const progress = previewProgress ?? (duration ? clamp(time / duration) : 0);

  function progressFromClientX(e: PointerEvent<HTMLDivElement>) {
    const { left, width } = e.currentTarget.getBoundingClientRect();
    return width ? clamp((e.clientX - left) / width) : 0;
  }
  function handleCapture(e: PointerEvent<HTMLDivElement>) {
    if (!duration || e.button !== 0 || !e.isPrimary || isSeekingRef.current !== null) return;
    isSeekingRef.current = e.pointerId;
    e.currentTarget.setPointerCapture(e.pointerId);
    preview(progressFromClientX(e));
  }
  function handleDrag(e: PointerEvent<HTMLDivElement>) {
    if (isSeekingRef.current !== e.pointerId) return;
    if (!wasPlayingRef.current && audio && !audio.paused) {
      wasPlayingRef.current = true;
      audio.pause();
    }
    preview(progressFromClientX(e));
  }
  function handleRelease(e: PointerEvent<HTMLDivElement>) {
    if (isSeekingRef.current !== e.pointerId) return;
    isSeekingRef.current = null;
    preview(undefined);
    if (duration && e.type === 'pointerup') onSeek(progressFromClientX(e) * duration);
    if (wasPlayingRef.current) {
      wasPlayingRef.current = false;
      resume();
    }
  }

  return (
    <div className={styles.root}>
      <div
        className={[styles.line, previewProgress !== undefined ? styles.seeking : ''].join(' ')}
        role="slider" aria-label="Track position" tabIndex={duration ? 0 : -1}
        aria-valuemin={0} aria-valuemax={duration} aria-valuenow={progress * duration}
        onPointerDown={handleCapture} onPointerMove={handleDrag}
        onPointerUp={handleRelease} onPointerCancel={handleRelease} onLostPointerCapture={handleRelease}
        onKeyDown={(e) => {
          const targets: Record<string, number> = {
            ArrowLeft: time - 5, ArrowDown: time - 5, ArrowRight: time + 5, ArrowUp: time + 5,
            Home: 0, End: duration,
          };
          if (Object.hasOwn(targets, e.key)) {
            e.preventDefault();
            onSeek(targets[e.key]);
          }
        }}
      >
        <div className={styles.clip}>
          <div className={styles.track} />
          <div className={styles.fill} style={{ transform: 'scaleX(' + progress + ')' }} />
        </div>
      </div>
    </div>
  );
};

export default memo(PlayerSeekLine);
