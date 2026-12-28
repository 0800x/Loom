import { useEffect, useRef, useState } from 'react';

const EMOJIS: Array<[string, string]> = [
  ['😀', 'grin happy'], ['😃', 'smile happy'], ['😄', 'laugh happy'], ['😁', 'beam grin'], ['😆', 'laugh squint'], ['😅', 'sweat smile'], ['😂', 'joy laugh tears'], ['🤣', 'rofl laugh'],
  ['😊', 'blush happy'], ['😇', 'angel halo'], ['🙂', 'slightly smile'], ['🙃', 'upside down'], ['😉', 'wink'], ['😌', 'relieved'], ['😍', 'heart eyes love'], ['🥰', 'smiling hearts'],
  ['😘', 'kiss heart'], ['😗', 'kiss'], ['😙', 'kissing smile'], ['😚', 'kiss closed'], ['😋', 'yum tongue'], ['😛', 'tongue out'], ['😝', 'squint tongue'], ['😜', 'wink tongue'],
  ['🤪', 'zany crazy'], ['🤨', 'raised eyebrow'], ['🧐', 'monocle'], ['🤓', 'nerd glasses'], ['😎', 'cool sunglasses'], ['🤩', 'star struck'], ['🥳', 'party celebrate'], ['😏', 'smirk'],
  ['😒', 'unamused'], ['😞', 'disappointed'], ['😔', 'pensive sad'], ['😟', 'worried'], ['😕', 'confused'], ['🙁', 'frown'], ['☹️', 'frowning'], ['😣', 'persevere'],
  ['😖', 'confounded'], ['😫', 'tired'], ['😩', 'weary'], ['🥺', 'pleading puppy'], ['😢', 'cry tear'], ['😭', 'sob crying'], ['😤', 'triumph steam'], ['😠', 'angry'],
  ['😡', 'rage pouting'], ['🤬', 'cursing'], ['🤯', 'mind blown exploding'], ['😳', 'flushed embarrassed'], ['🥵', 'hot'], ['🥶', 'cold'], ['😱', 'scream fear'], ['😨', 'fearful'],
  ['😰', 'anxious sweat'], ['😥', 'sad relieved'], ['😓', 'downcast sweat'], ['🤗', 'hug'], ['🤔', 'thinking'], ['🤭', 'hand over mouth'], ['🤫', 'shushing quiet'], ['🤥', 'lying pinocchio'],
  ['😶', 'neutral no mouth'], ['😐', 'neutral'], ['😑', 'expressionless'], ['😬', 'grimace'], ['🙄', 'eye roll'], ['😯', 'hushed'], ['😦', 'frowning open mouth'], ['😧', 'anguished'],
  ['😮', 'open mouth wow'], ['😲', 'astonished shock'], ['🥱', 'yawn'], ['😴', 'sleeping zzz'], ['🤤', 'drooling'], ['😪', 'sleepy'], ['🤧', 'sneeze'], ['🤒', 'sick thermometer'],
  ['👍', 'thumbs up yes good ok'], ['👎', 'thumbs down no bad'], ['👌', 'ok hand perfect'], ['✌️', 'victory peace'], ['🤞', 'fingers crossed luck'], ['🤙', 'call me shaka'], ['👏', 'clap applause'], ['🙌', 'raised hands praise'],
  ['🙏', 'pray thanks please'], ['💪', 'muscle strong flex'], ['🤝', 'handshake deal'], ['👋', 'wave hello hi'], ['❤️', 'red heart love'], ['🧡', 'orange heart'], ['💛', 'yellow heart'], ['💚', 'green heart loom'],
  ['💙', 'blue heart'], ['💜', 'purple heart'], ['🖤', 'black heart'], ['🤍', 'white heart'], ['💔', 'broken heart'], ['💯', 'hundred perfect score'], ['✨', 'sparkles shiny'], ['🔥', 'fire hot lit'],
  ['🎉', 'party tada confetti celebrate'], ['🎊', 'confetti ball party'], ['🌿', 'herb leaf green loom'], ['🌱', 'seedling sprout grow'], ['🍀', 'four leaf clover luck'], ['☀️', 'sun sunny'], ['🌙', 'moon night'], ['⭐', 'star favorite'],
  ['🚀', 'rocket launch'], ['⚡', 'zap lightning energy'], ['🔒', 'lock secure private encrypted'], ['🔑', 'key recovery'], ['🛡️', 'shield security protect'], ['📎', 'paperclip attachment file'], ['📷', 'camera photo'], ['📝', 'memo write note'],
];

export function EmojiPicker({ onSelect, onClose }: { onSelect: (emoji: string) => void; onClose: () => void }) {
  const [query, setQuery] = useState('');
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const onDown = (e: MouseEvent) => { if (ref.current && !ref.current.contains(e.target as Node)) onClose(); };
    const onKey = (e: KeyboardEvent) => { if (e.key === 'Escape') onClose(); };
    document.addEventListener('mousedown', onDown);
    document.addEventListener('keydown', onKey);
    return () => { document.removeEventListener('mousedown', onDown); document.removeEventListener('keydown', onKey); };
  }, [onClose]);

  const filtered = EMOJIS.filter(([emoji, keywords]) => {
    const q = query.trim().toLowerCase();
    return !q || emoji === q || keywords.includes(q);
  });

  return (
    <div className="emoji-popover" ref={ref} role="dialog" aria-label="Emoji picker">
      <div className="emoji-search">
        <input placeholder="Search emoji" value={query} onChange={(e) => setQuery(e.target.value)} aria-label="Search emoji" autoFocus />
      </div>
      {filtered.length ? (
        <div className="emoji-grid">
          {filtered.map(([emoji, keywords]) => (
            <button type="button" key={emoji + keywords} title={keywords} aria-label={`Insert ${emoji}`} onClick={() => { onSelect(emoji); }}>{emoji}</button>
          ))}
        </div>
      ) : <div className="emoji-empty">No matching emoji</div>}
    </div>
  );
}
