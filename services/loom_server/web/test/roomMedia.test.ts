import { expect, test, vi } from 'vitest';
import type { Room } from 'livekit-client';
import { roomMedia } from '../src/lib/loom/roomMedia';

function fixture() {
  const host = { append: vi.fn() };
  function publication(source: string, encrypted = true) {
    const element = { dataset: {} as Record<string, string>, parentElement: host, muted: false,
      playsInline: false, remove: vi.fn(), setAttribute: vi.fn() };
    return {
      element, source, isEncrypted: encrypted, isSubscribed: true, isMuted: false,
      track: { kind: source === 'microphone' ? 'audio' : 'video',
        attach: vi.fn(() => element), detach: vi.fn() },
    };
  }
  const camera = publication('camera'), mic = publication('microphone');
  const audio = publication('microphone'), screen = publication('screen_share');
  const plain = publication('camera', false);
  const remoteParticipants = [{ trackPublications: [audio, screen, plain] }];
  const room = { localParticipant: { trackPublications: [camera, mic] }, remoteParticipants };
  const tracks = roomMedia(host as unknown as HTMLElement);
  return { host, camera, mic, audio, screen, plain, remoteParticipants, tracks,
    sync: () => tracks.sync(room as unknown as Room) };
}

test('mounts a muted self preview, remote sound and encrypted share without echo or duplicates', () => {
  const { sync, host, camera, mic, audio, screen, plain } = fixture();
  sync();
  sync();
  expect(host.append).toHaveBeenCalledTimes(3);
  expect(camera.element.dataset.source).toBe('self');
  expect(camera.element.muted).toBe(true);
  expect(screen.element.playsInline).toBe(true);
  expect(screen.element.dataset.source).toBe('screen_share');
  expect(audio.element.muted).toBe(false);
  expect(mic.track.attach).not.toHaveBeenCalled();
  expect(plain.track.attach).not.toHaveBeenCalled();
});

test('repairs detached playback and cleans up on camera mute, unsubscribe, exit and leave', () => {
  const { sync, camera, audio, screen, remoteParticipants, tracks } = fixture();
  sync();
  camera.isMuted = true;
  screen.isSubscribed = false;
  audio.element.parentElement = { append: vi.fn() };
  sync();
  expect(camera.track.detach).toHaveBeenCalledWith(camera.element);
  expect(screen.element.remove).toHaveBeenCalledOnce();
  expect(audio.track.attach).toHaveBeenCalledTimes(2);
  camera.isMuted = false;
  remoteParticipants.length = 0;
  sync();
  expect(camera.track.attach).toHaveBeenCalledTimes(2);
  expect(audio.element.remove).toHaveBeenCalledTimes(2);
  tracks.clear();
  tracks.clear();
  expect(camera.element.remove).toHaveBeenCalledTimes(2);
});
