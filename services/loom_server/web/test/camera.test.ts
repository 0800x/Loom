import { afterEach, expect, it, vi } from 'vitest';
import { videoStream } from '../web-a/util/videoRecording/videoRecording';

afterEach(() => vi.unstubAllGlobals());

function setup() {
  const track = (facingMode: string) => ({
    getSettings: () => ({ facingMode }), stop: vi.fn(), addEventListener: vi.fn(), readyState: 'live',
  });
  const front = track('user'), rear = track('environment'), audio = track('');
  const input = {
    video: [front], getVideoTracks() { return this.video; }, getAudioTracks: () => [audio],
    removeTrack() { this.video.pop(); }, addTrack(t: typeof front) { this.video.push(t); },
  };
  const capture = { addTrack: vi.fn(), getTracks: () => [audio] };
  const device = { getTracks: () => [rear], getVideoTracks: () => [rear] };
  const getUserMedia = vi.fn(async () => device);
  vi.stubGlobal('navigator', { mediaDevices: { getUserMedia } });
  vi.stubGlobal('requestAnimationFrame', () => 1);
  vi.stubGlobal('cancelAnimationFrame', vi.fn());
  vi.stubGlobal('document', { createElement: (type: string) => type === 'canvas'
    ? { getContext: () => ({}), captureStream: () => capture }
    : { play: vi.fn(), pause: vi.fn() } });
  const controller = new AbortController();
  const camera = videoStream(input as unknown as MediaStream, controller.signal, vi.fn());
  return { camera, input, front, rear, capture, audio, getUserMedia, controller };
}

it('switches the recording source without touching the canvas output or microphone', async () => {
  const { camera, input, front, rear, capture, audio, getUserMedia } = setup();
  const { switchCamera, stream } = await camera;
  await switchCamera();
  expect(getUserMedia).toHaveBeenCalledWith({ audio: false, video: expect.objectContaining({ facingMode: { exact: 'environment' } }) });
  expect(input.video).toEqual([rear]);
  expect(front.stop).toHaveBeenCalledOnce();
  expect(stream).toBe(capture);
  expect(capture.addTrack).toHaveBeenCalledExactlyOnceWith(audio);
  expect(audio.stop).not.toHaveBeenCalled();
});

it('discards a camera arriving after recording cancellation', async () => {
  const { camera, controller, rear } = setup();
  const pending = (await camera).switchCamera();
  controller.abort();
  await expect(pending).rejects.toThrow();
  expect(rear.stop).toHaveBeenCalledOnce();
});

it('keeps the original source when a second camera is unavailable', async () => {
  const { camera, front, getUserMedia } = setup();
  getUserMedia.mockRejectedValueOnce(new Error('no camera'));
  await expect((await camera).switchCamera()).rejects.toThrow('no camera');
  expect(front.stop).not.toHaveBeenCalled();
});
