/** @jsxImportSource ./lib/teact */
import { livePeaks } from './util/voiceRecording/liveWaveformRenderer';
import ColumnResize from './components/middle/ColumnResize';
import DrawPanel from './components/ui/mediaEditor/panels/DrawPanel';
import TextFormatter from './components/ui/textInput/TextFormatter';
import VoiceLevelBars from './components/middle/composer/VoiceLevelBars';
import Switcher from './components/ui/Switcher';
import RangeSlider from './components/ui/RangeSlider';
import TeactDOM from './lib/teact/teact-dom';
import ChatFolderTabList from './components/left/main/ChatFolderTabList';
import TabList from './components/ui/TabList';
import ChatList from './components/left/main/ChatList';
import type { View } from './model';
import './loom.scss';

// Only display data and callbacks cross the renderer boundary. No Telegram API, worker or storage.
export function render(host: HTMLElement, view?: View) {
  if (!view) return TeactDOM.render(undefined, host);
  if (view.kind === 'resize') {
    const column = host.closest('#Main')?.querySelector<HTMLElement>('#LeftColumn');
    if (column) TeactDOM.render(<ColumnResize column={column} />, host);
    return;
  }
  if (view.kind === 'draw') return TeactDOM.render(<DrawPanel {...view} />, host);
  if (view.kind === 'formatter') return TeactDOM.render(<TextFormatter apply={view.apply} />, host);
  if (view.kind === 'levels')
    return TeactDOM.render(
      <VoiceLevelBars isActive subscribeToPeaks={(listener) => monitor(view.stream, listener)} />,
      host,
    );
  if (view.kind === 'switch') return TeactDOM.render(<Switcher {...view} />, host);
  if (view.kind === 'slider') return TeactDOM.render(<RangeSlider {...view} />, host);
  if (view.kind === 'chats') return TeactDOM.render(<ChatList {...view} />, host);
  const props = {
    tabs: view.labels.map((title, i) => ({
      id: title,
      title,
      badgeCount: view.counts?.[i],
      isBadgeActive: true,
    })),
    activeTab: view.index,
    onSwitchTab: view.select,
  };
  TeactDOM.render(
    view.kind === 'folders' ? (
      <ChatFolderTabList {...props} />
    ) : (
      <TabList {...props} withKeyboardNavigation />
    ),
    host,
  );
}

// Observe the existing recording locally. Never connect the mic to audio output.
function monitor(stream: MediaStream, listener: (peak: number) => void) {
  if (
    !window.AudioContext ||
    document.body.classList.contains('no-page-transitions') ||
    matchMedia('(prefers-reduced-motion: reduce)').matches
  )
    return () => {};
  const context = new AudioContext();
  const analyser = context.createAnalyser();
  analyser.fftSize = 1024;
  const source = context.createMediaStreamSource(stream);
  source.connect(analyser);
  const samples = new Float32Array(analyser.fftSize);
  const timer = window.setInterval(() => {
    analyser.getFloatTimeDomainData(samples);
    let peak = 0;
    for (const v of samples) peak = Math.max(peak, Math.abs(v));
    listener(peak);
    livePeaks.get(stream)?.(peak);
  }, 50);
  return () => {
    clearInterval(timer);
    source.disconnect();
    void context.close();
  };
}
