// Adapted from Ajaxy/telegram-tt@205684b, GPL-3.0-or-later. See UPSTREAM-NOTICE.md.
import { useCallback, useEffect, useLayoutEffect, useRef, type RefObject } from 'react';

// The upstream hook relies on Teact's active component. Keep native event
// listeners stable across React renders while reading the last committed props.
function useLastCallback<A extends unknown[], R>(callback: (...args: A) => R) {
  const latest = useRef(callback);
  useLayoutEffect(() => { latest.current = callback; });
  return useCallback((...args: A) => latest.current(...args), []);
}

const clamp = (x: number, min: number, max: number) => Math.max(min, Math.min(max, x));
function stopEvent(e: Event | React.SyntheticEvent) { e.preventDefault(); e.stopPropagation(); }
const requestMutation = requestAnimationFrame;

const FULL_TURN = Math.PI * 2;
const QUARTER_TURN = Math.PI / 2;
const PROGRESS_MIDPOINT = 0.5;
const SEEK_STEP = 5;
const SEEK_END_OFFSET = 0.01;
const SEEK_WRAP_THRESHOLD = 0.9;

type SeekPoint = {
  x: number;
  y: number;
};

type SeekState = {
  pointerId: number;
  point: SeekPoint;
  turns: number;
  progress: number;
  frameTime?: number;
};

export default function useRoundVideoSeek({
  ref, player, duration, canSeek, getProgress, previewProgress,
}: {
  ref: RefObject<HTMLDivElement | null>;
  player: RefObject<HTMLVideoElement | null>;
  duration: number;
  canSeek: boolean;
  getProgress: () => number;
  previewProgress: (progress: number) => void;
}) {
  const seekStateRef = useRef<SeekState | undefined>(undefined);

  const getPlayer = useLastCallback(() => player.current ?? undefined);

  // Seeking only after the previous frame is shown keeps frames updating while the pointer moves
  const seekFrame = useLastCallback(() => {
    requestMutation(() => {
      const seekState = seekStateRef.current;
      const playerEl = getPlayer();
      if (!seekState || !playerEl || playerEl.seeking) return;

      const time = getSeekTime(duration, seekState.progress);
      if (time === seekState.frameTime) return;

      seekState.frameTime = time;
      playerEl.currentTime = time;
    });
  });

  const handleSeekFrame = useLastCallback(() => {
    const seekState = seekStateRef.current;
    if (!seekState) return;

    // Seek events report the shown frame, which lags behind the pointer
    previewProgress(seekState.progress);
    seekFrame();
  });

  useEffect(() => {
    if (!canSeek) return undefined;

    const element = ref.current!;
    const playerEl = getPlayer();
    // Native listeners keep seeking away from message selection, swipe-to-reply and long press
    element.addEventListener('touchstart', stopEvent, { passive: false });
    element.addEventListener('mousedown', stopEvent);
    element.addEventListener('dblclick', stopEvent);
    playerEl?.addEventListener('seeking', handleSeekFrame);
    playerEl?.addEventListener('seeked', handleSeekFrame);

    return () => {
      seekStateRef.current = undefined;
      element.removeEventListener('touchstart', stopEvent);
      element.removeEventListener('mousedown', stopEvent);
      element.removeEventListener('dblclick', stopEvent);
      playerEl?.removeEventListener('seeking', handleSeekFrame);
      playerEl?.removeEventListener('seeked', handleSeekFrame);
    };
  }, [canSeek, ref, player, getPlayer, handleSeekFrame]);

  const handleSeekStart = useLastCallback((e: React.PointerEvent<HTMLDivElement>) => {
    const playerEl = getPlayer();
    if (!canSeek || e.button !== 0 || !e.isPrimary || seekStateRef.current || !playerEl) return;

    stopEvent(e);
    e.currentTarget.setPointerCapture(e.pointerId);
    const point = getSeekPoint(e);
    const angle = getSeekAngle(point);
    const currentProgress = getProgress();
    // The top of the ring represents both ends; grab the one nearest the current position
    const turns = Math.abs(angle - currentProgress) > SEEK_WRAP_THRESHOLD ? Math.sign(currentProgress - angle) : 0;
    const progress = clamp(angle + turns, 0, 1);
    seekStateRef.current = {
      pointerId: e.pointerId, point, turns, progress,
    };
    previewProgress(progress);
    seekFrame();
  });

  const handleSeekMove = useLastCallback((e: React.PointerEvent<HTMLDivElement>) => {
    const seekState = seekStateRef.current;
    if (!seekState || seekState.pointerId !== e.pointerId) return;

    stopEvent(e);
    const point = getSeekPoint(e);
    // Crossing the top past an end pins the progress there until the pointer crosses back
    if (isCrossingTop(seekState.point, point)) {
      seekState.turns = clamp(seekState.turns + (point.x < 0 ? -1 : 1), -1, 1);
    }
    seekState.point = point;
    seekState.progress = clamp(getSeekAngle(point) + seekState.turns, 0, 1);
    previewProgress(seekState.progress);
    seekFrame();
  });

  const handleSeekEnd = useLastCallback((e: React.PointerEvent<HTMLDivElement>) => {
    const seekState = seekStateRef.current;
    if (!seekState || seekState.pointerId !== e.pointerId) return;

    handleSeekMove(e);
    seekStateRef.current = undefined;
    const playerEl = getPlayer();
    if (!playerEl) return;

    const time = getSeekTime(duration, seekState.progress);
    requestMutation(() => {
      if (getPlayer() !== playerEl) return;

      playerEl.currentTime = time;
    });
  });

  const handleSeekCancel = useLastCallback((e: React.PointerEvent<HTMLDivElement>) => {
    if (seekStateRef.current?.pointerId !== e.pointerId) return;

    seekStateRef.current = undefined;
    const playerEl = getPlayer();
    if (playerEl && duration) previewProgress(playerEl.currentTime / duration);
  });

  const handleSeekKeyDown = useLastCallback((e: React.KeyboardEvent<HTMLDivElement>) => {
    const playerEl = getPlayer();
    if (!canSeek || seekStateRef.current || !playerEl) return;

    let time: number;
    switch (e.key) {
      case 'ArrowLeft':
      case 'ArrowDown':
        time = playerEl.currentTime - SEEK_STEP;
        break;
      case 'ArrowRight':
      case 'ArrowUp':
        time = playerEl.currentTime + SEEK_STEP;
        break;
      case 'Home':
        time = 0;
        break;
      case 'End':
        time = duration;
        break;
      default:
        return;
    }
    stopEvent(e);
    time = clamp(time, 0, Math.max(0, duration - SEEK_END_OFFSET));
    previewProgress(time / duration);
    requestMutation(() => {
      if (getPlayer() !== playerEl) return;

      playerEl.currentTime = time;
    });
  });

  return {
    isSeeking: () => !!seekStateRef.current,
    handleSeekStart, handleSeekMove, handleSeekEnd, handleSeekCancel, handleSeekKeyDown,
  };
}

export function getRingPoint(progress: number, center: number, radius: number) {
  const angle = progress * FULL_TURN - QUARTER_TURN;
  return { x: center + Math.cos(angle) * radius, y: center + Math.sin(angle) * radius };
}


function getSeekPoint(e: React.PointerEvent<HTMLDivElement>): SeekPoint {
  const { left, top, width, height } = e.currentTarget.getBoundingClientRect();
  return {
    x: (e.clientX - left) / width - PROGRESS_MIDPOINT,
    y: (e.clientY - top) / height - PROGRESS_MIDPOINT,
  };
}

function getSeekAngle({ x, y }: SeekPoint) {
  const angle = Math.atan2(x, -y) / FULL_TURN;
  return angle < 0 ? angle + 1 : angle;
}

function getSeekTime(duration: number, progress: number) {
  return Math.min(progress * duration, Math.max(0, duration - SEEK_END_OFFSET));
}

function isCrossingTop(from: SeekPoint, to: SeekPoint) {
  if ((from.x < 0) === (to.x < 0)) return false;

  // The segment between pointer events meets the vertical axis above the center
  return from.y - (from.x * (to.y - from.y)) / (to.x - from.x) < 0;
}
