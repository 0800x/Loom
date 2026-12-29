import { it, expect } from 'vitest';
import { inspectMedia, recording, recordingDuration, isVideoNote } from '../src/lib/loom/media';

it.each(['video/webm', 'video/mp4'])('preserves %s video note identity only on recordings', async type => {
  const file = new File(['clip'], 'Video.webm', { type });
  expect(isVideoNote(file)).toBe(false);
  expect((await inspectMedia(file)).kind).toBe('video');
  recording(file, 912.7);
  expect(recordingDuration(file)).toBe(913);
  expect(isVideoNote(file)).toBe(true);
  expect(await inspectMedia(file)).toEqual({ mime: type, kind: 'video_note', music: false });
});
it('marks a WebM microphone recording as speech', async () => {
  const file = recording(new File(['voice'], 'Voice.webm', { type: 'audio/webm' }), 500);
  expect((await inspectMedia(file))).toEqual({ mime: 'audio/webm', kind: 'audio', music: false });
  expect(recordingDuration(file)).toBe(500);
});
