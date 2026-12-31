// Adapted from Ajaxy/telegram-tt@205684bc643666f9b8897a705d88a4b00aa69532.
// Alexander Zinchuk and telegram-tt contributors, GPL-3.0-or-later.
// Loom uses React pointer capture and a separate canvas for the exported pixels.
import { useLayoutEffect, useRef, useState, type PointerEvent } from 'react';
import type { EditorLayer } from '../../../../types/mediaEditor';
import { measureLayer } from '../render/layers';
import { getSnapInset, type SnapAnchor } from './snapLayer';

export type Guides = { x?: SnapAnchor; y?: SnapAnchor };

type Props = {
  canvas: HTMLCanvasElement;
  layers: EditorLayer[];
  selectedId?: string;
  guides: Guides;
  start(event: PointerEvent, layer: EditorLayer, handle: boolean): void;
  remove(id: string): void;
  editText(): void;
};

export function LayersOverlay({canvas, layers, selectedId, guides, start, remove, editText}: Props) {
  const deletePress = useRef<{pointer: number; id: string} | null>(null);
  const [size, setSize] = useState({width: 0, height: 0});
  useLayoutEffect(() => {
    const observer = new ResizeObserver(([entry]) => {
      const {width, height} = entry.contentRect;
      setSize({width, height});
    });
    observer.observe(canvas);
    return () => observer.disconnect();
  }, [canvas]);

  if (!size.width || !size.height) return null;
  const inset = getSnapInset(size);
  const position = (anchor: SnapAnchor, length: number) =>
    anchor === 'center' ? length / 2 : anchor === 'start' ? inset : length - inset;

  return <div className="studio-layer-overlay" style={size}>
    {layers.map(layer => {
      const selected = layer.id === selectedId;
      const bounds = measureLayer(layer, canvas);
      return <div key={layer.id} className="studio-layer-box" data-selected={selected}
        style={{
          left: layer.x * size.width, top: layer.y * size.height,
          width: bounds.width * size.width / canvas.width,
          height: bounds.height * size.height / canvas.height,
          transform: 'translate(-50%, -50%) rotate(' + layer.rotation + 'deg)',
        }}
        onPointerDown={event => start(event, layer, false)}
        onDoubleClick={() => { if (layer.text) editText(); }}>
        {selected && <>
          <button type="button" className="studio-layer-delete" aria-label="Delete selected layer"
            onPointerDown={event => {
              event.stopPropagation();
              if (event.pointerType === 'mouse' || !event.isPrimary) return;
              event.preventDefault();
              deletePress.current = {pointer: event.pointerId, id: layer.id};
              event.currentTarget.setPointerCapture(event.pointerId);
            }}
            onPointerCancel={() => { deletePress.current = null; }}
            onPointerUp={event => {
              const press = deletePress.current;
              if (!press || press.pointer !== event.pointerId) return;
              deletePress.current = null;
              const bounds = event.currentTarget.getBoundingClientRect();
              if (press.id === layer.id && event.clientX >= bounds.left && event.clientX <= bounds.right
                && event.clientY >= bounds.top && event.clientY <= bounds.bottom) remove(layer.id);
            }}
            onClick={event => {
              // Keyboard and mouse activate through click. A delayed synthetic
              // click after touch must not delete the next selected layer.
              if (!event.detail || (event.nativeEvent as globalThis.PointerEvent).pointerType !== 'touch'
                && (event.nativeEvent as globalThis.PointerEvent).pointerType !== 'pen') remove(layer.id);
            }}>×</button>
          <div className="studio-layer-handle" title="Resize and rotate"
            onPointerDown={event => { event.stopPropagation(); start(event, layer, true); }} />
        </>}
      </div>;
    })}
    {guides.x && <i style={{left: position(guides.x, size.width), height: '100%', width: 1}} />}
    {guides.y && <i style={{top: position(guides.y, size.height), width: '100%', height: 1}} />}
  </div>;
}
