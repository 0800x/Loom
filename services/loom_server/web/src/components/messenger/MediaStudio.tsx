import { LayersOverlay, type Guides } from '../../../web-a/components/ui/mediaEditor/canvas/LayersOverlay';
import CurvesEditor from '../../../web-a/components/ui/mediaEditor/panels/CurvesEditor';
import { CURVE_CHANNELS, isCurvesDefault } from '../../../web-a/components/ui/mediaEditor/render/adjustments/curves';
import './MediaStudio.scss';
import type { EditorLayer, TintState, CurveChannel, CurvesState } from '../../../web-a/types/mediaEditor';
import { closeLayerFrames, drawLayers, type LayerFrames } from '../../../web-a/components/ui/mediaEditor/render/layers';
import { createAxisSnap, getLayerHalfExtents, getSnapInset } from '../../../web-a/components/ui/mediaEditor/canvas/snapLayer';
import { useLayoutEffect, useMemo } from 'react';
import { PreviewPlayback } from './PreviewPlayback';
import { AttachmentStrip } from '../../../web-a/components/middle/composer/AttachmentModalItem';
import { VideoTrim, exportClip } from './VideoTrim';
import type { MediaTrim } from '../../../web-a/components/ui/mediaEditor/video/TrimTimeline';
import useHistoryBack from '../../../web-a/hooks/useHistoryBack';
import useEditHistory, { type History } from '../../../web-a/components/ui/mediaEditor/hooks/useEditHistory';
import { renderActionsToCanvas } from '../../../web-a/components/ui/mediaEditor/render/drawActions';
import type { DrawTool } from '../../../web-a/types/mediaEditor';
import { WebA } from './WebA';
import { ADJUSTMENT_TOOLS } from '../../../web-a/components/ui/mediaEditor/render/adjustments/values';
import {
  createAdjustmentsProgram,
  getCanRenderAdjustments,
  type AdjustmentsProgram,
} from '../../../web-a/components/ui/mediaEditor/render/adjustments/adjustmentsProgram';
import type { Adjustments } from '../../../web-a/types/mediaEditor';
import { RecordingReview } from './RecordingReview';
import { mediaType, recordingDuration, isVideoNote } from '../../lib/loom/media';
import { useEffect, useRef, useState, type PointerEvent } from 'react';
import { createPortal } from 'react-dom';
import { Icon } from '../ui/Icon';
import { formatBytes } from '../../lib/clipboard';

type Point = [number, number];
type Mark = { tool: DrawTool; color: string; size: number; text: string; points: Point[] };
const initial = {
  turn: 0,
  flip: false,
  ratio: 0,
  zoom: 100,
  x: 50,
  y: 50,
  adjustments: {} as Adjustments,
  marks: [] as Mark[],
  layers: [] as EditorLayer[],
  tint: {} as TintState,
  curves: {} as CurvesState,
  frames: {} as LayerFrames,
};
type Edit = typeof initial;

const inkLayers = new WeakMap<HTMLCanvasElement, HTMLCanvasElement>();
function paint(canvas: HTMLCanvasElement, img: HTMLImageElement, e: Edit, program?: AdjustmentsProgram) {
  const swap = e.turn % 2,
    w = swap ? img.height : img.width,
    h = swap ? img.width : img.height;
  const width = Math.min(w, e.ratio ? h * e.ratio : w),
    height = e.ratio ? width / e.ratio : h;
  const scale = Math.min(1, 3072 / Math.max(width, height));
  canvas.width = Math.max(1, Math.round(width * scale));
  canvas.height = Math.max(1, Math.round(height * scale));
  const c = canvas.getContext('2d')!;
  c.save();
  c.scale(scale, scale);
  const z = e.zoom / 100;
  c.translate(
    width / 2 + (w * z - width) * (0.5 - e.x / 100),
    height / 2 + (h * z - height) * (0.5 - e.y / 100),
  );
  c.scale(e.flip ? -z : z, z);
  c.rotate((Math.PI * e.turn) / 2);
  let frame: CanvasImageSource = img;
  if (program && (Object.values(e.adjustments).some(Boolean) || Object.values(e.tint).some(Boolean) || !isCurvesDefault(e.curves))) {
    frame = program.render(img, { width: img.width, height: img.height }, { adjustments: e.adjustments, tint: e.tint, curves: e.curves });
  } else if (!program) {
    const { exposure = 0, contrast = 0, saturation = 0 } = e.adjustments;
    c.filter =
      'brightness(' +
      (100 + exposure) +
      '%) contrast(' +
      (100 + contrast) +
      '%) saturate(' +
      (100 + saturation) +
      '%)';
  }
  c.drawImage(frame, -img.width / 2, -img.height / 2);
  c.restore();
  if (!e.marks.length) return drawLayers(c, e.layers, canvas, { frames: e.frames });
  let ink = inkLayers.get(canvas);
  if (!ink) {
    ink = document.createElement('canvas');
    inkLayers.set(canvas, ink);
  }
  renderActionsToCanvas(
    c,
    ink,
    e.marks
      .filter((m) => !m.text)
      .map((m) => {
        const points = m.points.map(([x, y]) => ({ x: x * canvas.width, y: y * canvas.height }));
        if (points.length === 1) points.push({ ...points[0], x: points[0].x + 0.1 });
        return {
          type: 'draw',
          tool: m.tool,
          brushSize: Math.max(1, (m.size * canvas.width) / 640),
          color: m.color,
          points,
        };
      }),
    new DOMMatrix(),
  );
  drawLayers(c, e.layers, canvas, { frames: e.frames });
}

type Draft = { history: History<Edit>; thumbnail?: string; edit: Edit; caption: string; trim?: MediaTrim };
type Album = { albumId: string; albumIndex: number; albumCount: number };
type StudioProps = {
  file: File;
  close: () => void;
  send: (file: File, caption: string, progress: (value: number) => void, signal: AbortSignal, album?: Album) => Promise<void>;
  files?: File[]; update?: (files: File[]) => void;
};

async function exportImage(file: File, edit: Edit) {
  const img = new Image();
  const url = URL.createObjectURL(file);
  let renderer: AdjustmentsProgram | undefined;
  try {
    img.src = url;
    await img.decode();
    if (Math.max(img.width, img.height) <= 4096 && getCanRenderAdjustments()) {
      renderer = createAdjustmentsProgram();
      if (!renderer) throw Error('Image filters unavailable. Retry or reset edits.');
    }
    const canvas = document.createElement('canvas');
    paint(canvas, img, edit, renderer);
    const result = await new Promise<Blob | null>(resolve => canvas.toBlob(resolve, 'image/png'));
    if (!result) throw Error('Could not render edits');
    return new File([result], file.name.replace(/\.[^.]*$/, '') + '-edited.png', { type: 'image/png' });
  } finally {
    URL.revokeObjectURL(url);
    renderer?.dispose();
  }
}

export function MediaStudio(props: StudioProps) {
  const [selected, select] = useState(props.file);
  // A retry can start on another tile. Keep the original encrypted album
  // identity and the next unsent index above the keyed editor.
  const [batchState] = useState(() => ({id: crypto.randomUUID(), sent: 0, count: 0}));
  const [error, fail] = useState('');
  const [drafts] = useState(() => new Map<File, Draft>());
  const [items] = useState(() => new Map<File, { id: string; frames: LayerFrames }>());
  const file = props.files?.includes(selected) ? selected : props.file;
  const tile = useMemo(() => items.get(file) ?? {id: crypto.randomUUID(), frames: {} as LayerFrames}, [file, items]);
  useLayoutEffect(() => { items.set(file, tile); }, [file, tile, items]);
  // A partial send removes only the acknowledged prefix. Retain the remaining
  // tiles' undo stacks, but release bitmap memory for removed and sent tiles.
  useEffect(() => {
    const keep = new Set(props.files ?? [props.file]);
    for (const [source, item] of items) {
      if (keep.has(source)) continue;
      closeLayerFrames(item.frames);
      items.delete(source);
      drafts.delete(source);
    }
    if (!keep.has(selected)) select(props.file);
  }, [props.files, props.file, selected, items, drafts]);
  useEffect(() => () => items.forEach(item => closeLayerFrames(item.frames)), [items]);
  const {id, frames} = tile;
  return <StudioItem key={id} {...props} file={file} {...{select, drafts, frames, error, fail, batchState}} />;
}

function StudioItem({
  file, close, send, files, update: updateFiles, drafts, frames, select, error, fail, batchState,
}: StudioProps & {
  batchState: {id: string; sent: number; count: number};
  drafts: Map<File, Draft>; frames: LayerFrames; select(file: File): void; error: string; fail(value: string): void;
}) {
  const draft = drafts.get(file);
  const count = files?.length ?? 1;
  const [url, setUrl] = useState(''),
    [img, load] = useState<HTMLImageElement>(),
    [caption, write] = useState(draft?.caption ?? '');
  const player = useRef<HTMLVideoElement>(null);
  const [duration, setDuration] = useState(0);
  const [trim, setTrim] = useState<MediaTrim | undefined>(draft?.trim);
  const exporting = useRef<AbortController | null>(null);
  useEffect(() => () => exporting.current?.abort(), []);
  const [tool, selectTool] = useState<DrawTool>('pen');
  const [tab, open] = useState(''),
    [color, tint] = useState('#ffbe36'),
    [size, resize] = useState(6),
    [label, type] = useState('');
  const [progress, report] = useState<number | null>(null);
  useHistoryBack({ isActive: true, onBack: () => { if (progress === null) close(); } });
  useHistoryBack({ isActive: !!tab, onBack: () => open('') });
  const [program, setProgram] = useState<AdjustmentsProgram>();
  useEffect(() => {
    if (!img || Math.max(img.width, img.height) > 4096 || !getCanRenderAdjustments()) return;
    const renderer = createAdjustmentsProgram();
    setProgram(renderer);
    return () => renderer?.dispose();
  }, [img]);
  const { history: edits, doc: edit, canUndo, canRedo, commit, undo, redo, reset, getDoc, preview } = useEditHistory(initial, draft?.history);
  const [thumbnail, setThumbnail] = useState(draft?.thumbnail);
  useLayoutEffect(() => {
    drafts.set(file, {history: edits, thumbnail, edit, caption, trim});
  }, [file, edits, thumbnail, edit, caption, trim, drafts]);
  const sliding = useRef(false);
  const stroke = useRef<Mark | null>(null),
    canvas = useRef<HTMLCanvasElement>(null);
  const mime = mediaType(file);
  const image = /^image\/(png|jpeg|webp)$/.test(mime),
    video = mime.startsWith('video/');
  useEffect(() => {
    const u = URL.createObjectURL(file.slice(0, file.size, mime));
    setUrl(u);
    if (image) {
      const pic = new Image();
      pic.onload = () => load(pic);
      pic.onerror = () => fail('Image preview unavailable. You can still send the original.');
      pic.src = u;
    }
    return () => URL.revokeObjectURL(u);
  }, [file]);
  useEffect(() => {
    if (img && canvas.current) paint(canvas.current, img, edit, program);
  }, [edit, img, program]);
  useEffect(() => {
    // The full-size canvas has just been painted. Avoid re-encoding it or
    // drawing selection handles into the strip during a continuous gesture.
    if (!img || !canvas.current || count < 2 || edits.draft) return;
    if (edit === initial) {
      setThumbnail(undefined);
      return;
    }
    const source = canvas.current;
    const thumb = document.createElement('canvas');
    const scale = Math.min(1, 128 / Math.max(source.width, source.height));
    thumb.width = Math.max(1, Math.round(source.width * scale));
    thumb.height = Math.max(1, Math.round(source.height * scale));
    const context = thumb.getContext('2d');
    if (!context) return;
    context.drawImage(source, 0, 0, thumb.width, thumb.height);
    setThumbnail(thumb.toDataURL('image/webp', .85));
  }, [count, edit, edits.draft, img, program]);
  function update(change: Partial<Edit>) {
    if (progress !== null || exporting.current) return;
    const doc = { ...getDoc(), ...change };
    if (sliding.current) preview(doc);
    else commit(doc);
  }
  function finishSlide() {
    if (!sliding.current || pointers.current.size) return;
    sliding.current = false;
    commit(getDoc());
  }
  function point(e: PointerEvent<HTMLCanvasElement>): Point {
    const r = e.currentTarget.getBoundingClientRect();
    return [(e.clientX - r.left) / r.width, (e.clientY - r.top) / r.height];
  }
  const [channel, changeChannel] = useState<CurveChannel>('all');
  const [selectedId, chooseLayer] = useState('');
  const layerText = useRef<HTMLInputElement>(null);
  const active = edit.layers.find(l => l.id === selectedId) ?? edit.layers.at(-1);
  function addLayer(content: Pick<EditorLayer, 'type' | 'sticker' | 'text'>, position: Point = [.5,.5]) {
    const layer: EditorLayer = {id: crypto.randomUUID(), x: position[0], y: position[1], scale: 1, rotation: 0, ...content};
    update({layers: [...getDoc().layers, layer], frames});
    chooseLayer(layer.id);
    open('Layers');
  }
  async function importSticker(source: File) {
    try {
      if (!/^image\/(png|jpeg|webp)$/.test(source.type) || source.size > 8 * 1024 * 1024) throw Error('Use PNG, JPEG or WebP under 8 MiB');
      const bitmap = await createImageBitmap(source);
      if (!canvas.current || exporting.current) { bitmap.close(); return; }
      const id = crypto.randomUUID();
      frames[id] = {frames: [bitmap], frameRate: 1};
      addLayer({ type: 'sticker', sticker: {id} });
    } catch (e) { fail(String(e)); }
  }
  function changeLayer(change: Partial<EditorLayer>, id = active?.id) {
    update({layers: getDoc().layers.map(l => l.id === id ? {...l, ...change} : l)});
  }
  const pointers = useRef(new Map<number, Point>());
  const transform = useRef<((points: Point[]) => void) | null>(null);
  const [guides, setGuides] = useState<Guides>({});
  const gestureLayer = useRef('');
  const handleDrag = useRef(false);
  function startTransform(event: PointerEvent, layer?: EditorLayer, handle = false) {
    const target = canvas.current;
    if (!target || progress !== null || event.button !== 0 || pointers.current.size >= 2) return;
    if (pointers.current.size && handleDrag.current) return;
    if (!pointers.current.size) {
      if (tab === 'Layers' && !layer) return;
      gestureLayer.current = layer?.id ?? '';
      handleDrag.current = handle;
      if (layer) chooseLayer(layer.id);
    }
    const rect = target.getBoundingClientRect();
    pointers.current.set(event.pointerId, [(event.clientX - rect.left) / rect.width,
      (event.clientY - rect.top) / rect.height]);
    target.setPointerCapture(event.pointerId);
    sliding.current = true;
    beginTransform(target);
  }
  function beginTransform(target: HTMLCanvasElement) {
    const {width, height} = target.getBoundingClientRect();
    const [a,b = a] = [...pointers.current.values()];
    const distance = Math.hypot((b[0]-a[0])*width, (b[1]-a[1])*height);
    const angle = Math.atan2((b[1]-a[1])*height, (b[0]-a[0])*width);
    const base = getDoc();
    const layer = base.layers.find(l => l.id === gestureLayer.current);
    if (layer && handleDrag.current) {
      const polar = ([x,y]: Point) => {
        const dx = (x - layer.x) * width, dy = (y - layer.y) * height;
        return { angle: Math.atan2(dy, dx), radius: Math.hypot(dx, dy) };
      };
      const start = polar(a);
      transform.current = ([p]) => {
        const next = polar(p);
        changeLayer({
          scale: Math.max(.15, Math.min(5, layer.scale * next.radius / (start.radius || 1))),
          rotation: layer.rotation + (next.angle - start.angle) * 180 / Math.PI,
        }, layer.id);
      };
      return;
    }
    const extent = layer && getLayerHalfExtents(layer, target, width / target.width);
    const inset = getSnapInset({width, height});
    const snapX = createAxisSnap((layer?.x ?? .5)*width, extent?.width ?? 0, width, inset);
    const snapY = createAxisSnap((layer?.y ?? .5)*height, extent?.height ?? 0, height, inset);
    const bound = (x: number) => Math.min(1, Math.max(0, x));
    transform.current = ([p,q = p]) => {
      const dx = (p[0]+q[0]-a[0]-b[0]) / 2;
      const dy = (p[1]+q[1]-a[1]-b[1]) / 2;
      const vx = (q[0]-p[0])*width, vy = (q[1]-p[1])*height;
      const factor = distance > 1 ? Math.hypot(vx,vy) / distance : 1;
      if (tab === 'Crop' && img) {
        const zoom = Math.min(300, Math.max(100, Math.round(base.zoom * factor)));
        const aspect = base.turn % 2 ? img.height / img.width : img.width / img.height;
        const overflowX = Math.max(1, aspect / (base.ratio || aspect)) * zoom/100 - 1;
        const overflowY = Math.max(1, (base.ratio || aspect) / aspect) * zoom/100 - 1;
        update({zoom, x: overflowX ? 100*bound(base.x/100 - dx/overflowX) : 50,
          y: overflowY ? 100*bound(base.y/100 - dy/overflowY) : 50});
      } else if (layer) {
        const x = snapX((layer.x+dx)*width), y = snapY((layer.y+dy)*height);
        setGuides({x: x.anchor, y: y.anchor});
        changeLayer({ x: bound(x.value / width), y: bound(y.value / height),
          rotation: layer.rotation + (distance > 1 ? (Math.atan2(vy,vx) - angle)*180/Math.PI : 0),
          scale: Math.max(.15, Math.min(5, layer.scale * factor)) }, layer.id);
      }
    };
  }
  async function submit() {
    if (progress !== null || exporting.current) return;
    player.current?.pause();
    report(0);
    fail('');
    const controller = exporting.current = new AbortController();
    const { signal } = controller;
    const batch = files ?? [file];
    if (!batchState.sent) batchState.count = batch.length;
    let sent = 0;
    try {
      for (const source of batch) {
        signal.throwIfAborted();
        const item = drafts.get(source);
        const scale = item?.trim ? .5 : 0;
        let output = source;
        if (item?.trim) output = await exportClip(source, item.trim, signal, n => report((sent + n * scale) / count));
        else if (item && item.edit !== initial) output = await exportImage(source, item.edit);
        signal.throwIfAborted();
        await send(output, item?.caption ?? '', n => report((sent + scale + n * (1 - scale)) / count),
          signal, batchState.count > 1 ? {
            albumId: batchState.id, albumIndex: batchState.sent, albumCount: batchState.count,
          } : undefined);
        batchState.sent++;
        sent++;
      }
      close();
    } catch (e) {
      if (sent) updateFiles?.(batch.slice(sent));
      fail((sent ? 'Sent ' + sent + ' of ' + count + '. ' : '') + (signal.aborted ? 'Upload cancelled.' : String(e)));
      report(null);
    } finally { exporting.current = null; }
  }
  if (recordingDuration(file) !== undefined || isVideoNote(file)) {
    return <RecordingReview {...{ file, url, close, submit, progress, error, caption, write, trim }} change={setTrim} bind={el => {player.current = el;}} abort={() => exporting.current?.abort()} />;
  }
  const compact = !video && !mime.startsWith('image/');
  return createPortal(
    <div
      className={'studio-shade ' + (compact ? 'file-sheet' : 'visual-sheet')}
      onKeyDown={(e) => {
        if (progress !== null || e.nativeEvent.isComposing) return;
        if (e.key === 'Escape') {
          e.stopPropagation();
          if (tab) open('');
          else close();
          return;
        }
        if (!(e.ctrlKey || e.metaKey) || (e.target as Element).matches('input:not([type=range]), textarea')) return;
        if (e.key.toLowerCase() === 'z') {
          e.preventDefault();
          if (e.shiftKey) redo();
          else undo();
        } else if (e.key.toLowerCase() === 'y') {
          e.preventDefault();
          redo();
        }
      }}
    >
      <section
        className={'studio ' + (tab ? 'editing' : '')}
        role="dialog"
        aria-modal="true"
        aria-label="Send media"
      >
        {(image || mime === 'image/gif') && url && <div className="studio-backdrop" aria-hidden="true" style={{backgroundImage:'url("' + url + '")'}} />}
        <header>
          <button
            aria-label="Cancel attachment"
            className="ui-icon-btn"
            disabled={progress !== null}
            onClick={close}
          >
            <Icon name="close" />
          </button>
          <strong>
            {count > 1 ? count + ' attachments' : image ? 'Send photo' : video ? 'Send video' : mime === 'image/gif' ? 'Send GIF' : mime.startsWith('audio/') ? 'Send audio' : 'Send file'}
          </strong>
          {image && (
            <>
              <button
                className="ui-icon-btn"
                aria-label="Undo"
                disabled={!canUndo || progress !== null}
                onClick={undo}
              >
                <Icon name="undo" />
              </button>
              <button
                className="ui-icon-btn"
                aria-label="Redo"
                disabled={!canRedo || progress !== null}
                onClick={redo}
              >
                <Icon name="redo" />
              </button>
              <button
                className="btn btn-text"
                disabled={progress !== null}
                onClick={() => reset(initial)}
              >
                Reset
              </button>
            </>
          )}
        </header>
        <div className="studio-frame">
          {image ? (
            <>
            <canvas
              ref={canvas}
              style={{ touchAction: tab ? 'none' : 'auto' }}
              onPointerDown={(e) => {
                if (progress !== null || !img) return;
                const pt = point(e);
                if (tab === 'Crop' || (tab === 'Layers' && active)) {
                  startTransform(e);
                } else if (tab === 'Text' && label && e.isPrimary) {
                  addLayer({type:'text', text: {value: label, color, size: .025 + size/128, align:'center', font:'roboto', style:'plain'}}, pt);
                } else if (tab === 'Draw' && e.isPrimary) {
                  const m = {tool, color, size, text:'', points:[pt]};
                  stroke.current = m;
                  e.currentTarget.setPointerCapture(e.pointerId);
                  update({ marks: [...edit.marks, m] });
                }
              }}
              onPointerMove={(e) => {
                if (pointers.current.has(e.pointerId)) {
                  pointers.current.set(e.pointerId, point(e));
                  transform.current?.([...pointers.current.values()]);
                } else if (stroke.current && img && e.currentTarget.hasPointerCapture(e.pointerId)) {
                  stroke.current.points.push(point(e));
                  paint(e.currentTarget, img, getDoc(), program);
                }
              }}
              onLostPointerCapture={e => {
                stroke.current = null;
                if (!pointers.current.delete(e.pointerId)) return;
                if (pointers.current.size) beginTransform(e.currentTarget);
                else { transform.current = null; setGuides({}); finishSlide(); }
              }}
            />
            {tab === 'Layers' && canvas.current && active && progress === null &&
              <LayersOverlay canvas={canvas.current} layers={edit.layers} selectedId={active.id}
                guides={guides} start={startTransform}
                remove={id => update({layers: getDoc().layers.filter(l => l.id !== id)})}
                editText={() => layerText.current?.focus()} />}
            </>
          ) : video || mime.startsWith('audio/') ? (
            <PreviewPlayback {...{url, video, player, setDuration}} />
          ) : mime === 'image/gif' ? (
            <img src={url} alt={file.name} style={{objectFit:"contain",maxHeight:"100%",maxWidth:"100%"}} />
          ) : (
            <Icon name="document" size={54} />
          )}
        </div>
        {progress !== null && exporting.current && <button type="button" className="btn btn-text"
          onClick={() => exporting.current?.abort()}>Cancel upload</button>}
        <fieldset
          disabled={progress !== null}
          onPointerDownCapture={(e) => {
            if ((e.target as Element).matches('.RangeSlider__input')) sliding.current = true;
          }}
          onPointerUpCapture={finishSlide}
          onPointerCancelCapture={finishSlide}
          onLostPointerCapture={finishSlide}
          onBlurCapture={finishSlide}
        >
          {files && updateFiles && files.length > 1 && <AttachmentStrip
            thumbnailFor={source => source === file ? thumbnail : drafts.get(source)?.thumbnail}
            files={files} update={updateFiles} active={file} select={select}
          />}
          {video && player.current && Number.isFinite(duration) && duration > 1 &&
            <VideoTrim player={player.current} duration={duration} trim={trim} change={setTrim} />}
          {image && (
            <>
              <div className="studio-tools">
                {['Crop', 'Adjust', 'Draw', 'Text', 'Layers'].map((t, i) => (
                  <button key={t} aria-pressed={tab === t} onClick={() => open(t === tab ? '' : t)}>
                    <Icon name={['crop', 'colorize', 'brush', 'text', 'stickers'][i]} />
                    {t}
                  </button>
                ))}
              </div>
              {tab === 'Adjust' && program && <div className="studio-tools">
                {(['shadowsColor','highlightsColor'] as const).map(key =>
                  <label key={key}>{key === 'shadowsColor' ? 'Shadows tint' : 'Highlights tint'}
                    <input type="color" value={edit.tint[key] ?? '#ffffff'} onChange={e => update({tint: {...edit.tint, [key]: e.target.value}})} />
                  </label>)}
                <button onClick={() => update({tint:{}})}>Clear tint</button>
                <button onClick={() => open('Curves')}>Curves</button>
              </div>}
              {tab === 'Curves' && program && <>
                <div className="studio-tools">
                  {CURVE_CHANNELS.map(k => <button key={k} aria-pressed={channel === k}
                    onClick={() => changeChannel(k)}>{k}</button>)}
                  <button onClick={() => update({curves:{}})}>Reset curves</button>
                </div>
                <CurvesEditor channel={channel} curves={edit.curves}
                  onPreview={curves => preview({...getDoc(), curves})}
                  onCommit={curves => commit({...getDoc(), curves})} />
              </>}
              {tab === 'Layers' && <>
                <div className="studio-tools">
                  {['❤️','🔥','😍','🎉','😎','✨'].map(value => <button key={value} aria-label={'Sticker ' + value}
                    onClick={() => addLayer({type:'text', text:{value,color,size:.17,align:'center',font:'roboto',style:'plain'}})}>{value}</button>)}
                  <label>Sticker<input aria-label="Import sticker" type="file" accept="image/png,image/webp,image/jpeg"
                    onChange={e => {const source=e.target.files?.[0]; if(source) void importSticker(source); e.target.value='';}} /></label>
                </div>
                {active && <div className="studio-tools">
                  <select aria-label="Layer" value={active.id} onChange={e => chooseLayer(e.target.value)}>
                    {edit.layers.map((l,i) => <option key={l.id} value={l.id}>{i+1} · {l.text?.value.slice(0,12) ?? 'Sticker'}</option>)}
                  </select>
                  <button disabled={active === edit.layers.at(-1)}
                    onClick={() => update({layers:[...edit.layers.filter(l => l !== active), active]})}>Bring to front</button>
                  <button disabled={active === edit.layers[0]}
                    onClick={() => update({layers:[active, ...edit.layers.filter(l => l !== active)]})}>Send to back</button>
                  <button onClick={() => {
                    const id = crypto.randomUUID();
                    const offset = (v: number) => v > .9 ? v - .08 : v + .08;
                    const copy = {...active, id, x:offset(active.x), y:offset(active.y)};
                    update({layers:[...getDoc().layers, copy]});
                    chooseLayer(id);
                  }}>Duplicate</button>
                  <button onClick={() => changeLayer({rotation: active.rotation + 15})}>Rotate 15°</button>
                  <button onClick={() => update({layers:edit.layers.filter(l => l !== active)})}>Remove layer</button>
                  {active.text && <>
                    <input ref={layerText} aria-label="Layer text" value={active.text.value} onChange={e => changeLayer({text:{...active.text!,value:e.target.value}})} />
                    <input type="color" aria-label="Layer color" value={active.text.color}
                      onChange={event => changeLayer({text:{...active.text!,color:event.target.value}})} />
                    <select aria-label="Text alignment" value={active.text.align}
                      onChange={event => changeLayer({text:{...active.text!,align:event.target.value as 'left'|'center'|'right'}})}>
                      <option value="left">Left</option><option value="center">Center</option><option value="right">Right</option>
                    </select>
                    <button onClick={() => changeLayer({text:{...active.text!,style: active.text?.style === 'plain' ? 'filled' : 'plain'}})}>Background</button>
                  </>}
                  <WebA kind="slider" label="Layer size" min={15} max={500} value={Math.round(active.scale * 100)} onChange={value => changeLayer({scale:value/100})} />
                  <small>Drag to move · Pinch to resize and rotate</small>
                </div>}
              </>}
              {tab === 'Crop' && (
                <div className="studio-tools">
                  <button aria-label="Rotate" onClick={() => update({ turn: edit.turn + 1 })}>
                    <Icon name="rotate" />
                  </button>
                  <button aria-label="Mirror" onClick={() => update({ flip: !edit.flip })}>
                    <Icon name="flip" />
                  </button>
                  {[0, 1, 4 / 3, 16 / 9, 9 / 16].map((r, i) => (
                    <button key={i} aria-pressed={edit.ratio === r} onClick={() => update({ ratio: r })}>
                      {['Free', '1:1', '4:3', '16:9', '9:16'][i]}
                    </button>
                  ))}
                </div>
              )}
              {tab === 'Adjust' &&
                ADJUSTMENT_TOOLS.filter(
                  (t) => program || ['exposure', 'contrast', 'saturation'].includes(t.key),
                ).map(({ key, labelKey, min }) => (
                  <WebA
                    key={key}
                    kind="slider"
                    label={labelKey}
                    min={min}
                    max={100}
                    value={edit.adjustments[key] ?? 0}
                    onChange={(value) => update({ adjustments: { ...edit.adjustments, [key]: value } })}
                  />
                ))}
              {tab === 'Crop' &&
                (['zoom', 'x', 'y'] as const).map((k) => (
                  <WebA
                    key={k}
                    kind="slider"
                    label={{ zoom: 'Zoom', x: 'Horizontal', y: 'Vertical' }[k]}
                    min={k === 'zoom' ? 100 : 0}
                    max={k === 'zoom' ? 300 : 100}
                    value={edit[k]}
                    onChange={(value) => update({ [k]: value })}
                  />
                ))}
              {tab === 'Draw' && <WebA kind="draw" tool={tool} select={selectTool} color={color} />}
              {['Draw', 'Text'].includes(tab) && (
                <div className="studio-tools">
                  <input type="color" aria-label="Ink" value={color} onChange={(e) => tint(e.target.value)} />
                  <input
                    aria-label="Size"
                    type="range"
                    min="1"
                    max="25"
                    value={size}
                    onChange={(e) => resize(Number(e.target.value))}
                  />
                  {tab === 'Text' && (
                    <input
                      placeholder="Type, then tap photo"
                      value={label}
                      onChange={(e) => type(e.target.value)}
                    />
                  )}
                </div>
              )}
            </>
          )}
          {(compact || count > 1) && <small>
            {count > 1 ? 'Album · ' + (files!.indexOf(file) + 1) + ' / ' + count + ' · ' + file.name : file.name + ' · ' + formatBytes(file.size)}
          </small>}
          {error && <p role="alert">{error}</p>}
          {progress !== null && <progress value={progress} max="1" />}
          <footer>
            <input
              dir="auto"
              placeholder="Add a caption…"
              value={caption}
              maxLength={30000}
              onChange={(e) => write(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter' && !e.nativeEvent.isComposing) void submit();
              }}
            />
            <button className="btn btn-primary" onClick={submit}>
              {progress !== null ? 'Sending…' : count > 1 ? 'Send ' + count : 'Send'}
              <Icon name="send" size={18} />
            </button>
          </footer>
        </fieldset>
      </section>
    </div>,
    document.body,
  );
}
