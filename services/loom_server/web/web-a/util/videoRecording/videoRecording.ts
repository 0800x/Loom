// Adapted from Ajaxy/telegram-tt@5ccf8da (GPL-3.0-or-later). See UPSTREAM-NOTICE.md.
const ROUND_VIDEO_RECORDING_SIZE = 480;
const CANVAS_RADIUS = ROUND_VIDEO_RECORDING_SIZE / 2;
const CIRCLE_RADIUS = CANVAS_RADIUS;
const FPS = 30;
const VIDEO_CONSTRAINTS: MediaTrackConstraints = {
  facingMode: 'user',
  width: { ideal: 720 },
  height: { ideal: 720 },
  frameRate: { ideal: FPS },
};


export async function videoStream(previewStream: MediaStream, signal: AbortSignal, onInterrupted: () => void) {
  let videoEl = document.createElement('video');
  let facing = previewStream.getVideoTracks()[0].getSettings().facingMode || 'user';
  videoEl.srcObject = previewStream;
  videoEl.muted = true;
  videoEl.playsInline = true;

  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = ROUND_VIDEO_RECORDING_SIZE;
  const ctx = canvas.getContext('2d')!;
  const canvasStream = canvas.captureStream(FPS);
  canvasStream.addTrack(previewStream.getAudioTracks()[0]);
  let rafId = 0;
  signal.addEventListener('abort', () => {
    cancelAnimationFrame(rafId);
    canvasStream.getTracks().forEach(track => track.stop());
    videoEl.pause();
    videoEl.srcObject = null;
  }, { once: true });
  await videoEl.play();
  signal.throwIfAborted();
  drawFrame();
  return { stream: canvasStream, switchCamera };

  // MediaRecorder stops when tracks are added or removed. Swap the canvas input
  // only once the new camera is playing, retaining the mic and capture clock.
  async function switchCamera() {
    signal.throwIfAborted();
    const next = facing === 'environment' ? 'user' : 'environment';
    const candidate = await navigator.mediaDevices.getUserMedia({
      audio: false, video: { ...VIDEO_CONSTRAINTS, facingMode: { exact: next } },
    });
    const target = document.createElement('video');
    const discard = () => {
      candidate.getTracks().forEach(t => t.stop());
      target.pause();
      target.srcObject = null;
    };
    signal.addEventListener('abort', discard, { once: true });
    try {
      signal.throwIfAborted();
      target.muted = true;
      target.playsInline = true;
      target.srcObject = candidate;
      await target.play();
      signal.throwIfAborted();
      const track = candidate.getVideoTracks()[0];
      if (!track || track.readyState !== 'live') throw new Error('Camera unavailable');
      track.addEventListener('ended', onInterrupted, { signal });
      const old = previewStream.getVideoTracks()[0];
      previewStream.removeTrack(old);
      previewStream.addTrack(track);
      videoEl.pause();
      videoEl.srcObject = null;
      videoEl = target;
      facing = track.getSettings().facingMode || next;
      old.stop();
    } catch (error) {
      discard();
      throw error;
    } finally {
      signal.removeEventListener('abort', discard);
    }
  }

  function drawFrame() {
    if (signal.aborted) return;
    const sourceWidth = videoEl.videoWidth;
    const sourceHeight = videoEl.videoHeight;
    if (sourceWidth && sourceHeight) {
      const side = Math.min(sourceWidth, sourceHeight);
      const offsetX = (sourceWidth - side) / 2;
      const offsetY = (sourceHeight - side) / 2;


      // Opaque corners keep the area outside the sender's preview private.
      ctx.fillStyle = '#000';
      ctx.fillRect(0, 0, ROUND_VIDEO_RECORDING_SIZE, ROUND_VIDEO_RECORDING_SIZE);
      ctx.save();
      ctx.beginPath();
      ctx.arc(CANVAS_RADIUS, CANVAS_RADIUS, CIRCLE_RADIUS, 0, Math.PI * 2);
      ctx.clip();
      if (facing !== 'environment') {
        ctx.translate(ROUND_VIDEO_RECORDING_SIZE, 0);
        ctx.scale(-1, 1);
      }
      ctx.drawImage(
        videoEl, offsetX, offsetY, side, side, 0, 0, ROUND_VIDEO_RECORDING_SIZE, ROUND_VIDEO_RECORDING_SIZE,
      );
      ctx.restore();
    }


    rafId = requestAnimationFrame(drawFrame);
  }
}
export { VIDEO_CONSTRAINTS };
