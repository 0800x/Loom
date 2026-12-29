// Playback adapted from Ajaxy/telegram-tt@205684b VoiceRecordBar (see UPSTREAM-NOTICE.md).
import { useEffect, useRef, useState } from 'react';
import LiveWaveformRenderer from '../../../web-a/util/voiceRecording/liveWaveformRenderer';
import { formatVoiceRecordDuration } from '../../../web-a/components/middle/composer/VoiceRecordBar';
import { recordingDuration, recordingPeaks, isVideoNote } from '../../lib/loom/media';
import { VideoTrim } from './VideoTrim';
import type { MediaTrim } from '../../../web-a/components/ui/mediaEditor/video/TrimTimeline';
import { Transcript } from '../../speech/LocalSpeech';
import { Icon } from '../ui/Icon';

export function RecordingReview({ file, url, close, submit, progress, error, caption, write, trim, change, bind, abort }: {
  trim?: MediaTrim; change(value?: MediaTrim): void; bind(el: HTMLVideoElement | null): void; abort(): void;
  file: File; url: string; close(): void; submit(): Promise<void>; progress: number | null;
  error: string; caption: string; write(value: string): void;
}) {
  const video = isVideoNote(file);
  const media = useRef<HTMLMediaElement | null>(null);
  const canvas = useRef<HTMLCanvasElement>(null);
  const renderer = useRef<LiveWaveformRenderer | null>(null);
  const [playing, play] = useState(false);
  const [position, seek] = useState(0);
  const [duration, length] = useState((recordingDuration(file) || 0) / 1000);
  const [unavailable, warn] = useState(false);
  const [editing, edit] = useState(false);
  const [rate, setRate] = useState(1);
  const [trimming, showTrim] = useState(false);
  const peaks = recordingPeaks.get(file);
  const busy = progress !== null;
  useEffect(() => {
    const element = media.current!;
    const wave = canvas.current;
    if (!wave || !peaks?.length) return;
    const bars = renderer.current = new LiveWaveformRenderer(wave);
    const observer = new ResizeObserver(([entry]) => {
      bars.handleResize(entry.contentRect.width, entry.contentRect.height);
      bars.setPeaks(peaks);
    });
    observer.observe(wave);
    bars.setSeekable(true);
    bars.onSeek = ratio => { if (element.readyState) element.currentTime = duration * ratio; };
    return () => { observer.disconnect(); bars.destroy(); renderer.current = null; };
  }, [duration, peaks]);
  useEffect(() => { renderer.current?.setProgress(position / (duration || 1)); }, [position, duration]);
  const toggle = () => {
    const el = media.current!;
    if (el.paused) void el.play().catch(e => { if (e.name !== 'AbortError') warn(true); });
    else el.pause();
  };
  const handlers = {
    src: url || undefined, preload: 'auto',
    onPlay: () => { play(true); warn(false); }, onPause: () => play(false),
    onError: () => warn(true),
    onTimeUpdate: () => seek(media.current?.currentTime || 0),
    onDurationChange: () => {
      const seconds = media.current?.duration;
      if (seconds && Number.isFinite(seconds)) length(seconds);
    },
  };
  return <section className="record-review" aria-label={video ? 'Video message preview' : 'Voice message preview'}
    onKeyDown={e => { if (e.key === 'Escape' && !busy) { e.stopPropagation(); editing ? edit(false) : close(); } }}>
    {video ? <button className="round-review" type="button" disabled={busy} onClick={toggle}
      aria-label={playing ? 'Pause video' : 'Play video'}>
      <video playsInline ref={el => { media.current = el; bind(el); }} {...handlers} />
      {!playing && <Icon name="play" size={40} />}
    </button> : <audio hidden ref={el => { media.current = el; }} {...handlers} />}
    <div className="review-row">
      <button type="button" className="ui-icon-btn" disabled={busy} aria-label="Cancel attachment" onClick={close}><Icon name="delete" /></button>
      <button type="button" className="review-action" disabled={busy} aria-label={playing ? 'Pause preview' : 'Play preview'} onClick={toggle}>
        {playing ? <svg width="20" height="20" viewBox="0 0 20 20" fill="currentColor"><path d="M4 3h4v14H4zm8 0h4v14h-4z"/></svg> : <Icon name="play" />}
      </button>
      <div className="review-track" dir="ltr">
        {peaks?.length ? <canvas ref={canvas} aria-hidden="true" /> : null}
        <input aria-label="Seek recording" type="range" min="0" max={duration || 1} step=".01" value={position}
          disabled={busy} onChange={e => { if (media.current?.readyState) media.current.currentTime = Number(e.target.value); }} />
      </div>
      <time dir="ltr">{formatVoiceRecordDuration((position ? Math.floor(position) : Math.max(1, Math.round(duration))) * 1000).split(',')[0]}</time>
      <button type="button" className="ui-icon-btn" disabled={busy} aria-expanded={editing} aria-label="Add caption" onClick={() => edit(!editing)}><Icon name="edit" /></button>
      <button type="button" className="review-action" disabled={busy} aria-label="Send" onClick={() => { media.current?.pause(); void submit(); }}><Icon name="send" /></button>
    </div>
    {editing && <div className="review-extra">
      <button type="button" disabled={busy} aria-label="Playback speed" onClick={() => {
        const next = rate === 2 ? 1 : rate + .5;
        media.current!.playbackRate = next;
        setRate(next);
      }}>{rate}×</button>
      {video && duration > 1 && <button type="button" disabled={busy} onClick={() => showTrim(!trimming)}>Trim</button>}
      <Transcript source={async () => file} insert={text => write([caption, text].filter(Boolean).join(' ').slice(0,30000))} />
    </div>}
    {trimming && editing && !busy && media.current instanceof HTMLVideoElement &&
      <VideoTrim player={media.current} duration={duration} trim={trim} change={change} />}
    {busy && trim && progress < .5 && <button type="button" aria-label="Cancel export" onClick={abort}><Icon name="close" /></button>}
    {(editing || caption) && <input className="review-caption" dir="auto" placeholder="Add a caption…" maxLength={30000} disabled={busy}
      value={caption} onChange={e => write(e.target.value)} />}
    {busy && <progress max={1} value={progress} />}
    {unavailable && <small role="status">Playback unavailable. You can still send the recording.</small>}
    {error && <p role="alert">{error}</p>}
  </section>;
}
