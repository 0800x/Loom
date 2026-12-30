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
  previewStream, getProgress, isPaused, switchCamera,
}: { previewStream: MediaStream; getProgress: () => number; isPaused: boolean; switchCamera?: () => Promise<void> }) {
  const [switching, setSwitching] = useState(false);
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
      {switchCamera && (
        <button className={styles.switchCamera} type="button" aria-label="Switch camera"
          disabled={switching} aria-busy={switching}
          onClick={async () => {
            setSwitching(true);
            try { await switchCamera(); } finally { setSwitching(false); }
          }}>
          <svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="currentColor"
            strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
            <path d="M3 10a9 9 0 0 1 16-3l1 2m0-5v5h-5M21 14a9 9 0 0 1-16 3l-1-2m0 5v-5h5"/>
            <circle cx="12" cy="12" r="3"/>
          </svg>
        </button>
      )}
    </div>, document.body);
});
