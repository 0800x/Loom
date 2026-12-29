import { afterEach, expect, it, vi } from 'vitest';
import {
  buildMediaMetadata, clearMediaSession, registerMediaSession, setPlaybackState, setPositionState,
} from '../web-a/util/mediaSession';

afterEach(() => vi.unstubAllGlobals());

it('skips unavailable browser media APIs', () => {
  vi.stubGlobal('window', { navigator: {} });
  expect(buildMediaMetadata({ title: 'Voice message' })).toBeUndefined();
  setPlaybackState('playing');
  setPositionState({ duration: 8, position: 2 });
  clearMediaSession();
});

it('tolerates unsupported actions, bounds the progress and clears OS controls', () => {
  const handlers = new Map<string, (() => void) | null>();
  const mediaSession = {
    metadata: null, playbackState: 'none',
    setPositionState: vi.fn(),
    setActionHandler(action: string, handler: (() => void) | null) {
      if (action === 'seekbackward') throw new Error('Unsupported action');
      handlers.set(action, handler);
    },
  };
  vi.stubGlobal('window', { navigator: { mediaSession } });
  const metadata = { title: 'Music' } as MediaMetadata;
  const nexttrack = vi.fn();
  registerMediaSession(metadata, { nexttrack });
  setPlaybackState('playing');
  expect(mediaSession.playbackState).toBe('playing');
  expect(mediaSession.metadata).toBe(metadata);
  handlers.get('nexttrack')?.();
  expect(nexttrack).toHaveBeenCalledOnce();
  setPositionState({ duration: 8, position: 9 });
  expect(mediaSession.setPositionState).toHaveBeenCalledWith({ duration: 8, position: 8 });
  clearMediaSession();
  expect(mediaSession.playbackState).toBe('none');
  expect(mediaSession.metadata).toBeNull();
  expect([...handlers.values()].every((handler) => handler === null)).toBe(true);
  expect(mediaSession.setPositionState).toHaveBeenLastCalledWith();
});
