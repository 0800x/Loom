/** @jsxImportSource ../../../../lib/teact */
import type { DrawTool } from '../../../../types/mediaEditor';
import { ArrowSvg, BrushSvg, EraserSvg, NeonSvg, PenSvg } from '../canvas/DrawToolSvgs';
interface ToolOption {
  id: DrawTool;
  labelKey: 'Pen' | 'Arrow' | 'Brush' | 'Neon' | 'Eraser';
  Icon: typeof PenSvg;
}

const DRAW_TOOLS: ToolOption[] = [
  { id: 'pen', labelKey: 'Pen', Icon: PenSvg },
  { id: 'arrow', labelKey: 'Arrow', Icon: ArrowSvg },
  { id: 'brush', labelKey: 'Brush', Icon: BrushSvg },
  { id: 'neon', labelKey: 'Neon', Icon: NeonSvg },
  { id: 'eraser', labelKey: 'Eraser', Icon: EraserSvg },
];

export default function DrawPanel({
  tool,
  color,
  select,
}: {
  tool: DrawTool;
  color: string;
  select: (id: DrawTool) => void;
}) {
  return (
    <div className="draw-panel" style={'--ink:' + color}>
      {DRAW_TOOLS.map((option) => (
        <button
          key={option.id}
          type="button"
          aria-pressed={option.id === tool}
          onClick={() => select(option.id)}
        >
          <option.Icon />
          {option.labelKey}
        </button>
      ))}
    </div>
  );
}
