import { expect, test, vi } from 'vitest';
import type { Room } from 'livekit-client';
import { videoRecovery, publishCapture, stopInput, publishDisplay, mediaPolicy, reconcileSubscriptions, roomMedia } from '../src/lib/loom/roomMedia';

function fixture() {
  const host = { append: vi.fn(), ownerDocument: { createElement: vi.fn() } };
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
  host.ownerDocument.createElement.mockReturnValueOnce(camera.element)
    .mockReturnValueOnce(screen.element).mockReturnValueOnce(camera.element);
  const plain = publication('camera', false);
  const remoteParticipants = [{ trackPublications: [audio, screen, plain] }];
  const room = { localParticipant: { trackPublications: [camera, mic] }, remoteParticipants };
  const tracks = roomMedia(host as unknown as HTMLElement);
  return { host, camera, mic, audio, screen, plain, remoteParticipants, tracks,
    sync: () => tracks.sync(room as unknown as Room, (_, pub) => pub.isEncrypted) };
}

test('mounts a muted self preview, remote sound and encrypted share without echo or duplicates', () => {
  const { sync, host, camera, mic, audio, screen, plain } = fixture();
  sync();
  sync();
  expect(host.append).toHaveBeenCalledTimes(3);
  expect(host.ownerDocument.createElement).toHaveBeenCalledTimes(2);
  expect(camera.track.attach).toHaveBeenCalledWith(camera.element);
  expect(host.append.mock.invocationCallOrder[0]).toBeLessThan(camera.track.attach.mock.invocationCallOrder[0]);
  expect(host.append.mock.invocationCallOrder[2]).toBeLessThan(screen.track.attach.mock.invocationCallOrder[0]);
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
  audio.element.parentElement = { ...audio.element.parentElement, append: vi.fn() };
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

test('checks current admission, source, SDK grant, cipher and codec at subscribe and playback', () => {
  const { audio, tracks } = fixture();
  const pub = Object.assign(audio, {
    trackInfo: { encryption: 1 }, mimeType: 'audio/opus', isDesired: false,
    setSubscribed: vi.fn((on: boolean) => { pub.isDesired = on; }),
  });
  const peer = { id: 'peer', state: 'connected', subscribe: true, microphone: true, camera: true };
  const self = { ...peer, id: 'self' };
  const localParticipant = { permissions: { canSubscribe: true }, trackPublications: [] };
  const state = { isE2EEEnabled: true, localParticipant,
    remoteParticipants: [{ identity: peer.id, trackPublications: [pub] }] };
  const room = state as unknown as Room;
  const refresh = () => {
    const allow = mediaPolicy(room, [peer, self], self.id);
    reconcileSubscriptions(room, allow);
    tracks.sync(room, allow);
  };
  refresh();
  expect(pub.setSubscribed).toHaveBeenLastCalledWith(true);
  expect(pub.track.attach).toHaveBeenCalledOnce();
  peer.microphone = false;
  refresh();
  expect(pub.setSubscribed).toHaveBeenLastCalledWith(false);
  expect(pub.track.detach).toHaveBeenCalledOnce();
  peer.microphone = true;
  for (const [object, field, invalid] of [
    [self, 'subscribe', false], [peer, 'state', 'joining'], [state, 'isE2EEEnabled', false],
    [localParticipant.permissions, 'canSubscribe', false], [pub, 'mimeType', 'audio/unknown'],
    [pub.trackInfo, 'encryption', 2], [pub, 'source', 'screen_share_audio'],
  ] as const) {
    const original = Reflect.get(object, field);
    Reflect.set(object, field, invalid);
    refresh();
    expect(pub.isDesired).toBe(false);
    expect(pub.track.attach).toHaveBeenCalledOnce();
    Reflect.set(object, field, original);
  }
  refresh();
  expect(pub.track.attach).toHaveBeenCalledTimes(2);
});

test('muting a remote display removes the last visible frame without interrupting audio', () => {
  const { screen, sync, audio } = fixture();
  sync();
  screen.isMuted = true;
  sync();
  expect(screen.element.remove).toHaveBeenCalledOnce();
  expect(audio.track.detach).not.toHaveBeenCalled();
});

test.each(['leave', 'encryption', 'disconnect', 'publishing', 'failure', 'success'])(
  'screen chooser lifecycle %s', async mode => {
    const controller = new AbortController();
    const video = { kind: 'video', source: 'screen_share', stop: vi.fn() };
    const audio = { kind: 'audio', source: 'screen_share_audio', stop: vi.fn() };
    const localParticipant = {
      createScreenTracks: vi.fn(async () => [video, audio]),
      publishTrack: vi.fn(async () => {
        if (mode === 'publishing') controller.abort();
        if (mode === 'failure') throw Error('publish failed');
      }),
      unpublishTrack: vi.fn(),
    };
    const state = { localParticipant, state: 'connected', isE2EEEnabled: true };
    const result = publishDisplay(state as unknown as Room, controller.signal);
    if (mode === 'leave') controller.abort();
    if (mode === 'disconnect') state.state = 'disconnected';
    if (mode === 'encryption') state.isE2EEEnabled = false;
    if (mode === 'failure') await expect(result).rejects.toThrow('publish failed');
    else await result;
    expect(localParticipant.createScreenTracks).toHaveBeenCalledWith({ audio: false });
    expect(audio.stop).toHaveBeenCalledOnce();
    expect(video.stop).toHaveBeenCalledTimes(mode === 'success' ? 0 : 1);
    expect(localParticipant.publishTrack).toHaveBeenCalledTimes(
      ['publishing', 'failure', 'success'].includes(mode) ? 1 : 0);
    expect(localParticipant.unpublishTrack).toHaveBeenCalledTimes(mode === 'publishing' ? 1 : 0);
  });

test('bounds transport recovery across replacement receivers and respects intentional pause', () => {
  const recover = videoRecovery();
  const stream = { readyState: 'live', muted: true };
  const pub = { isSubscribed: true, isEnabled: true, isMuted: false,
    track: { kind: 'video', mediaStreamTrack: stream } };
  const check = (now: number, visible = true) => recover(pub as unknown as Parameters<typeof recover>[0], now, visible);
  expect(check(0)).toBe(false);
  expect(check(3499)).toBe(false);
  expect(check(5000)).toBe(true);
  pub.isSubscribed = false;
  expect(check(7500)).toBe(false);
  pub.isSubscribed = true;
  pub.track = {kind: 'video', mediaStreamTrack: {...stream}};
  expect(check(10000)).toBe(false);
  expect(check(14499)).toBe(false);
  expect(check(14500)).toBe(true);
  pub.track = {kind: 'video', mediaStreamTrack: stream};
  expect(check(15000)).toBe(false);
  expect(check(21000)).toBe(false);
  stream.muted = false;
  expect(check(27000)).toBe(false);
  stream.muted = true;
  expect(check(28000)).toBe(false);
  expect(check(34000, false)).toBe(false);
  expect(check(35000)).toBe(false);
  pub.isMuted = true;
  expect(check(41000)).toBe(false);
  pub.isMuted = false;
  expect(check(42000)).toBe(false);
  pub.isEnabled = false;
  expect(check(48000)).toBe(false);
  pub.isEnabled = true;
  expect(check(49000)).toBe(false);
  expect(check(65000)).toBe(false);
  expect(check(70000)).toBe(true);
});

test('revoked publications can never enter video recovery', () => {
  const pub = { isDesired: true, isSubscribed: true, setSubscribed: vi.fn() };
  const room = { remoteParticipants: [{identity:'revoked',trackPublications:[pub]}] };
  const recover = vi.fn(() => true);
  reconcileSubscriptions(room as unknown as Room, () => false, recover);
  expect(recover).not.toHaveBeenCalled();
  expect(pub.setSubscribed).toHaveBeenCalledExactlyOnceWith(false);
});

for (const source of ['microphone', 'camera'] as const) {
  test.each(['leave', 'disconnect', 'encryption', 'pending', 'failure', 'success'])(
    source + ' permission and publication lifecycle %s', async mode => {
      const controller = new AbortController();
      const mic = source === 'microphone';
      const track = { source, kind: mic ? 'audio' : 'video', stop: vi.fn() };
      const extra = { source: 'screen_share', kind: 'video', stop: vi.fn() };
      const localParticipant = {
        createTracks: vi.fn(async () => [extra, track]),
        trackPublications: new Map([['input', { source, track }]]),
        publishTrack: vi.fn(async () => {
          if (mode === 'pending') {
            controller.abort();
            expect(track.stop).toHaveBeenCalledOnce();
          }
          if (mode === 'failure') throw Error('failed');
        }),
        unpublishTrack: vi.fn(),
      };
      const state = { localParticipant, state: 'connected', isE2EEEnabled: true };
      const room = state as unknown as Room;
      const result = publishCapture(room, source, controller.signal);
      if (mode === 'leave') controller.abort();
      if (mode === 'disconnect') state.state = 'disconnected';
      if (mode === 'encryption') state.isE2EEEnabled = false;
      if (mode === 'failure') await expect(result).rejects.toThrow('failed');
      else await result;
      expect(localParticipant.createTracks).toHaveBeenCalledWith({ audio: mic, video: !mic });
      expect(extra.stop).toHaveBeenCalledOnce();
      expect(localParticipant.publishTrack).toHaveBeenCalledTimes(
        ['pending', 'failure', 'success'].includes(mode) ? 1 : 0);
      expect(track.stop).toHaveBeenCalledTimes(mode === 'success' ? 0 : 1);
      if (mode === 'success') {
        controller.abort();
        expect(track.stop).not.toHaveBeenCalled();
        await stopInput(room, source);
        expect(localParticipant.unpublishTrack).toHaveBeenCalledWith(track, true);
      } else if (mode === 'pending') {
        expect(localParticipant.unpublishTrack).toHaveBeenCalledWith(track, false);
      } else expect(localParticipant.unpublishTrack).not.toHaveBeenCalled();
    },
  );
}
