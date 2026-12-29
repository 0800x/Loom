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
    void navigator.serviceWorker.register('/web/sw.js',{scope:'/web/',updateViaCache:'none'}).catch(console.warn);
  });
}
