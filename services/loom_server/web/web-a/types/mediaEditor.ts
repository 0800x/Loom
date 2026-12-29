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
