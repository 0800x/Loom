/** @jsxImportSource ../../lib/teact */
import { useMemo } from '../../lib/teact/teact';
import { useResize } from '../../hooks/useResize';
import './ColumnResize.scss';

const key = 'loom.web.leftWidth';
function save(width: number) {
  localStorage.setItem(key, String(width));
}
function reset() {
  localStorage.removeItem(key);
}

// MiddleColumn's drag handle, with the width scoped to desktop via CSS.
export default function ColumnResize({ column }: { column: HTMLElement }) {
  const ref = useMemo(() => ({ current: column }), [column]);
  const initial = Number(localStorage.getItem(key));
  const { initResize, resetResize, handleMouseUp } = useResize(
    ref, save, reset, initial >= 256 && initial <= 540 ? initial : undefined, '--loom-rail',
  );
  return (
    <div
      className="resize-handle"
      title="Drag to resize chats. Double-click to reset."
      onMouseDown={initResize}
      onMouseUp={handleMouseUp}
      onDoubleClick={resetResize}
    />
  );
}
