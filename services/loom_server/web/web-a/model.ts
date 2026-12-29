import type { DrawTool } from './types/mediaEditor';
import type { LoomSession } from '../src/lib/loom/session';
export type Chat = ReturnType<LoomSession['chatList']>[number] & { photo?: string | null };
export type View =
  | { kind: "resize" }
  | { kind: 'draw'; tool: DrawTool; color: string; select: (tool: DrawTool) => void }
  | { kind: 'formatter'; apply: (mark: string) => void }
  | { kind: 'levels'; stream: MediaStream }
  | { kind: 'switch'; label: string; checked: boolean; onCheck: (value: boolean) => void }
  | {
      kind: 'slider';
      label: string;
      value: number;
      min: number;
      max: number;
      onChange: (value: number) => void;
    }
  | {
      kind: 'folders' | 'profile';
      labels: string[];
      counts?: number[];
      index: number;
      select: (i: number) => void;
    }
  | { kind: 'chats'; rows: Chat[]; active?: string | null; open: (id: string) => void };
