type Media = Record<string, unknown>;
const audio = new Map(
  Object.entries({
    mp3: 'audio/mpeg',
    m4a: 'audio/mp4',
    m4b: 'audio/mp4',
    aac: 'audio/aac',
    flac: 'audio/flac',
    wav: 'audio/wav',
    ogg: 'audio/ogg',
    oga: 'audio/ogg',
    opus: 'audio/ogg',
    weba: 'audio/webm',
    aiff: 'audio/aiff',
    wma: 'audio/x-ms-wma',
  }),
);
const types = new Map([
  ...audio,
  ...Object.entries({
    mp4: 'video/mp4',
    mov: 'video/quicktime',
    webm: 'video/webm',
    mkv: 'video/x-matroska',
    jpg: 'image/jpeg',
    jpeg: 'image/jpeg',
    gif: 'image/gif',
    png: 'image/png',
    webp: 'image/webp',
  }),
]);
const ext = (name: unknown) =>
  String(name || '')
    .toLowerCase()
    .split('.')
    .pop()!;
export const recordingPeaks = new WeakMap<File, number[]>();
const recordings = new WeakSet<File>();
const durations = new WeakMap<File, number>();
export function isVideoNote(file: File) {
  return recordings.has(file) && file.type.startsWith('video/');
}
export function recordingDuration(file: File) { return durations.get(file); }
export function recording(file: File, ms?: number) {
  if (ms && Number.isFinite(ms) && ms > 0) durations.set(file, Math.round(ms));
  recordings.add(file);
  return file;
}
export function audioType(name: unknown) {
  return audio.get(ext(name));
}
export function mediaKind(media: Media) {
  return media.kind === 'file' && audioType(media.name) ? 'audio' : String(media.kind || 'file');
}
export function isMusic(media: Media) {
  if (mediaKind(media) !== 'audio') return false;
  if (typeof media.music === 'boolean') return media.music;
  if (
    (Array.isArray(media.waveform) && media.waveform.length > 0) ||
    !media.name ||
    /^voice\.(webm|ogg|mp4|m4a|opus)$/i.test(String(media.name))
  )
    return false;
  return !!audioType(media.name) || String(media.name).toLowerCase().endsWith('.webm');
}
export function mediaType(file: File) {
  const type = file.type.split(';')[0].toLowerCase();
  return recordings.has(file)
    ? type
    : audioType(file.name) ||
        (!type || type === 'application/octet-stream' ? types.get(ext(file.name)) || type : type);
}
export async function inspectMedia(file: File) {
  const b = new Uint8Array(await file.slice(0, 32).arrayBuffer());
  const tag = String.fromCharCode(...b);
  let mime = mediaType(file);
  if (tag.startsWith('ID3') || (b[0] === 255 && (b[1] & 0xfe) === 250)) mime = 'audio/mpeg';
  else if (tag.startsWith('fLaC')) mime = 'audio/flac';
  else if (tag.startsWith('RIFF') && tag.slice(8, 12) === 'WAVE') mime = 'audio/wav';
  else if (tag.startsWith('OggS') && !mime.startsWith('video/')) mime = 'audio/ogg';
  else if (tag.slice(4, 11) === 'ftypM4A') mime = 'audio/mp4';
  else if (/^GIF8[79]a/.test(tag)) mime = 'image/gif';
  else if (tag.startsWith('\x89PNG')) mime = 'image/png';
  else if (b[0] === 255 && b[1] === 216 && b[2] === 255) mime = 'image/jpeg';
  else if (tag.startsWith('RIFF') && tag.slice(8, 12) === 'WEBP') mime = 'image/webp';
  const kind = ['audio', 'video', 'image'].find((k) => mime.startsWith(k + '/')) || 'file';
  return { mime, kind: isVideoNote(file) && kind === 'video' ? 'video_note' : kind, music: kind === 'audio' && !recordings.has(file) };
}

// Read only local metadata. Unsupported codecs should never block sending.
export async function audioDuration(file: File, mime: string): Promise<number | undefined> {
  if (typeof Audio === 'undefined') return;
  const audio = new Audio();
  const url = URL.createObjectURL(file.slice(0, file.size, mime));
  try {
    return await new Promise<number | undefined>((resolve) => {
      const timer = setTimeout(() => done(), 1800);
      function done(value?: number) {
        clearTimeout(timer);
        resolve(value);
      }
      audio.onloadedmetadata = () =>
        done(Number.isFinite(audio.duration) && audio.duration > 0 ? Math.round(audio.duration * 1000) : undefined);
      audio.onerror = () => done();
      audio.preload = 'metadata';
      audio.src = url;
    });
  } finally {
    audio.onerror = audio.onloadedmetadata = null;
    audio.removeAttribute('src');
    audio.load();
    URL.revokeObjectURL(url);
  }
}

// Preserve peaks across the whole clip, even on narrow screens.
export function voiceBars(samples: unknown, limit = 32): number[] {
  if (!Array.isArray(samples) || !samples.length) return [];
  const length = Math.min(samples.length, 6400);
  const bins = Array<number>(Math.min(limit, length)).fill(0);
  for (let i = 0; i < length; i++) {
    const value = samples[i];
    if (typeof value !== 'number' || !Number.isFinite(value)) continue;
    const bin = Math.floor(i * bins.length / length);
    bins[bin] = Math.max(bins[bin], Math.abs(value));
  }
  const max = Math.max(.001, ...bins);
  return bins.map(value => Math.round(100 * value / max) / 100);
}
