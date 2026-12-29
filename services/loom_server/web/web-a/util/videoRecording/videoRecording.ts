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


export async function videoStream(previewStream: MediaStream, signal: AbortSignal) {
  const videoEl = document.createElement('video');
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
  return canvasStream;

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
      if (previewStream.getVideoTracks()[0].getSettings().facingMode !== 'environment') {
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
