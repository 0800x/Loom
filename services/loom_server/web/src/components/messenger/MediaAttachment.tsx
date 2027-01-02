import { createPortal } from 'react-dom';
import { RoundVideo } from '../../../web-a/components/middle/message/RoundVideo';
import { MapPreview } from './MapPreview';
import { savedGifs, toggleGif } from '../../lib/loom/savedGifs';
import { MediaViewerSlides } from '../../../web-a/components/mediaViewer/MediaViewerSlides';
import { Transcript } from '../../speech/LocalSpeech';
import { isMusic, mediaKind, audioType, recording } from '../../lib/loom/media';
import { AudioRow, GroupQueue } from './Player';
import { useEffect, useState, useContext } from 'react';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { decryptMediaBytes } from '../../lib/loom/crypto';
import { formatBytes } from '../../lib/clipboard';
import { Icon } from '../ui/Icon';
import { Modal } from '../ui/Modal';

const urlCache = new Map<string, string>();
const inflight = new Map<string, Promise<string>>();
const MAX_CACHE = 64;
let cacheOwner: LoomSession['vault'];
function clearMedia() {
  for (const url of urlCache.values()) URL.revokeObjectURL(url);
  urlCache.clear();
  inflight.clear();
  cacheOwner = null;
}
if (typeof window !== 'undefined') window.addEventListener('loom-session-cleared', clearMedia);

function safeFilename(raw: unknown, fallback: string): string {
  if (typeof raw !== 'string' || !raw.trim()) return fallback;
  return (
    raw
      .replace(/[\\/<>:"|?*\u0000-\u001f]/g, '_')
      .trim()
      .slice(0, 140) || fallback
  );
}

function mimeFor(media: Record<string, unknown>, name: string): string {
  const videoMime = media.videoMime ?? media.mime;
  if (media.kind === 'video' && typeof videoMime === 'string' &&
    ['video/mp4','video/webm','video/quicktime','video/x-matroska'].includes(videoMime)) return videoMime;
  if (media.kind === 'video_note' && (videoMime === 'video/webm' || videoMime === 'video/mp4')) return videoMime;
  if (typeof media.mime === 'string' && /^image\/(jpeg|png|webp|gif)$/.test(media.mime)) return media.mime;
  if (mediaKind(media) === 'audio')
    return audioType(name) || (name.endsWith('.webm') ? 'audio/webm' : 'audio/mpeg');
  const ext = name.split('.').pop()?.toLowerCase();
  const map: Record<string, string> = {
    jpg: 'image/jpeg',
    jpeg: 'image/jpeg',
    png: 'image/png',
    gif: 'image/gif',
    webp: 'image/webp',
    mp4: 'video/mp4',
    webm: 'video/webm',
    mov: 'video/quicktime',
    mp3: 'audio/mpeg',
    ogg: 'audio/ogg',
    opus: 'audio/ogg',
    wav: 'audio/wav',
    m4a: 'audio/mp4',
    pdf: 'application/pdf',
    txt: 'text/plain',
    zip: 'application/zip',
    json: 'application/json',
  };
  return (
    (ext && map[ext]) ||
    (media.kind === 'image'
      ? 'image/jpeg'
      : media.kind === 'video' || media.kind === 'video_note'
        ? 'video/mp4'
        : media.kind === 'audio'
          ? 'audio/ogg'
          : 'application/octet-stream')
  );
}

/** Extract only a valid capability ID; fetching itself always goes to the current Loom origin. */
export function attachmentIdFromMedia(media: Record<string, unknown>): string | null {
  if (typeof media.url !== 'string') return null;
  try {
    const u = new URL(media.url, window.location.origin);
    const match = /^\/api\/v1\/attachments\/(att_[a-f0-9]{64})$/.exec(u.pathname);
    return match ? match[1] : null;
  } catch {
    return null;
  }
}

export function getBlobUrl(
  id: string,
  media: Record<string, unknown>,
  session: LoomSession,
  name: string,
): Promise<string> {
  const key = String(media.key ?? '');
  const expected = Number(media.bytes ?? 0);
  const owner = session.vault;
  if (!owner) return Promise.reject(Error('Session closed'));
  if (cacheOwner !== owner) {
    clearMedia();
    cacheOwner = owner;
  }
  const cacheKey = `${id}:${key}`;
  const cached = urlCache.get(cacheKey);
  if (cached) return Promise.resolve(cached);
  const existing = inflight.get(cacheKey);
  if (existing) return existing;

  const task = (async () => {
    const encrypted = await session.api.downloadAttachment(id);
    const clear = await decryptMediaBytes(encrypted, key, expected);
    if (owner !== session.vault || owner !== cacheOwner) {
      clear.fill(0);
      throw Error('Session changed');
    }
    const blob = new Blob([clear], { type: mimeFor(media, name) });
    const objectUrl = URL.createObjectURL(blob);
    urlCache.set(cacheKey, objectUrl);
    if (urlCache.size > MAX_CACHE) {
      const oldestKey = urlCache.keys().next().value as string | undefined;
      if (oldestKey) {
        URL.revokeObjectURL(urlCache.get(oldestKey)!);
        urlCache.delete(oldestKey);
      }
    }
    return objectUrl;
  })();
  inflight.set(cacheKey, task);
  task
    .finally(() => {
      if (inflight.get(cacheKey) === task) inflight.delete(cacheKey);
    })
    .catch(() => {});
  return task;
}

async function downloadMedia(id: string, media: Record<string, unknown>, session: LoomSession, name: string) {
  const encrypted = await session.api.downloadAttachment(id);
  const clear = await decryptMediaBytes(encrypted, String(media.key ?? ''), Number(media.bytes ?? 0));
  const blob = new Blob([clear], { type: mimeFor(media, name) });
  const url = URL.createObjectURL(blob);
  saveUrl(url, name);
  setTimeout(() => URL.revokeObjectURL(url), 60_000);
}

function saveUrl(url: string, name: string) {
  const anchor = document.createElement('a');
  anchor.href = url;
  anchor.download = name;
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
}

export function MediaAttachment({ message, session }: { message: VisibleMessage; session: LoomSession }) {
  const media = message.content.attachment;
  const [url, setUrl] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const [lightbox, setLightbox] = useState(false);
  const [downloading, setDownloading] = useState(false);
  const [retryKey, setRetryKey] = useState(0);

  if (!media) return null;
  const id = attachmentIdFromMedia(media);
  const kind = mediaKind(media);
  const name = safeFilename(
    media.name,
    kind === 'image'
      ? `photo-${id?.slice(4, 10)}.jpg`
      : kind === 'video' || kind === 'video_note'
        ? `video-${id?.slice(4, 10)}.mp4`
        : 'loom-file',
  );
  const bytes = Number(media.bytes ?? 0);
  const autoLoad = kind === 'image' && Boolean(id) && message.readable;

  useEffect(() => {
    if (!autoLoad || !id) return;
    let cancelled = false;
    setLoading(true);
    setError(null);
    getBlobUrl(id, media, session, name)
      .then((objectUrl) => {
        if (!cancelled) setUrl(objectUrl);
      })
      .catch((err) => {
        if (!cancelled) setError(err instanceof Error ? err.message : String(err));
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [autoLoad, id, retryKey, session]);

  if (!message.readable || !id) {
    return (
      <div className="media-error">
        <Icon name="lock" size={16} /> Encrypted attachment unavailable
      </div>
    );
  }

  async function handleDownload() {
    setDownloading(true);
    setError(null);
    try {
      await downloadMedia(id!, media!, session, name);
    } catch (err) {
      setError(err instanceof Error ? err.message : String(err));
    } finally {
      setDownloading(false);
    }
  }

  if (kind === 'image') {
    const width = Number(media.width ?? 0) || undefined;
    const height = Number(media.height ?? 0) || undefined;
    return (
      <div className="media-block">
        {url ? (
          <img
            className="media-image"
            src={url}
            alt={name}
            width={width}
            height={height}
            onClick={() => setLightbox(true)}
          />
        ) : (
          <div
            className="image-placeholder"
            onClick={error ? () => setRetryKey((k) => k + 1) : undefined}
            style={error ? { cursor: 'pointer' } : undefined}
          >
            {error ? (
              <>
                <Icon name="warning" size={18} /> Load failed — retry
              </>
            ) : loading ? (
              <>
                <span className="spinner spinner-dark" /> Decrypting photo…
              </>
            ) : (
              <>
                <Icon name="lock" size={16} /> Encrypted photo
              </>
            )}
          </div>
        )}
        {isGif(message) && <SaveGif session={session} media={media} id={id} />}
        {lightbox && url && <MediaGallery message={message} session={session} close={() => setLightbox(false)} />}
      </div>
    );
  }

  const transcript = id && (kind === 'video_note' || (kind === 'audio' && !isMusic(media))) ?
    <Transcript key={id} source={async () => {
      return attachmentFile(message, session);
    }} /> : null;
  if (kind === 'video') {
    return <div className="media-block">
      <button type="button" className="image-placeholder gallery-video-tile" onClick={() => setLightbox(true)}
        aria-label="Open video">
        <Icon name="play" size={28} /><span>{formatBytes(bytes)}</span>
      </button>
      {lightbox && <MediaGallery message={message} session={session} close={() => setLightbox(false)} />}
    </div>;
  }
  if (kind === 'video_note') {
    return (
      <div className="media-block">
        {url ? (
          <RoundVideo key={url} url={url} durationMs={Number(media.durationMs)}
            onError={() => { setUrl(null); setError('Playback failed'); }} />
        ) : (
          <button
            type="button"
            className="image-placeholder"
            style={{ border: 0 }}
            onClick={async () => {
              setLoading(true);
              setError(null);
              try {
                setUrl(await getBlobUrl(id, media, session, name));
              } catch (err) {
                setError(err instanceof Error ? err.message : String(err));
              } finally {
                setLoading(false);
              }
            }}
          >
            {error ? (
              <>
                <Icon name="warning" size={18} /> Retry video
              </>
            ) : loading ? (
              <span className="spinner spinner-dark" />
            ) : (
              <>
                <Icon name="play" size={26} /> Load video · {formatBytes(bytes)}
              </>
            )}
          </button>
        )}
        {transcript}
      </div>
    );
  }

  if (kind === 'audio') return <div className={transcript ? "voice-clip" : undefined}><AudioRow message={message} session={session} />{transcript}</div>;
  const ext = (name.split('.').pop() || 'FILE').slice(0, 4).toUpperCase();
  return (
    <div className="media-block">
      <button
        type="button"
        className="file-card"
        style={{ border: 0, background: 'transparent', textAlign: 'left', color: 'inherit' }}
        disabled={downloading}
        onClick={() => void handleDownload()}
      >
        <span className="file-ext-badge">{downloading ? '…' : ext}</span>
        <span className="file-details">
          <span className="file-name">{name}</span>
          <span className="file-size" style={{ display: 'block' }}>
            {formatBytes(bytes)} · click to decrypt & download
          </span>
        </span>
        <Icon name="download" size={19} />
      </button>
      {error && (
        <div className="media-error">
          <Icon name="warning" size={15} /> {error}
        </div>
      )}
    </div>
  );
}

export function LocationAttachment({ message }: { message: VisibleMessage }) {
  const point = message.content.location;
  if (!point) return null;
  return <div className="location-card">
    <strong><Icon name="location" size={20} /> Shared location</strong>
    <div dir="ltr">{point.lat.toFixed(5)}, {point.lon.toFixed(5)}</div>
    <MapPreview lat={point.lat} lon={point.lon} />
  </div>;
}

function SaveGif({session,media,id}:{session:LoomSession;media:Record<string,unknown>;id:string}) {
  const [saved,set]=useState(false), [busy,wait]=useState(false);
  useEffect(()=>{
    let alive=true;
    const update=()=>void savedGifs(session).then(gifs=>{if(alive)set(gifs.some(g=>g.id===id));}).catch(()=>{});
    update();
    window.addEventListener('loom-saved-gifs',update);
    return ()=>{alive=false;window.removeEventListener('loom-saved-gifs',update);};
  },[id,session]);
  return <button type="button" disabled={busy} className="gif-favorite" aria-pressed={saved} onClick={async e=>{
    e.stopPropagation();
    wait(true);
    try {await toggleGif(session,{id,media});}
    catch {session.setError('Could not update saved GIFs');}
    finally {wait(false);}
  }}><Icon name={saved?'check':'gifs'} size={18}/>{saved?'Remove from GIFs':'Add to GIFs'}</button>;
}
export function isGif(m: VisibleMessage) {
  const a = m.content.attachment;
  return !!a && (a.mime === 'image/gif' || String(a.name).toLowerCase().endsWith('.gif'));
}
// Account-scoped, bounded in-memory cache for playback and transcription.
const recentFiles = new WeakMap<object, Map<string, { bytes: number; pending: Promise<File> }>>();
export async function attachmentFile(m: VisibleMessage, session: LoomSession) {
  const media = m.content.attachment;
  const id = media && attachmentIdFromMedia(media);
  if (!media || !id) throw Error('Attachment unavailable');
  const name = safeFilename(media.name, 'attachment');
  const owner = session.vault;
  if (!owner) throw Error('Session closed');
  const bytes = Number(media.bytes);
  const maxBytes = 24 * 1024 * 1024;
  const cache = recentFiles.get(owner) ?? new Map<string, { bytes: number; pending: Promise<File> }>();
  recentFiles.set(owner, cache);
  const key = JSON.stringify([id, media.key, bytes, name, media.kind]);
  const hit = cache.get(key);
  if (hit) {
    cache.delete(key);
    cache.set(key, hit);
    return hit.pending;
  }
  const pending = loadFile(session, id, media, name);
  if (bytes > 0 && bytes <= maxBytes) {
    let used = bytes;
    for (const entry of cache.values()) used += entry.bytes;
    for (const [old, entry] of cache) {
      if (used <= maxBytes && cache.size < 6) break;
      cache.delete(old);
      used -= entry.bytes;
    }
    cache.set(key, {bytes, pending});
    void pending.catch(() => {
      if (cache.get(key)?.pending === pending) cache.delete(key);
    });
  }
  return pending;
}
export async function loadFile(session: LoomSession, id: string, media: Record<string, unknown>, name: string) {
  const raw = await session.api.downloadAttachment(id);
  const data = await decryptMediaBytes(raw, String(media.key ?? ''), Number(media.bytes ?? 0));
  const file = new File([data], name, { type: mimeFor(media, name) });
  return mediaKind(media) === 'video_note' || (mediaKind(media) === 'audio' && !isMusic(media))
    ? recording(file, Number(media.durationMs)) : file;
}

const galleryExtensions = new Map([
  ['video/webm','webm'], ['video/mp4','mp4'], ['video/quicktime','mov'], ['video/x-matroska','mkv'],
  ['image/jpeg','jpg'], ['image/png','png'], ['image/gif','gif'], ['image/webp','webp'],
]);

function MediaGallery({message, session, close}: {message: VisibleMessage; session: LoomSession; close(): void}) {
  const group = useContext(GroupQueue);
  const gallery = (group.length ? group : session.visibleMessages(message.conversationId))
    .filter(m => m.conversationId === message.conversationId && m.readable && m.content.attachment &&
      ['image','video'].includes(mediaKind(m.content.attachment)) && attachmentIdFromMedia(m.content.attachment));
  const [selected, select] = useState(message.clientId);
  const index = gallery.findIndex(m => m.clientId === selected);
  const active = gallery[index] || message;
  const media = active.content.attachment!;
  const id = attachmentIdFromMedia(media)!;
  const video = mediaKind(media) === 'video';
  const extension = galleryExtensions.get(String(media.videoMime ?? media.mime)) ?? (video ? 'mp4' : 'jpg');
  const name = safeFilename(media.name, (video ? 'video-' : 'photo-') + id.slice(4,10) + '.' + extension);
  const [downloadError, setDownloadError] = useState('');
  const move = (step: number) => {
    if (index >= 0 && gallery[index + step]) select(gallery[index + step].clientId);
  };
  // Escape the tile's clipping and transform context, including on mobile.
  return createPortal(<Modal title={index >= 0 ? (index+1) + ' / ' + gallery.length : name}
    subtitle={formatBytes(Number(media.bytes || 0))} onClose={close} width="min(64rem, 100vw)"
    footer={<>
      <button className="ui-icon-btn" disabled={index <= 0} onClick={() => move(-1)} aria-label="Previous media">‹</button>
      <button className="btn btn-secondary" onClick={() => {
        setDownloadError('');
        void getBlobUrl(id,media,session,name).then(url => saveUrl(url,name)).catch(() => setDownloadError(id));
      }}>
        <Icon name="download" size={17} /> Download original
      </button>
      <button className="ui-icon-btn" disabled={index < 0 || index >= gallery.length-1} onClick={() => move(1)} aria-label="Next media">›</button>
    </>}>
    {downloadError === id && <p role="alert">Download failed. Please retry.</p>}
    <GallerySlide key={id} {...{id,media,session,name,video,move,close}} />
  </Modal>, document.body);
}

function GallerySlide({id, media, session, name, video, move, close}: {
  id: string; media: Record<string, unknown>; session: LoomSession; name: string;
  video: boolean; move(step: number): void; close(): void;
}) {
  const [src, show] = useState('');
  const [error, fail] = useState(false);
  const [attempt, retry] = useState(0);
  useEffect(() => {
    let alive = true;
    getBlobUrl(id, media, session, name).then(url => { if (alive) show(url); })
      .catch(() => { if (alive) fail(true); });
    return () => { alive = false; };
  }, [id, session, name, attempt, media]);
  if (error) return <div role="alert">Media unavailable
    <button className="btn btn-secondary" onClick={() => {
      show('');
      fail(false);
      retry(n => n + 1);
    }}>Retry</button>
  </div>;
  if (!src) return <p role="status">Decrypting…</p>;
  return <MediaViewerSlides {...{src,name,video,move,close}} onError={() => fail(true)} />;
}
