import { useEffect, useRef, useState } from 'react';
import TrimTimeline, { createTimelineView, type FrameSet, type MediaTrim } from '../../../web-a/components/ui/mediaEditor/video/TrimTimeline';
import loopVideoInTrim from '../../../web-a/components/ui/mediaEditor/video/loopVideoInTrim';
import { isVideoNote, recording } from '../../lib/loom/media';

export function VideoTrim({ player, duration, trim, change }: {
  player: HTMLVideoElement; duration: number; trim?: MediaTrim; change: (range?: MediaTrim) => void;
}) {
  const [view, setView] = useState(() => createTimelineView());
  const [frames, setFrames] = useState<FrameSet[]>([]);
  const [position, setPosition] = useState(player.currentTime);
  const resume = useRef(false);
  useEffect(() => {
    const update = () => setPosition(player.currentTime);
    player.addEventListener('timeupdate', update);
    return () => player.removeEventListener('timeupdate', update);
  }, [player]);
  useEffect(() => {
    if (trim) return loopVideoInTrim(player, trim.start, trim.end);
  }, [player, trim]);
  useEffect(() => {
    const source = document.createElement('video');
    const images: ImageBitmap[] = [];
    let closed = false;
    source.muted = true;
    source.playsInline = true;
    const count = 12;
    const seek = () => { source.currentTime = (images.length + .5) * duration / count; };
    source.onloadedmetadata = seek;
    source.onseeked = async () => {
      if (closed) return;
      try {
        const side = Math.min(source.videoWidth, source.videoHeight);
        const bitmap = await createImageBitmap(source, (source.videoWidth-side)/2, (source.videoHeight-side)/2, side, side,
          { resizeWidth: 96, resizeHeight: 96 });
        if (closed) { bitmap.close(); return; }
        images.push(bitmap);
        if (images.length < count) seek();
        else setFrames([{ start:0, duration, frames:images }]);
      } catch { /* Trim controls remain usable when the browser cannot extract frames. */ }
    };
    source.src = player.currentSrc || player.src;
    return () => {
      closed = true;
      source.onloadedmetadata = source.onseeked = null;
      source.removeAttribute('src');
      source.load();
      images.forEach(frame => frame.close());
    };
  }, [player,duration]);
  const seek = (t: number) => { player.currentTime = t; setPosition(t); };
  return <div className="video-trim">
    <TrimTimeline duration={duration} trim={trim} view={view} frameSets={frames}
      getCurrentTime={() => position} canTrim frameDuration={1/30}
      onSeek={seek} onViewChange={setView} onTrimPreview={change} onTrimCommit={change}
      onScrubStart={() => { resume.current = !player.paused; player.pause(); }}
      onScrubEnd={() => { if (resume.current) void player.play().catch(() => {}); }}
      onCoverChange={() => {}} />
    {trim && <button type="button" className="btn btn-text" onClick={() => {
      change(); setView(createTimelineView()); seek(0);
    }}>Reset trim · {(trim.end - trim.start).toFixed(1)} s</button>}
  </div>;
}

export async function exportClip(file: File, range: MediaTrim, signal: AbortSignal, report: (n:number) => void) {
  const { Input, BlobSource, ALL_FORMATS, Output, WebMOutputFormat, Mp4OutputFormat, BufferTarget, Conversion } =
    await import('mediabunny');
  signal.throwIfAborted();
  const input = new Input({source:new BlobSource(file), formats:ALL_FORMATS});
  try {
    const webm = file.type.startsWith('video/webm');
    const target = new BufferTarget();
    const output = new Output({format:webm ? new WebMOutputFormat() : new Mp4OutputFormat(), target});
    const job = await Conversion.init({input, output, trim:range});
    if (!job.isValid || job.discardedTracks.length) throw Error('Cannot preserve all tracks. Reset trim to send the original.');
    signal.throwIfAborted();
    const stop = () => void job.cancel().catch(() => {});
    signal.addEventListener('abort', stop, {once:true});
    job.onProgress = (n) => report(n);
    try { await job.execute(); }
    finally { signal.removeEventListener('abort', stop); }
    signal.throwIfAborted();
    if (!target.buffer?.byteLength) throw Error('Video export failed');
    const ext = webm ? 'webm' : 'mp4';
    const result = new File([target.buffer], file.name.replace(/\.[^.]*$/, '')+'-trimmed.'+ext, {type:'video/'+ext});
    return isVideoNote(file) ? recording(result, (range.end-range.start)*1000) : result;
  } finally { input.dispose(); }
}
