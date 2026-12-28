import { forwardRef, useState, type ComponentPropsWithoutRef, type ReactNode } from 'react';
import { createPortal } from 'react-dom';

const marks = /(\*\*|__|\+\+|~~|\|\||``|>>|\^\^)([\s\S]+?)\1|\[([^\]\n]+)\]\((https?:\/\/[^\s()]+)\)/g;
const tools = [
  ['>>', 'Quote', '❞'],
  ['||', 'Spoiler', '░'],
  ['**', 'Bold', 'B'],
  ['__', 'Italic', 'I'],
  ['++', 'Underline', 'U'],
  ['~~', 'Strikethrough', 'S'],
  ['``', 'Monospace', 'M'],
  ['^^', 'Code block', '{ }'],
  ['link', 'Link', '↗'],
  ['clear', 'Clear formatting', 'Tx'],
];
function link(value: string) {
  try {
    const u = new URL(value);
    return /^https?:\/\//.test(value) && !u.username && !u.password && !/[\s()]/.test(value);
  } catch {
    return false;
  }
}
function Spoiler({ text }: { text: string }) {
  const [shown, reveal] = useState(false);
  return shown ? (
    <>{text}</>
  ) : (
    <button className="spoiler" aria-label="Reveal spoiler" onClick={() => reveal(true)}>
      ••••••
    </button>
  );
}
export function LinkifiedText({ text }: { text: string }) {
  const out: ReactNode[] = [];
  function plain(s: string) {
    for (const v of s.split(/(https?:\/\/[^\s<>]+)/gi))
      out.push(
        /^https?:\/\//i.test(v) ? (
          <a key={out.length} href={v} target="_blank" rel="noopener noreferrer">
            {v}
          </a>
        ) : (
          v
        ),
      );
  }
  let offset = 0;
  for (const m of text.matchAll(marks)) {
    plain(text.slice(offset, m.index));
    offset = m.index! + m[0].length;
    const key = out.length,
      body = m[2];
    switch (m[1]) {
      case '**':
        out.push(<b key={key}>{body}</b>);
        break;
      case '__':
        out.push(<i key={key}>{body}</i>);
        break;
      case '++':
        out.push(<u key={key}>{body}</u>);
        break;
      case '~~':
        out.push(<s key={key}>{body}</s>);
        break;
      case '||':
        out.push(<Spoiler key={key + body} text={body} />);
        break;
      case '>>':
        out.push(<blockquote key={key}>{body}</blockquote>);
        break;
      case '``':
        out.push(<code key={key}>{body}</code>);
        break;
      case '^^':
        out.push(<pre key={key}>{body}</pre>);
        break;
      default:
        out.push(
          link(m[4]) ? (
            <a key={key} href={m[4]} title={m[4]} target="_blank" rel="noopener noreferrer">
              {m[3]}
            </a>
          ) : (
            m[0]
          ),
        );
    }
  }
  plain(text.slice(offset));
  return (
    <div dir="auto" className="bubble-text">
      {out}
    </div>
  );
}
type Props = ComponentPropsWithoutRef<'textarea'> & { write: (s: string) => void };
export const FormatInput = forwardRef<HTMLTextAreaElement, Props>(function FormatInput({ write, ...props }, ref) {
  const [el, show] = useState<HTMLTextAreaElement | null>(null);
  function apply(input: HTMLTextAreaElement, mark: string) {
    let { selectionStart: a, selectionEnd: b, value } = input;
    if (a === b) return;
    const clean = value.slice(a, b).replace(marks, (_, m, body, label) => body ?? label);
    const prev = value.slice(Math.max(0, a - 2), a);
    if (prev.length === 2 && tools.slice(0, 8).some((t) => t[0] === prev) && value.slice(b, b + 2) === prev) {
      a -= 2;
      b += 2;
      if (mark === prev) mark = 'clear';
    }
    let result = mark === 'clear' ? clean : mark + clean + mark;
    if (mark === 'link') {
      const address = window.prompt('Link URL', 'https://')?.trim();
      if (!address) return;
      if (!link(address)) {
        window.alert('Enter a valid HTTP or HTTPS address.');
        return;
      }
      result = '[' + clean + '](' + address + ')';
    }
    write(value.slice(0, a) + result + value.slice(b));
    show(null);
    requestAnimationFrame(() => {
      if (input.isConnected) {
        input.focus();
        input.setSelectionRange(a + result.length, a + result.length);
      }
    });
  }
  const rect = el?.getBoundingClientRect();
  return (
    <>
      <textarea
        {...props}
        ref={ref}
        onSelect={(e) => {
          const t = e.currentTarget;
          show(t.selectionStart !== t.selectionEnd ? t : null);
        }}
        onBlur={() => show(null)}
        onKeyDown={(e) => {
          const input = e.currentTarget;
          if (e.key === 'Escape') show(null);
          if ((e.metaKey || e.ctrlKey) && input.selectionStart !== input.selectionEnd) {
            const m: Record<string, string> = { b: '**', i: '__', u: '++', k: 'link', m: '``', '\\': 'clear' };
            const cmd = e.shiftKey && e.code === 'KeyS' ? '~~' : m[e.key.toLowerCase()];
            if (cmd) {
              e.preventDefault();
              apply(input, cmd);
              return;
            }
          }
          props.onKeyDown?.(e);
        }}
      />
      {el &&
        rect &&
        createPortal(
          <div
            role="toolbar"
            aria-label="Format text"
            className="format-menu"
            style={{
              left: Math.max(8, Math.min(window.innerWidth - 400, rect.left)),
              top: Math.max(6, rect.top - 58),
            }}
            onMouseDown={(e) => e.preventDefault()}
          >
            {tools.map(([mark, name, glyph]) => (
              <button type="button" key={name} title={name} aria-label={name} onClick={() => apply(el, mark)}>
                {glyph}
              </button>
            ))}
          </div>,
          document.body,
        )}
    </>
  );
});
