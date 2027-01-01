// Adapted from Ajaxy/telegram-tt@205684b MediaViewerSlides (GPL-3.0-or-later).
// React pointer capture and a centred transform origin replace Teact signals.
import { useEffect, useRef, useState } from 'react';

const SWIPE_X_THRESHOLD = 50, SWIPE_Y_THRESHOLD = 50;
const DOUBLE_TAP_ZOOM = 3, MAX_ZOOM = 4, MIN_ZOOM = 1;
const identity = { x: 0, y: 0, scale: 1 };
type Point = { x: number; y: number };
const clamp = (x: number, bound: number) => Math.min(bound, Math.max(-bound, x));

export function MediaViewerSlides({src, name, move, close, video = false, onError}: {
  src: string; name: string; video?: boolean; onError?(): void; move(step: number): void; close(): void;
}) {
  const image = useRef<HTMLImageElement>(null);
  const player = useRef<HTMLVideoElement>(null);
  useEffect(() => {
    const el = player.current;
    return () => el?.pause();
  }, []);
  const pointers = useRef(new Map<number, Point>()).current;
  const start = useRef<Point | null>(null);
  const lastTap = useRef({x:0,y:0,time:0});
  const zoomTap = useRef<Point | null>(null);
  const current = useRef(identity);
  const toggleZoom = () => zoom(current.current.scale === 1 ? DOUBLE_TAP_ZOOM : 1);
  const [transform, render] = useState(identity);
  function update(scale: number, x: number, y: number) {
    const img = image.current;
    if (!img) return;
    const stage = img.parentElement!;
    current.current = {
      x: clamp(x, Math.max(0, (img.clientWidth * scale - stage.clientWidth) / 2)),
      y: clamp(y, Math.max(0, (img.clientHeight * scale - stage.clientHeight) / 2)), scale,
    };
    render(current.current);
  }
  function zoom(target: number, center?: Point, dragX = 0, dragY = 0) {
    if (!image.current) return;
    const last = current.current;
    const rect = image.current!.parentElement!.getBoundingClientRect();
    const cx = center ? center.x - rect.left - rect.width / 2 : 0;
    const cy = center ? center.y - rect.top - rect.height / 2 : 0;
    const scale = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, target));
    const scaleFactor = scale / last.scale;
    update(scale, last.x + (cx - last.x) * (1 - scaleFactor) + dragX,
      last.y + (cy - last.y) * (1 - scaleFactor) + dragY);
  }
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      if (e.defaultPrevented || e.ctrlKey || e.metaKey || e.altKey || e.target instanceof HTMLVideoElement) return;
      if (e.key === 'ArrowLeft') move(-1);
      if (e.key === 'ArrowRight') move(1);
      if (e.key === '+' || e.key === '=') zoom(current.current.scale + .5);
      if (e.key === '-') zoom(current.current.scale - .5);
    };
    const reset = () => update(1,0,0);
    window.addEventListener('keydown', key);
    window.addEventListener('resize', reset);
    return () => { window.removeEventListener('keydown', key); window.removeEventListener('resize', reset); };
  }, [move]);
  return <div className="viewer-slide"
    onWheel={e => zoom(current.current.scale * Math.exp(-e.deltaY * .002), {x:e.clientX,y:e.clientY})}
    onPointerDown={e => {
      if (e.button || pointers.size >= 2) return;
      // Keep native playback and seek controls outside slide gestures.
      if (video && player.current && e.clientY >= player.current.getBoundingClientRect().bottom - 64) return;
      if (!video) e.currentTarget.setPointerCapture(e.pointerId);
      const point = {x:e.clientX,y:e.clientY};
      start.current = pointers.size === 0 ? point : null;
      pointers.set(e.pointerId, point);
    }}
    onPointerMove={e => {
      const prev = pointers.get(e.pointerId);
      if (!prev) return;
      const next = {x:e.clientX,y:e.clientY};
      pointers.set(e.pointerId,next);
      const other = [...pointers.values()].find(p => p !== next);
      const dx = next.x-prev.x, dy = next.y-prev.y;
      const last = current.current;
      if (!other) return update(last.scale,last.x+dx,last.y+dy);
      const before = Math.hypot(prev.x-other.x,prev.y-other.y);
      if (before > 0) zoom(last.scale * Math.hypot(next.x-other.x,next.y-other.y) / before,
        {x:(prev.x+other.x)/2,y:(prev.y+other.y)/2},dx/2,dy/2);
    }}
    onPointerCancel={e => { if (pointers.delete(e.pointerId)) start.current = null; }}
    onPointerLeave={e => { if (video && pointers.delete(e.pointerId)) start.current = null; }}
    onLostPointerCapture={e => { if (pointers.delete(e.pointerId)) start.current = null; }}
    onPointerUp={e => {
      const origin = start.current;
      if (!pointers.delete(e.pointerId) || !origin) return;
      start.current = null;
      const x = e.clientX-origin.x, y = e.clientY-origin.y;
      if (Math.hypot(x,y) < 8) {
        const tap = lastTap.current;
        if (e.timeStamp-tap.time < 320 && Math.hypot(tap.x-origin.x,tap.y-origin.y) < 26 && tap.time) {
          zoom(current.current.scale === 1 ? DOUBLE_TAP_ZOOM : 1,origin);
          lastTap.current.time = 0;
        } else lastTap.current = {...origin,time:e.timeStamp};
      } else if (current.current.scale === 1) {
        if (Math.abs(y) >= SWIPE_Y_THRESHOLD && Math.abs(y)>Math.abs(x)) close();
        else if (Math.abs(x) >= SWIPE_X_THRESHOLD) move(x < 0 ? 1 : -1);
      }
    }}>
    {video ? <video key={src} ref={player} src={src} controls playsInline autoPlay aria-label="Gallery video"
      onError={onError} /> : <>
    <img onError={onError} ref={image} alt={name} draggable={false} src={src}
      style={{transform:'translate3d('+transform.x+'px,'+transform.y+'px,0) scale('+transform.scale+')'}} />
    <button type="button" className="viewer-zoom" aria-label="Toggle photo zoom"
      onPointerDown={e => {
        e.stopPropagation();
        zoomTap.current = e.isPrimary && e.pointerType === 'touch' ? {x:e.clientX,y:e.clientY} : null;
      }}
      onPointerCancel={() => { zoomTap.current = null; }}
      onPointerUp={e => {
        // Chromium can suppress the click immediately following a slide swipe.
        const origin = zoomTap.current;
        if (origin && e.isPrimary && Math.hypot(e.clientX-origin.x,e.clientY-origin.y) < 8) toggleZoom();
      }}
      onClick={e => { if (!zoomTap.current || !e.detail) toggleZoom(); }}>
      {transform.scale.toFixed(1)}×
    </button>
    </>}
  </div>;
}
