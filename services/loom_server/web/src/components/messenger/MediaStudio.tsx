import { PreviewPlayback } from './PreviewPlayback';
import { AttachmentStrip } from '../../../web-a/components/middle/composer/AttachmentModalItem';
import { VideoTrim, exportClip } from './VideoTrim';
import type { MediaTrim } from '../../../web-a/components/ui/mediaEditor/video/TrimTimeline';
import useHistoryBack from '../../../web-a/hooks/useHistoryBack';
import useEditHistory from '../../../web-a/components/ui/mediaEditor/hooks/useEditHistory';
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
  if (program && Object.values(e.adjustments).some(Boolean)) {
    frame = program.render(img, { width: img.width, height: img.height }, { adjustments: e.adjustments });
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
  if (!e.marks.length) return;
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
  for (const m of e.marks) {
    if (!m.text) continue;
    c.fillStyle = m.color;
    c.font =
      'bold ' +
      Math.round(Math.max(1, (m.size * canvas.width) / 640) * 5 + canvas.width * 0.025) +
      'px sans-serif';
    c.fillText(m.text, m.points[0][0] * canvas.width, m.points[0][1] * canvas.height);
  }
}

export function MediaStudio({
  file,
  close,
  send,
  files, update: updateFiles,
}: {
  file: File;
  close: () => void;
  send: (file: File, caption: string, progress: (value: number) => void) => Promise<void>;
  files?: File[]; update?: (files: File[]) => void;
}) {
  const count = files?.length ?? 1;
  const [url, setUrl] = useState(''),
    [img, load] = useState<HTMLImageElement>(),
    [caption, write] = useState('');
  const player = useRef<HTMLVideoElement>(null);
  const [duration, setDuration] = useState(0);
  const [trim, setTrim] = useState<MediaTrim>();
  const exporting = useRef<AbortController | null>(null);
  useEffect(() => () => exporting.current?.abort(), []);
  const [tool, selectTool] = useState<DrawTool>('pen');
  const [tab, open] = useState(''),
    [color, tint] = useState('#ffbe36'),
    [size, resize] = useState(6),
    [label, type] = useState('');
  const [progress, report] = useState<number | null>(null),
    [error, fail] = useState('');
  useHistoryBack({ isActive: true, onBack: () => { if (progress === null) close(); } });
  useHistoryBack({ isActive: !!tab, onBack: () => open('') });
  const [program, setProgram] = useState<AdjustmentsProgram>();
  useEffect(() => {
    if (!img || Math.max(img.width, img.height) > 4096 || !getCanRenderAdjustments()) return;
    const renderer = createAdjustmentsProgram();
    setProgram(renderer);
    return () => renderer?.dispose();
  }, [img]);
  const { doc: edit, canUndo, canRedo, commit, undo, redo, reset, getDoc, preview } = useEditHistory(initial);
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
  function update(change: Partial<Edit>) {
    if (progress !== null) return;
    const doc = { ...getDoc(), ...change };
    if (sliding.current) preview(doc);
    else commit(doc);
  }
  function finishSlide() {
    if (!sliding.current) return;
    sliding.current = false;
    commit(getDoc());
  }
  function point(e: PointerEvent<HTMLCanvasElement>): Point {
    const r = e.currentTarget.getBoundingClientRect();
    return [(e.clientX - r.left) / r.width, (e.clientY - r.top) / r.height];
  }
  async function submit() {
    if (progress !== null) return;
    player.current?.pause();
    report(0);
    fail('');
    try {
      let output = file;
      if (video && trim) {
        const controller = exporting.current = new AbortController();
        player.current?.pause();
        try { output = await exportClip(file, trim, controller.signal, n => report(n * .5)); }
        finally { exporting.current = null; }
      }
      if (img && edit !== initial) {
        const result = await new Promise<Blob | null>((resolve) =>
          canvas.current!.toBlob(resolve, 'image/png'),
        );
        if (!result) throw Error('Could not render edits');
        output = new File([result], file.name.replace(/\.[^.]*$/, '') + '-edited.png', { type: 'image/png' });
      }
      await send(output, caption, trim ? (n) => report(.5 + n * .5) : report);
    } catch (e) {
      fail(String(e));
      report(null);
    }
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
        {image && url && <div className="studio-backdrop" aria-hidden="true" style={{backgroundImage:'url("' + url + '")'}} />}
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
            {count > 1 ? count + ' attachments' : image ? 'Send photo' : video ? 'Send video' : mime.startsWith('audio/') ? 'Send audio' : 'Send file'}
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
            <canvas
              ref={canvas}
              style={{ touchAction: tab === 'Draw' || tab === 'Text' ? 'none' : 'auto' }}
              onPointerDown={(e) => {
                if (progress !== null || !img || !['Text', 'Draw'].includes(tab) || !e.isPrimary) return;
                if (tab === 'Text' && !label) return;
                const m = { tool, color, size, text: tab === 'Text' ? label : '', points: [point(e)] };
                if (!m.text) {
                  stroke.current = m;
                  e.currentTarget.setPointerCapture(e.pointerId);
                }
                update({ marks: [...edit.marks, m] });
              }}
              onPointerMove={(e) => {
                if (stroke.current && img && e.currentTarget.hasPointerCapture(e.pointerId)) {
                  stroke.current.points.push(point(e));
                  paint(e.currentTarget, img, edit, program);
                }
              }}
              onLostPointerCapture={() => (stroke.current = null)}
            />
          ) : video || mime.startsWith('audio/') ? (
            <PreviewPlayback {...{url, video, player, setDuration}} />
          ) : mime === 'image/gif' ? (
            <img src={url} alt={file.name} />
          ) : (
            <Icon name="document" size={54} />
          )}
        </div>
        {progress !== null && exporting.current && <button type="button" className="btn btn-text"
          onClick={() => exporting.current?.abort()}>Cancel export</button>}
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
          {files && updateFiles && files.length > 1 && <AttachmentStrip files={files} update={updateFiles} />}
          {video && player.current && Number.isFinite(duration) && duration > 1 &&
            <VideoTrim player={player.current} duration={duration} trim={trim} change={setTrim} />}
          {image && (
            <>
              <div className="studio-tools">
                {['Crop', 'Adjust', 'Draw', 'Text'].map((t, i) => (
                  <button key={t} aria-pressed={tab === t} onClick={() => open(t === tab ? '' : t)}>
                    <Icon name={['crop', 'colorize', 'brush', 'text'][i]} />
                    {t}
                  </button>
                ))}
              </div>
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
            {count > 1 ? 'Sent separately · Caption and edits apply to the first item' : file.name + ' · ' + formatBytes(file.size)}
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
