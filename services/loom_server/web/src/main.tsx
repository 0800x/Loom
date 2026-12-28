import { createRoot } from 'react-dom/client';
import App from './App';
import './styles/icons.scss';
import './assets/fonts/roboto.css';
import './styles/index.scss';

const root = document.getElementById('root');
if (!root) throw new Error('Missing root element');
createRoot(root).render(<App />);
