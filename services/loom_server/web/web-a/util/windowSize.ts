// Adapted from Telegram Web A src/util/windowSize.ts. Use VisualViewport
// on Android too. The fixed root tracks the origin separately from height.
export function updateSizes() {
  const viewport = window.visualViewport;
  if (viewport && Math.abs(viewport.scale - 1) > 0.01) return;
  const height = viewport?.height ?? window.innerHeight;
  const vh = height * 0.01;
  document.documentElement.style.setProperty('--vh', `${vh}px`);
  document.documentElement.style.setProperty('--visual-top', `${viewport?.offsetTop ?? 0}px`);
  return { width: window.innerWidth, height };
}
export function observeWindowSize() {
  let frame = 0;
  const handleResize = () => {
    if (!frame) frame = requestAnimationFrame(() => { frame = 0; updateSizes(); });
  };
  updateSizes();
  const controller = new AbortController();
  const options = { signal: controller.signal, passive: true };
  window.addEventListener('orientationchange', handleResize, options);
  window.addEventListener('resize', handleResize, options);
  window.visualViewport?.addEventListener('resize', handleResize, options);
  window.visualViewport?.addEventListener('scroll', handleResize, options);
  return () => { controller.abort(); cancelAnimationFrame(frame); };
}
