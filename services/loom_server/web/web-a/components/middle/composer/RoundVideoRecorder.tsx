// Adapted from Ajaxy/telegram-tt@5ccf8da (GPL-3.0-or-later). See UPSTREAM-NOTICE.md.
import { memo, useRef, useEffect, useState } from 'react';
import { createPortal } from 'react-dom';
import styles from './RoundVideoRecorder.module.scss';

const SIZE = 240;
const STROKE_WIDTH = 2.5;
const PROGRESS_MARGIN = 2;
const CENTER = SIZE / 2;
const RADIUS = CENTER - STROKE_WIDTH - PROGRESS_MARGIN;
const CIRCUMFERENCE = 2 * Math.PI * RADIUS;

export const RoundVideoRecorder = memo(function RoundVideoRecorder({
  previewStream, getProgress, isPaused,
}: { previewStream: MediaStream; getProgress: () => number; isPaused: boolean }) {
  const videoRef = useRef<HTMLVideoElement>(null);
  const circleRef = useRef<SVGCircleElement>(null);
  const [ready, setReady] = useState(false);
  useEffect(() => {
    const videoEl = videoRef.current;
    if (!videoEl || !previewStream) return undefined;


    videoEl.srcObject = previewStream;
    videoEl.muted = true;
    videoEl.playsInline = true;
    void videoEl.play().catch(() => undefined);

    return () => {
      videoEl.pause();
      // eslint-disable-next-line no-null/no-null
      videoEl.srcObject = null;
    };
  }, [previewStream]);


  useEffect(() => {
    const video = videoRef.current!;
    if (isPaused) video.pause();
    else void video.play().catch(() => undefined);
    let rafId: number;
    function updateProgress() {
      if (circleRef.current) circleRef.current.style.strokeDashoffset = String(CIRCUMFERENCE * (1 - getProgress()));
      rafId = requestAnimationFrame(updateProgress);
    }
    updateProgress();
    return () => cancelAnimationFrame(rafId);
  }, [getProgress, isPaused]);

  return createPortal(
    <div className={styles.root + (ready ? ' open' : '')}>
      <video ref={videoRef} className={styles.video} muted playsInline onPlaying={() => setReady(true)} />
      <svg className={styles.progress} viewBox={`0 0 ${SIZE} ${SIZE}`}>
          <circle
            ref={circleRef}
            cx={CENTER}
            cy={CENTER}
            r={RADIUS}
            className={styles.progressCircle}
            transform={`rotate(-90, ${CENTER}, ${CENTER})`}
            strokeWidth={STROKE_WIDTH}
            strokeDasharray={CIRCUMFERENCE}
            strokeDashoffset={CIRCUMFERENCE}
          />
        </svg>
    </div>, document.body);
});
