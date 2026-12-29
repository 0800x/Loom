import { observeWindowSize } from "../web-a/util/windowSize";
const stopObserving = observeWindowSize();
if (import.meta.hot) import.meta.hot.dispose(stopObserving);
import {restoreAppearance} from './lib/theme';
import { createRoot } from 'react-dom/client';
import App from './App';
import './styles/icons.scss';
import './assets/fonts/roboto.css';
import './styles/index.scss';

const root = document.getElementById('root');
if (!root) throw new Error('Missing root element');
try{restoreAppearance();}catch{}
createRoot(root).render(<App />);

if (import.meta.env.PROD && 'serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    void navigator.serviceWorker.register('/web/sw.js', {scope:'/web/', updateViaCache:'none'})
      .then(registration => {
        const notify = () => window.dispatchEvent(new Event('loom-update-ready'));
        if (registration.waiting && navigator.serviceWorker.controller) notify();
        const watch = () => {
          const worker = registration.installing;
          if (!worker) return;
          const changed = () => {
            if (worker.state === 'installed' && navigator.serviceWorker.controller) notify();
            if (['installed', 'redundant'].includes(worker.state)) worker.removeEventListener('statechange', changed);
          };
          worker.addEventListener('statechange', changed);
        };
        registration.addEventListener('updatefound', watch);
        watch();
        let checked = Date.now();
        document.addEventListener('visibilitychange', () => {
          if (document.hidden || !navigator.onLine || Date.now() - checked < 3600000) return;
          checked = Date.now();
          void registration.update().catch(() => {});
        });
      }).catch(console.warn);
  });
}
