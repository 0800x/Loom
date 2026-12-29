// Adapted from Ajaxy/telegram-tt@5ccf8da (GPL-3.0-or-later). See UPSTREAM-NOTICE.md.
import { useEffect, useRef } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import LiveWaveformRenderer, { livePeaks, profilePeaks } from '../../../util/voiceRecording/liveWaveformRenderer';
import styles from './VoiceRecordBar.module.scss';

const MILLISECONDS_IN_SECOND = 1000, HUNDREDTH_IN_MS = 10, MINUTE = 60, HOUR = 3600;
export function formatVoiceRecordDuration(durationInMs: number) {
  const hundredths = Math.floor((durationInMs % MILLISECONDS_IN_SECOND) / HUNDREDTH_IN_MS);
  const duration = Math.floor(durationInMs / MILLISECONDS_IN_SECOND);
  const seconds = duration % MINUTE;
  const minutes = Math.floor(duration / MINUTE) % MINUTE;
  const hours = Math.floor(duration / HOUR) % MINUTE;
  const minuteText = String(minutes).padStart(hours > 0 ? 2 : 1, '0');
  const hourText = hours > 0 ? `${String(hours).padStart(2, '0')}:` : '';
  return `${hourText}${minuteText}:${String(seconds).padStart(2, '0')},${String(hundredths).padStart(2, '0')}`;
}

export function VoiceRecordBar({ stream, elapsed, isPaused, onCancel, onToggle, locked }: {
  stream: MediaStream; elapsed: () => number; isPaused: boolean; locked: boolean;
  onCancel: () => void; onToggle: () => void;
}) {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const timerRef = useRef<HTMLSpanElement>(null);
  useEffect(() => {
    const canvas = canvasRef.current!;
    const renderer = new LiveWaveformRenderer(canvas);
    const observer = new ResizeObserver(([entry]) => renderer.handleResize(entry.contentRect.width, entry.contentRect.height));
    observer.observe(canvas);
    const profile = profilePeaks.get(stream) || [];
    if (profile.length) renderer.setPeaks(profile);
    profilePeaks.set(stream, profile);
    livePeaks.set(stream, peak => {
      if (!isPaused && profile.length < 6400) {
        profile.push(peak);
        renderer.pushPeak(peak);
      }
    });
    const interval = setInterval(() => {
      if (timerRef.current) timerRef.current.textContent = formatVoiceRecordDuration(elapsed());
    }, 30);
    return () => {
      clearInterval(interval);
      livePeaks.delete(stream);
      observer.disconnect();
      renderer.destroy();
    };
  }, [stream, elapsed, isPaused]);

  return (
    <div className={styles.root} data-testid="voice-record-bar">
      <button type="button" className="ui-icon-btn" aria-label="Cancel recording" onClick={onCancel}>
        <Icon name="delete" className={styles.deleteIcon} />
      </button>
      <div className={styles.pill}>
        <span className={styles.recordIndicator} aria-hidden>{locked ? <Icon name="lock" size={18} /> : '●'}</span>
        <canvas ref={canvasRef} className={styles.waveform} />
        <span ref={timerRef} className={styles.timer} dir="ltr" />
      </div>
      <button type="button" className="ui-icon-btn" aria-label={isPaused ? 'Resume recording' : 'Pause recording'} onClick={onToggle}>
        <Icon name={isPaused ? 'microphone' : 'pause-circle'} size={24} className={styles.swapIconActive} />
      </button>
    </div>
  );
}
