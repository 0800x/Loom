import { useState, type RefObject } from 'react';
import { Icon } from '../ui/Icon';
import { formatVoiceRecordDuration } from '../../../web-a/components/middle/composer/VoiceRecordBar';

const time = (n: number) => formatVoiceRecordDuration(n * 1000).split(',')[0];

export function PreviewPlayback({url, video, player, setDuration}: {
  url: string; video: boolean; player: RefObject<HTMLVideoElement | null>; setDuration(n: number): void;
}) {
  const [playing, play] = useState(false);
  const [position, move] = useState(0);
  const [length, size] = useState(0);
  const [failed, fail] = useState(false);
  function toggle() {
    const element = player.current;
    if (!element) return;
    if (element.paused) void element.play().catch(e => { if (e.name !== 'AbortError') fail(true); });
    else element.pause();
  }
  // One HTMLMediaElement for audio and video so sending can stop playback before upload.
  return <>
    <video hidden={!video} ref={player} src={url || undefined} playsInline preload="metadata"
      onClick={toggle} onPlay={() => { play(true); fail(false); }} onPause={() => play(false)}
      onTimeUpdate={e => move(e.currentTarget.currentTime)}
      onError={() => fail(true)}
      onDurationChange={e => {
        const d = e.currentTarget.duration;
        if (Number.isFinite(d)) { size(d); setDuration(d); }
      }} />
    <div className="preview-playback" dir="ltr">
      <button type="button" onClick={toggle} aria-label={playing ? 'Pause attachment' : 'Play attachment'}>
        <Icon name={playing ? 'pause-circle' : 'play'} />
      </button>
      {failed ? <span role="status">No preview. You can still send the original.</span> : <>
        <input aria-label="Seek attachment" type="range" min={0} step={0.05} max={length || 1}
          value={position} disabled={!length}
          onChange={e => { if (player.current) player.current.currentTime = Number(e.target.value); }} />
        <time>{time(position)} / {time(length)}</time>
      </>}
    </div>
  </>;
}
