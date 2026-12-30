// Adapted from Ajaxy/telegram-tt@205684bc643666f9b8897a705d88a4b00aa69532, GPL-3.0-or-later.
import { memo, useLayoutEffect, useRef, useState } from 'react';
import type { CurveChannel, CurveLevels, CurvesState } from '../../../../types/mediaEditor';
import { DEFAULT_CURVE_LEVELS, getCurveValue } from '../render/adjustments/curves';
type Size = { width: number; height: number };
const clamp = (n: number, min: number, max: number) => Math.min(max, Math.max(min, n));

type OwnProps = {
  curves?: CurvesState;
  channel: CurveChannel;
  onPreview: (curves: CurvesState) => void;
  onCommit: (curves: CurvesState) => void;
};

const CHANNEL_COLORS: Record<Exclude<CurveChannel, 'all'>, string> = {
  red: '#ED3D4C',
  green: '#10EE9D',
  blue: '#3377FB',
};
const CURVE_SAMPLES = 100;
const LINE_WIDTH = 2;
const GUIDE_ALPHA = 0.2;
const IDENTITY_ALPHA = 0.5;
const IDENTITY_DASH = [5, 4];

function CurvesEditor({
  curves,
  channel,
  onPreview,
  onCommit,
}: OwnProps) {

  const canvasRef = useRef<HTMLCanvasElement>(null);
  const removeListenersRef = useRef<(() => void) | undefined>(undefined);
  const [size, setSize] = useState<Size>();
  const [textColor, setTextColor] = useState<string>();
  const levels = curves?.[channel] ?? DEFAULT_CURVE_LEVELS;

  useLayoutEffect(() => {
    const observer = new ResizeObserver(([{contentRect, target}]) => {
      setSize({width:contentRect.width, height:contentRect.height});
      setTextColor(getComputedStyle(target).color);
    });
    observer.observe(canvasRef.current!);
    return () => { observer.disconnect(); removeListenersRef.current?.(); };
  }, []);

  useLayoutEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas || !size || !textColor) return;

    const { width, height } = size;
    const dpr = window.devicePixelRatio;
    canvas.width = Math.round(width * dpr);
    canvas.height = Math.round(height * dpr);

    const ctx = canvas.getContext('2d')!;
    ctx.scale(dpr, dpr);
    const color = channel === 'all' ? textColor : CHANNEL_COLORS[channel];
    ctx.strokeStyle = color;
    ctx.lineWidth = 1;

    ctx.globalAlpha = GUIDE_ALPHA;
    for (let i = 1; i < DEFAULT_CURVE_LEVELS.length; i++) {
      const x = (width / DEFAULT_CURVE_LEVELS.length) * i;
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x, height);
      ctx.stroke();
    }

    ctx.globalAlpha = IDENTITY_ALPHA;
    ctx.strokeStyle = textColor;
    ctx.setLineDash(IDENTITY_DASH);
    ctx.beginPath();
    ctx.moveTo(0, height);
    ctx.lineTo(width, 0);
    ctx.stroke();
    ctx.setLineDash([]);

    ctx.globalAlpha = 1;
    ctx.strokeStyle = color;
    ctx.lineWidth = LINE_WIDTH;
    ctx.beginPath();
    for (let i = 0; i <= CURVE_SAMPLES; i++) {
      const x = i / CURVE_SAMPLES;
      const y = getCurveValue(levels, x);
      ctx.lineTo(x * width, (1 - y) * height);
    }
    ctx.stroke();
  }, [size, textColor, levels, channel]);

  const updateChannel = (newLevels?: CurveLevels): CurvesState => ({ ...curves, [channel]: newLevels });

  const handlePointerDown = (e: React.PointerEvent) => {
    if (!e.isPrimary || canvasRef.current?.closest('fieldset:disabled')) return;
    removeListenersRef.current?.();

    const canvas = canvasRef.current!;
    const targetDocument = canvas.ownerDocument;
    const rect = canvas.getBoundingClientRect();
    const start = {x:e.clientX,y:e.clientY};
    const zone = clamp(Math.floor(((start.x - rect.left) / rect.width) * levels.length), 0, levels.length - 1);
    const startLevel = levels[zone];
    let lastCurves: CurvesState | undefined;

    const handleMove = (event: PointerEvent) => {
      if (event.pointerId !== e.pointerId) return;
      const y = event.clientY;
      const newLevels: CurveLevels = [...levels];
      newLevels[zone] = Math.round(clamp(startLevel - ((y - start.y) / rect.height) * 100, 0, 100));
      lastCurves = updateChannel(newLevels);
      onPreview(lastCurves);
    };

    const removeListeners = () => {
      targetDocument.removeEventListener('pointermove', handleMove);
      targetDocument.removeEventListener('pointerup', handleUp);

      targetDocument.removeEventListener('pointercancel', handleUp);
      removeListenersRef.current = undefined;
    };

    function handleUp(event: PointerEvent) {
      if (event.pointerId !== e.pointerId) return;
      removeListeners();
      if (lastCurves) onCommit(lastCurves);
    }

    targetDocument.addEventListener('pointermove', handleMove);
    targetDocument.addEventListener('pointerup', handleUp);

    targetDocument.addEventListener('pointercancel', handleUp);
    removeListenersRef.current = removeListeners;
  };

  const handleDoubleClick = () => {
    if (!canvasRef.current?.closest('fieldset:disabled')) onCommit(updateChannel(undefined));
  };

  return (
    <div className="curvesEditor">
      <canvas
        ref={canvasRef}
        className="curvesCanvas"
        onPointerDown={handlePointerDown}
        onDoubleClick={handleDoubleClick}
      />
      <div className="curvesLabels">
        {levels.map((level, i) => (
          <span key={i} className="curvesLabel">{(level / 100).toFixed(2)}</span>
        ))}
      </div>
    </div>
  );
}

export default memo(CurvesEditor);

