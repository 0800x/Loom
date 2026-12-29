import { useState } from 'react';
import { chatThemes, papers, restoreAppearance, type ThemeMode } from '../../../../src/lib/theme';
import styles from './ChatThemesPicker.module.scss';
import pattern from '../../../../src/assets/pattern.svg';

// Web A theme tiles with local presets in place of Telegram's theme RPC.
export function ChatThemesPicker({ mode }: { mode: ThemeMode }) {
  const [selected, select] = useState(localStorage.getItem('loom.accent') || 'Classic');
  const dark = mode === 'dark';
  return (
    <div className={styles.root} aria-label="Chat themes">
      {chatThemes.map(([name, emoji, light, night, paper]) => (
        <button
          key={name}
          title={name}
          aria-label={name}
          aria-pressed={name === selected}
          className={styles.tile + (name === selected ? ' ' + styles.selected : '')}
          onClick={() => {
            select(name);
            localStorage.setItem('loom.accent', name);
            if (paper < 0) localStorage.removeItem('loom.paper');
            else localStorage.setItem('loom.paper', String(paper));
            restoreAppearance();
          }}
        >
          <span
            className={styles.preview}
            style={{ background: papers[paper] || (dark ? '#030304' : papers[0]) }}
          >
            <span className={styles.pattern} style={{ backgroundImage: 'url(' + pattern + ')' }} />
            <span
              className={styles.bubble + ' ' + styles.bubbleOut}
              style={{ background: dark ? night : light }}
            />
            <span
              className={styles.bubble + ' ' + styles.bubbleIn}
              style={{ background: 'var(--color-background)' }}
            />
            <span className={styles.emoji}>{emoji}</span>
          </span>
        </button>
      ))}
    </div>
  );
}
