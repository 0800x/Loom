export type AdjustmentKey = 'enhance' | 'exposure' | 'contrast' | 'saturation' | 'warmth' | 'fade'
  | 'highlights' | 'shadows' | 'vignette' | 'grain' | 'sharpen';

export type Adjustments = Partial<Record<AdjustmentKey, number>>;

export type TintState = {
  shadowsColor?: string;
  highlightsColor?: string;
};

export type CurveChannel = 'all' | 'red' | 'green' | 'blue';
export type CurveLevels = [number, number, number, number, number];
export type CurvesState = Partial<Record<CurveChannel, CurveLevels>>;
export interface MediaEditDocument {
  adjustments?: Adjustments;
  tint?: TintState;
  curves?: CurvesState;
}
export type DrawTool = 'pen' | 'arrow' | 'brush' | 'neon' | 'eraser';

export interface DrawAction {
  type: 'draw';
  tool: DrawTool;
  points: Array<{ x: number; y: number }>;
  color: string;
  brushSize: number;
  completedAt?: number;
  isShiftPressed?: boolean;
}

// Adapted from Ajaxy/telegram-tt@205684bc643666f9b8897a705d88a4b00aa69532, GPL-3.0-or-later.
export type TextLayerFont = 'roboto' | 'suez' | 'fugaz' | 'courier' | 'chewy' | 'sedan' | 'bubbles' | 'playwrite';
export type TextLayerAlign = 'left' | 'center' | 'right';
export interface TextLayerContent {
  value: string; color: string; size: number; align: TextLayerAlign;
  font: TextLayerFont; style: 'plain' | 'filled' | 'semi';
}
export interface EditorLayer {
  id: string; type: 'text' | 'photo' | 'sticker'; x: number; y: number; scale: number; rotation: number;
  text?: TextLayerContent; sticker?: { id: string }; photo?: { aspectRatio: number };
}
