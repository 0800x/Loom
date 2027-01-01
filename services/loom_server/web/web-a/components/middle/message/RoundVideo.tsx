// Adapted from Ajaxy/telegram-tt@205684b, GPL-3.0-or-later. See UPSTREAM-NOTICE.md.
import { useRef, useState } from 'react';
import { Icon } from '../../../../src/components/ui/Icon';
import { formatVoiceRecordDuration } from '../composer/VoiceRecordBar';
import useRoundVideoSeek, { getRingPoint } from '../hooks/useRoundVideoSeek';
import './RoundVideo.scss';

const CENTER = 120, RADIUS = CENTER - 6, CIRCUMFERENCE = RADIUS * 2 * Math.PI;
const formatTime = (seconds: number) => formatVoiceRecordDuration(seconds * 1000).split(',')[0];

export function RoundVideo({ url, durationMs, onError }: {
  url: string; durationMs: number; onError: () => void;
}) {
  const player = useRef<HTMLVideoElement>(null);
  const ref = useRef<HTMLDivElement>(null);
  const [playing, setPlaying] = useState(false);
  const [ready, setReady] = useState(false);
  // MediaRecorder WebM files can report Infinity until playback ends.
  const [duration, setDuration] = useState(Number.isFinite(durationMs) && durationMs > 0 ? durationMs / 1000 : 0);
  const [progress, previewProgress] = useState(0);
  const canSeek = ready && duration > 0;
  const seek = useRoundVideoSeek({ref, player, duration, canSeek, getProgress: () => progress, previewProgress});
  const thumb = getRingPoint(progress, CENTER, RADIUS);
  function update() {
    const el = player.current;
    if (!el || seek.isSeeking()) return;
    if (duration) previewProgress(Math.min(1, el.currentTime / duration));
  }
  function toggle() {
    const el = player.current;
    if (!el) return;
    if (!el.paused) el.pause();
    else void el.play().catch(e => { if (e.name !== 'AbortError') onError(); });
  }
  return <div className="RoundVideo" dir="ltr">
    <button className="video-wrapper" type="button" onClick={toggle}
      aria-label={playing ? 'Pause video message' : 'Play video message'}>
      <video src={url} ref={player} autoPlay playsInline onError={onError}
        onLoadedMetadata={() => setReady(true)}
        onDurationChange={e => {
          const seconds = e.currentTarget.duration;
          if (Number.isFinite(seconds) && seconds > 0) setDuration(seconds);
        }}
        onTimeUpdate={update} onSeeked={update}
        onPlay={() => setPlaying(true)} onPause={() => setPlaying(false)} />
      {!playing && <span className="play-wrapper"><Icon name="play" size={28}/></span>}
    </button>
    <div ref={ref} className="progress" role={canSeek ? 'slider' : undefined}
      tabIndex={canSeek ? 0 : undefined} aria-label={canSeek ? 'Seek video message' : undefined}
      aria-valuemin={0} aria-valuemax={duration} aria-valuenow={progress * duration}
      aria-valuetext={formatTime(progress * duration)}
      onPointerDown={seek.handleSeekStart} onPointerMove={seek.handleSeekMove}
      onPointerUp={seek.handleSeekEnd} onPointerCancel={seek.handleSeekCancel}
      onLostPointerCapture={seek.handleSeekCancel} onKeyDown={seek.handleSeekKeyDown}>
      <svg viewBox="0 0 240 240" aria-hidden="true">
        <circle cx={CENTER} cy={CENTER} r={RADIUS} className="progress-circle"
          transform="rotate(-90,120,120)" strokeDasharray={CIRCUMFERENCE}
          strokeDashoffset={(1 - progress) * CIRCUMFERENCE} />
        {canSeek && <>
          <circle className="progress-hit-area" cx={CENTER} cy={CENTER} r={RADIUS} />
          <circle className="progress-thumb" cx={thumb.x} cy={thumb.y} r="4" />
        </>}
      </svg>
    </div>
    {duration > 0 && <time>{formatTime(progress ? progress * duration : Math.ceil(duration))}</time>}
  </div>;
}
