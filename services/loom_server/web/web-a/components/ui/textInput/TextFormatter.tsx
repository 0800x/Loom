/** @jsxImportSource ../../../lib/teact */
// Web A's three formatting groups, adapted to the inline marks carried in Loom messages.
import styles from './TextFormatter.module.scss';

function FormatButton({
  ariaLabel,
  iconName,
  onClick,
}: {
  ariaLabel: string;
  iconName: string;
  onClick: () => void;
}) {
  return (
    <button
      className="Button"
      type="button"
      aria-label={ariaLabel}
      title={ariaLabel}
      data-testid={'format-' + iconName}
      onClick={onClick}
    >
      <span className={'icon icon-' + iconName} aria-hidden />
    </button>
  );
}

export default function TextFormatter({ apply }: { apply: (mark: string) => void }) {
  return (
    <div className={styles.root}>
      <div className={styles.buttons + ' no-scrollbar'}>
        <FormatButton ariaLabel="Quote" iconName="blockquote" onClick={() => apply('>>')} />
        <FormatButton ariaLabel="Spoiler" iconName="spoiler-text" onClick={() => apply('||')} />
        <div className={styles.divider} />
        <FormatButton ariaLabel="Bold" iconName="bold" onClick={() => apply('**')} />
        <FormatButton ariaLabel="Italic" iconName="italic" onClick={() => apply('__')} />
        <FormatButton ariaLabel="Underline" iconName="underlined" onClick={() => apply('++')} />
        <FormatButton ariaLabel="Strikethrough" iconName="strikethrough" onClick={() => apply('~~')} />
        <FormatButton ariaLabel="Monospace" iconName="monospace" onClick={() => apply('``')} />
        <div className={styles.divider} />
        <FormatButton ariaLabel="Code block" iconName="code" onClick={() => apply('^^')} />
        <FormatButton ariaLabel="Link" iconName="link" onClick={() => apply('link')} />
        <div className={styles.divider} />
        <FormatButton
          ariaLabel="Clear formatting"
          iconName="clear-formatting"
          onClick={() => apply('clear')}
        />
      </div>
    </div>
  );
}
