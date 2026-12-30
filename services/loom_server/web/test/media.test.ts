import { describe, it, expect } from 'vitest';
import { voiceBars, inspectMedia, recording, isMusic, mediaKind } from '../src/lib/loom/media';
import { messagePreview } from '../src/lib/loom/session';
describe('Music vs recorder', () => {
  it('uses the native music flag for uploads, including generic MIME types', async () => {
    for (const name of ['song.MP3', 'song.flac', 'song.m4a', 'song.wav', 'song.opus']) {
      expect(await inspectMedia(new File(['sample'], name, { type: 'application/octet-stream' }))).toMatchObject({
        kind: 'audio',
        music: true,
      });
    }
    expect(await inspectMedia(new File(['ID3'], 'no-extension'))).toMatchObject({ kind: 'audio', music: true });
    expect(await inspectMedia(recording(new File(['OggS'], 'Voice.ogg', { type: 'audio/ogg' })))).toMatchObject({
      kind: 'audio',
      music: false,
    });
  });
  it('recognizes old tracks and respects explicitly marked voice notes', () => {
    expect(isMusic({ kind: 'audio', name: 'Artist - Song.mp3' })).toBe(true);
    expect(isMusic({ kind: 'audio', name: 'Voice.webm' })).toBe(false);
    expect(isMusic({ kind: 'audio', name: 'clip.mp3', music: false })).toBe(false);
    expect(mediaKind({ kind: 'file', name: 'song.MP3' })).toBe('audio');
    expect(messagePreview({ text: '', attachment: { kind: 'audio', name: 'Track.mp3' } })).toBe('Track.mp3');
  });
});

it('keeps quiet starts and loud endings across an entire recording', () => {
  const values = Array(6400).fill(0);
  values[0] = .2;
  values[6399] = .4;
  const bars = voiceBars(voiceBars(values, 100));
  expect(bars).toHaveLength(32);
  expect(bars[0]).toBe(.5);
  expect(bars[31]).toBe(1);
  expect(voiceBars([NaN, Infinity, {}, '1'])).toEqual([0, 0, 0, 0]);
});
