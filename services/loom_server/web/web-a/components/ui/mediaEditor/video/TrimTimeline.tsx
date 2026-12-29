// Telegram Web A 205684b, adapted to React and Loom's local file timeline.
import { memo, useLayoutEffect, useRef, useState } from 'react';
import { requestMutation } from '../../../../lib/fasterdom/fasterdom';
import { animate, timingFunctions } from '../../../../util/animation';
import buildClassName from '../../../../util/buildClassName';
import styles from './TrimTimeline.module.scss';

export type MediaTrim = { start:number; end:number };
export type FrameSet = { start:number; duration:number; frames:ImageBitmap[] };
type Size = {width:number; height:number};
const MIN_VIDEO_TRIM_DURATION = 1;
const VIDEO_TIME_PRECISION = 0.001;
const clamp = (x:number, min:number, max:number) => Math.min(max, Math.max(min,x));
const clampCoverTime = (t:number, start:number, end:number, frame:number) => clamp(t,start,end-frame);
function getPointerPosition(event: React.MouseEvent | React.TouchEvent | MouseEvent | TouchEvent) {
  const pos = 'touches' in event ? event.touches[0] : event;
  return {x:pos.clientX, y:pos.clientY};
}
function formatMediaDuration(t:number) {
  return Math.floor(t/60)+':'+String(Math.floor(t%60)).padStart(2,'0');
}
function useLastCallback<T extends (...args:any[])=>any>(fn:T):T {
  const ref = useRef(fn);
  ref.current = fn;
  return useRef(((...args:Parameters<T>)=>ref.current(...args)) as T).current;
}

type TimelineView = {
  start: number;
  duration: number;
};

type OwnProps = {
  duration: number;
  trim?: MediaTrim;
  view: TimelineView;
  frameSets?: FrameSet[];
  waveform?: Float32Array;
  getCurrentTime: () => number;
  canTrim: boolean;
  maxTrimDuration?: number;
  coverTime?: number;
  coverThumbUrl?: string;
  frameDuration: number;
  onSeek: (time: number) => void;
  onScrubStart: VoidFunction;
  onScrubEnd: VoidFunction;
  onTrimPreview: (trim: MediaTrim) => void;
  onTrimCommit: (trim: MediaTrim) => void;
  onCoverChange: (time: number) => void;
  onViewChange: (view: TimelineView) => void;
};

type DragTarget = 'start' | 'end' | 'segment' | 'scrub' | 'cover' | 'pan';

const MOVE_THRESHOLD = 2; // px
const DIRECTION_THRESHOLD = 6; // px
const ZOOM_DOUBLING_DISTANCE = 60; // px
const MIN_VIEW_DURATION = 10; // s
const INITIAL_VIEW_TRIM_RATIO = 2;
const MIN_VIEW_TRIM_RATIO = 1.5;
const SEEK_STEP = 1; // s
const PRECISE_LENGTH_THRESHOLD = 10; // s
const LENGTH_STEP = 0.25; // s
const WAVEFORM_BARS_COUNT = 160;
const WAVEFORM_HEIGHT = 48; // px
const WAVEFORM_BAR_WIDTH = 2; // px
const WAVEFORM_BAR_GAP = 1; // px
const WAVEFORM_MIN_BAR_HEIGHT = 2; // px
const WAVEFORM_COLOR = 'rgba(255, 255, 255, 0.5)';
const FRAME_FADE_DURATION = 350; // ms

function TrimTimeline({
  duration,
  trim,
  view,
  frameSets,
  waveform,
  getCurrentTime,
  canTrim,
  maxTrimDuration,
  coverTime,
  coverThumbUrl,
  frameDuration,
  onSeek,
  onScrubStart,
  onScrubEnd,
  onTrimPreview,
  onTrimCommit,
  onCoverChange,
  onViewChange,
}: OwnProps) {

  const renderingWindow = window;
  const drag = useRef<AbortController | null>(null);
  useLayoutEffect(() => () => {
    drag.current?.abort();
    document.body.classList.remove('cursor-grabbing');
  }, []);
  const rootRef = useRef<HTMLDivElement>(null);
  const playheadRef = useRef<HTMLDivElement>(null);
  const [draggedTrim, setDraggedTrim] = useState<MediaTrim | undefined>();
  const [draggedCoverTime, setDraggedCoverTime] = useState<number | undefined>();
  const [shownCoverThumbUrl, setShownCoverThumbUrl] = useState<string | undefined>();
  const isCoverMode = coverTime !== undefined;

  const start = trim?.start ?? 0;
  const end = trim?.end ?? duration;
  const { start: viewStart, duration: viewDuration } = fitTimelineView(view, trim, duration);
  const minViewDuration = Math.min(viewDuration, Math.max(MIN_VIEW_DURATION, (end - start) * MIN_VIEW_TRIM_RATIO));
  const isViewMovable = viewDuration < duration || minViewDuration < viewDuration;

  useLayoutEffect(() => {
    setShownCoverThumbUrl(undefined);
  }, [coverTime]);

  useLayoutEffect(() => {
    setShownCoverThumbUrl(coverThumbUrl);
  }, [coverThumbUrl]);

  function getMinTrimStart(trimEnd: number) {
    return maxTrimDuration ? Math.max(0, trimEnd - maxTrimDuration) : 0;
  }

  function getMaxTrimEnd(trimStart: number) {
    return maxTrimDuration ? Math.min(duration, trimStart + maxTrimDuration) : duration;
  }

  function getPercent(time: number) {
    return ((time - viewStart) / viewDuration) * 100;
  }

  useLayoutEffect(() => {
    if (!playheadRef.current) return;
    playheadRef.current.style.left = `${((getCurrentTime() - viewStart) / viewDuration) * 100}%`;
  }, [getCurrentTime, viewStart, viewDuration]);

  const handlePointerDown = useLastCallback((e: React.MouseEvent | React.TouchEvent, target: DragTarget) => {
    const root = rootRef.current;
    if (!root || ('button' in e && e.button !== 0)) return;

    e.preventDefault();
    e.stopPropagation();

    const rect = root.getBoundingClientRect();
    const startPosition = getPointerPosition(e);
    const getTimeAt = (x: number) => viewStart + clamp((x - rect.left) / rect.width, 0, 1) * viewDuration;
    const initialTrim = { start, end };
    const length = end - start;
    const isGrab = target === 'segment' || target === 'pan';
    const canZoom = isViewMovable && isGrab;
    let origin = startPosition;
    let lastTrim = initialTrim;
    let lastCoverTime = coverTime;
    let hasMoved = false;
    let isZooming = false;

    onScrubStart();
    // The view can lag behind a trim changed from outside, and from here on it is the one on the screen
    if (view.start !== viewStart || view.duration !== viewDuration) {
      onViewChange({ start: viewStart, duration: viewDuration });
    }
    drag.current?.abort();
    const {signal} = drag.current = new AbortController();
    const targetDocument = renderingWindow.document;
    if (isGrab) {
      requestMutation(() => {
        targetDocument.body.classList.add('cursor-grabbing');
      });
    }

    const handleMove = (ev: MouseEvent | TouchEvent) => {
      const position = getPointerPosition(ev);
      if (!hasMoved) {
        const distanceX = Math.abs(position.x - startPosition.x);
        const distanceY = canZoom ? Math.abs(position.y - startPosition.y) : 0;
        if (Math.max(distanceX, distanceY) < (canZoom ? DIRECTION_THRESHOLD : MOVE_THRESHOLD)) return;

        hasMoved = true;
        isZooming = distanceY > distanceX;
        origin = position;
      }

      if (isZooming) {
        const zoom = 2 ** ((origin.y - position.y) / ZOOM_DOUBLING_DISTANCE);
        const newDuration = clamp(viewDuration * zoom, minViewDuration, duration);
        const trimCenter = (start + end) / 2;
        onViewChange({
          start: trimCenter - ((trimCenter - viewStart) / viewDuration) * newDuration,
          duration: newDuration,
        });
        return;
      }

      const time = getTimeAt(position.x);
      const shift = ((position.x - origin.x) / rect.width) * viewDuration;
      if (target === 'start') {
        lastTrim = {
          start: clamp(time, getMinTrimStart(initialTrim.end), initialTrim.end - MIN_VIDEO_TRIM_DURATION),
          end: initialTrim.end,
        };
      } else if (target === 'end') {
        lastTrim = {
          start: initialTrim.start,
          end: clamp(time, initialTrim.start + MIN_VIDEO_TRIM_DURATION, getMaxTrimEnd(initialTrim.start)),
        };
      } else if (target === 'segment') {
        const newStart = clamp(initialTrim.start + shift, viewStart, viewStart + viewDuration - length);
        lastTrim = { start: newStart, end: newStart + length };
      } else if (target === 'pan') {
        // The trim frame stays in place, so it takes another part of the media that moves under it
        const newViewStart = clamp(viewStart - shift, 0, duration - viewDuration);
        if (newViewStart === viewStart && lastTrim === initialTrim) return;

        const viewShift = newViewStart - viewStart;
        lastTrim = { start: initialTrim.start + viewShift, end: initialTrim.end + viewShift };
        onViewChange({ start: newViewStart, duration: viewDuration });
      } else if (target === 'cover') {
        lastCoverTime = clampCoverTime(time, start, end, frameDuration);
        onSeek(lastCoverTime);
        setDraggedCoverTime(lastCoverTime);
        return;
      } else {
        onSeek(clamp(time, start, end));
        return;
      }

      onSeek(target === 'end' ? lastTrim.end : lastTrim.start);
      onTrimPreview(lastTrim);
      setDraggedTrim(lastTrim);
    };

    const handleUp = () => {
      targetDocument.removeEventListener('mousemove', handleMove);
      targetDocument.removeEventListener('touchmove', handleMove);
      targetDocument.removeEventListener('mouseup', handleUp);
      targetDocument.removeEventListener('touchend', handleUp);
      targetDocument.removeEventListener('touchcancel', handleUp);
      if (isGrab) {
        requestMutation(() => {
          targetDocument.body.classList.remove('cursor-grabbing');
        });
      }
      setDraggedTrim(undefined);
      setDraggedCoverTime(undefined);

      if (!hasMoved) {
        if (target !== 'start' && target !== 'end') {
          const time = clamp(getTimeAt(startPosition.x), start, end);
          if (isCoverMode) {
            const coverTimeAt = clampCoverTime(time, start, end, frameDuration);
            onSeek(coverTimeAt);
            onCoverChange(coverTimeAt);
          } else {
            onSeek(time);
          }
        }
      } else if (target === 'cover') {
        onCoverChange(lastCoverTime!);
      } else if (lastTrim !== initialTrim) {
        onTrimCommit(lastTrim);
        onSeek(lastTrim.start);
      }

      onScrubEnd();
    };

    targetDocument.addEventListener('mousemove', handleMove, {signal});
    targetDocument.addEventListener('touchmove', handleMove, {signal});
    targetDocument.addEventListener('mouseup', handleUp, {signal});
    targetDocument.addEventListener('touchend', handleUp, {signal});
    targetDocument.addEventListener('touchcancel', handleUp, {signal});
  });

  const handleStripPointerDown = useLastCallback((e: React.MouseEvent | React.TouchEvent) => {
    const root = rootRef.current;
    if (!root) return;

    const rect = root.getBoundingClientRect();
    const time = viewStart + clamp((getPointerPosition(e).x - rect.left) / rect.width, 0, 1) * viewDuration;
    const isInTrim = trim && time >= start && time <= end;
    handlePointerDown(e, isInTrim ? 'segment' : isViewMovable ? 'pan' : isCoverMode ? 'cover' : 'scrub');
  });

  const handleHandleKeyDown = useLastCallback((e: React.KeyboardEvent, target: 'start' | 'end') => {
    if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;

    e.preventDefault();
    e.stopPropagation();

    const delta = (e.shiftKey ? frameDuration : SEEK_STEP) * (e.key === 'ArrowLeft' ? -1 : 1);
    const newTrim = target === 'start'
      ? { start: clamp(start + delta, getMinTrimStart(end), end - MIN_VIDEO_TRIM_DURATION), end }
      : { start, end: clamp(end + delta, start + MIN_VIDEO_TRIM_DURATION, getMaxTrimEnd(start)) };

    onTrimCommit(newTrim);
    onSeek(target === 'start' ? newTrim.start : newTrim.end);
  });

  const renderHandle = (target: 'start' | 'end') => {
    const value = target === 'start' ? start : end;

    return (
      <div
        className={buildClassName(
          styles.trimHandle,
          target === 'start' ? styles.trimHandleStart : styles.trimHandleEnd,
        )}
        role="slider"
        tabIndex={0}
        aria-label={target === 'start' ? 'Trim start' : 'Trim end'}
        aria-valuemin={0}
        aria-valuemax={duration}
        aria-valuenow={value}
        aria-valuetext={formatMediaDuration(value)}
        onMouseDown={(e) => handlePointerDown(e, target)}
        onTouchStart={(e) => handlePointerDown(e, target)}
        onKeyDown={(e) => handleHandleKeyDown(e, target)}
      />
    );
  };

  const startPercent = getPercent(start);
  const endPercent = getPercent(end);

  return (
    <div
      ref={rootRef}
      className={buildClassName(styles.trimTimeline, isViewMovable && styles.movable)}
      dir="ltr"
      onMouseDown={handleStripPointerDown}
      onTouchStart={handleStripPointerDown}
    >
      <div className={styles.timelineFrames}>
        {waveform ? (
          <TimelineWaveform peaks={waveform} duration={duration} viewStart={viewStart} viewDuration={viewDuration} />
        ) : frameSets && (
          <TimelineFrames frameSets={frameSets} viewStart={viewStart} viewDuration={viewDuration} />
        )}
      </div>
      <div className={styles.trimShade} style={{left:0, width:startPercent+"%"}} />
      <div className={styles.trimShade} style={{left:endPercent+"%", right:0}} />
      <div
        className={buildClassName(styles.trimFrame, trim && styles.trimmed)}
        style={{left:startPercent+"%", width:(endPercent-startPercent)+"%"}}
      >
        {canTrim && renderHandle('start')}
        {canTrim && renderHandle('end')}
      </div>
      <div ref={playheadRef} className={styles.playhead} />
      {draggedTrim && (
        <div className={styles.trimLength}>{formatTrimLength(draggedTrim.end - draggedTrim.start)}</div>
      )}
    </div>
  );
}

type FramesProps = {
  frameSets: FrameSet[];
  viewStart: number;
  viewDuration: number;
};

const TimelineFrames = memo(({ frameSets, viewStart, viewDuration }: FramesProps) => {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const appearanceTimesRef = useRef(new WeakMap<ImageBitmap, number>());
  const isFadingRef = useRef(false);
  const [size, setSize] = useState<Size>();
  const dpr = window.devicePixelRatio || 1;
  const canFade = !matchMedia('(prefers-reduced-motion: reduce)').matches;

  useLayoutEffect(() => {
    const observer = new ResizeObserver(([{contentRect}]) => setSize({width:contentRect.width,height:contentRect.height}));
    observer.observe(canvasRef.current!);
    return () => observer.disconnect();
  }, []);

  const draw = useLastCallback(() => {
    const ctx = canvasRef.current?.getContext('2d');
    if (!ctx) return false;

    const now = performance.now();
    return drawFrameSets(ctx, frameSets, viewStart, viewDuration, (frame) => {
      if (!canFade) return 1;

      let appearanceTime = appearanceTimesRef.current.get(frame);
      if (appearanceTime === undefined) {
        appearanceTime = now;
        appearanceTimesRef.current.set(frame, now);
      }

      return timingFunctions.easeOutQuad(Math.min((now - appearanceTime) / FRAME_FADE_DURATION, 1));
    });
  });

  useLayoutEffect(() => {
    if (!draw() || isFadingRef.current) return;

    isFadingRef.current = true;
    animate(() => {
      isFadingRef.current = draw();
      return isFadingRef.current;
    }, requestMutation);
  }, [draw, frameSets, viewStart, viewDuration, size, dpr]);

  return (
    <canvas
      ref={canvasRef}
      className={styles.timelineCanvas}
      width={size ? Math.round(size.width * dpr) : 0}
      height={size ? Math.round(size.height * dpr) : 0}
    />
  );
});



function drawFrameSets(
  ctx: CanvasRenderingContext2D,
  frameSets: FrameSet[],
  viewStart: number,
  viewDuration: number,
  getAlpha: (frame: ImageBitmap) => number,
) {
  const { width } = ctx.canvas;
  const getX = (time: number) => Math.round(((time - viewStart) / viewDuration) * width);
  let isFading = false;

  ctx.clearRect(0, 0, width, ctx.canvas.height);
  frameSets.forEach(({ start, duration, frames }) => {
    const slotDuration = duration / frames.length;

    frames.forEach((frame, index) => {
      if (!frame) return;

      const alpha = getAlpha(frame);
      if (alpha < 1) isFading = true;

      const left = getX(start + index * slotDuration);
      const right = getX(start + (index + 1) * slotDuration);
      if (right <= 0 || left >= width) return;

      ctx.globalAlpha = alpha;
      drawFrame(ctx, frame, left, Math.max(right, left + 1));
    });
  });
  ctx.globalAlpha = 1;

  return isFading;
}

// A frame keeps its size: a narrower slot shows its middle part, and a wider one repeats it
function drawFrame(ctx: CanvasRenderingContext2D, frame: ImageBitmap, left: number, right: number) {
  const { width, height } = ctx.canvas;
  const slotWidth = right - left;
  if (slotWidth <= frame.width) {
    const sourceLeft = Math.round((frame.width - slotWidth) / 2);
    ctx.drawImage(frame, sourceLeft, 0, slotWidth, frame.height, left, 0, slotWidth, height);
    return;
  }

  const firstLeft = left + Math.max(0, Math.floor(-left / frame.width)) * frame.width;
  for (let x = firstLeft; x < Math.min(right, width); x += frame.width) {
    const partWidth = Math.min(frame.width, right - x);
    ctx.drawImage(frame, 0, 0, partWidth, frame.height, x, 0, partWidth, height);
  }
}

type WaveformProps = {
  peaks: Float32Array;
  duration: number;
  viewStart: number;
  viewDuration: number;
};

const TimelineWaveform = memo(({
  peaks, duration, viewStart, viewDuration,
}: WaveformProps) => {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const dpr = window.devicePixelRatio || 1;
  const step = (WAVEFORM_BAR_WIDTH + WAVEFORM_BAR_GAP) * dpr;
  const width = Math.round(WAVEFORM_BARS_COUNT * step);
  const height = Math.round(WAVEFORM_HEIGHT * dpr);

  useLayoutEffect(() => {
    const ctx = canvasRef.current!.getContext('2d')!;
    // Bars are tied to the media and not to the view, so they slide with it instead of changing shape
    const barDuration = viewDuration / WAVEFORM_BARS_COUNT;
    const peaksPerBar = (peaks.length / duration) * barDuration;
    const firstBar = Math.floor(viewStart / barDuration);
    const offset = Math.round((viewStart / barDuration - firstBar) * step);

    ctx.clearRect(0, 0, width, height);
    ctx.fillStyle = WAVEFORM_COLOR;
    for (let i = 0; i <= WAVEFORM_BARS_COUNT; i++) {
      const from = Math.floor((firstBar + i) * peaksPerBar);
      if (from >= peaks.length) break;

      const to = Math.max(from + 1, Math.floor((firstBar + i + 1) * peaksPerBar));
      let peak = 0;
      for (let j = from; j < to && j < peaks.length; j++) {
        peak = Math.max(peak, peaks[j]);
      }
      const barHeight = Math.max(WAVEFORM_MIN_BAR_HEIGHT * dpr, peak * height);
      ctx.fillRect(i * step - offset, height - barHeight, WAVEFORM_BAR_WIDTH * dpr, barHeight);
    }
  }, [peaks, duration, viewStart, viewDuration, dpr, step, width, height]);

  return <canvas ref={canvasRef} className={styles.timelineCanvas} width={width} height={height} />;
});

function formatTrimLength(length: number) {
  // A length is a difference of two times, which can fall a rounding error short of a whole second
  if (length >= PRECISE_LENGTH_THRESHOLD) return formatMediaDuration(length + VIDEO_TIME_PRECISION);

  const rounded = Math.round(length / LENGTH_STEP) * LENGTH_STEP;
  const fraction = rounded - Math.floor(rounded);
  const formatted = formatMediaDuration(Math.floor(rounded));
  return fraction ? `${formatted}${String(fraction).slice(1)}` : formatted;
}

// Media longer than its trim limit opens with the largest trim frame taking half of the timeline
export function createTimelineView(trimStart = 0, maxTrimDuration?: number): TimelineView {
  return {
    start: trimStart,
    duration: maxTrimDuration ? Math.max(MIN_VIEW_DURATION, maxTrimDuration * INITIAL_VIEW_TRIM_RATIO) : Infinity,
  };
}

// The view always holds the whole trim frame
export function fitTimelineView(view: TimelineView, trim: MediaTrim | undefined, duration: number): TimelineView {
  const trimStart = trim?.start ?? 0;
  const trimEnd = trim?.end ?? duration;
  const viewDuration = clamp(view.duration, trimEnd - trimStart, duration);

  return {
    start: clamp(view.start, Math.max(0, trimEnd - viewDuration), Math.min(trimStart, duration - viewDuration)),
    duration: viewDuration,
  };
}

export default memo(TrimTimeline);
