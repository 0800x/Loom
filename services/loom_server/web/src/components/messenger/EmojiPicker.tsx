import { EmojiCategoryPill } from '../../../web-a/components/middle/composer/EmojiCategoryPill';
import { isGif, loadFile, attachmentIdFromMedia } from './MediaAttachment';
import { savedGifs, type SavedGif } from '../../lib/loom/savedGifs';
import { Icon } from '../ui/Icon';
import styles from '../../../web-a/components/middle/composer/GifPicker.module.scss';
import '../../../web-a/components/middle/composer/SymbolMenu.scss';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { useEffect, useRef, useState } from 'react';
function Gif({
  item,
  session,
  choose,
}: {
  item: SavedGif;
  session: LoomSession;
  choose: (files: File[]) => void;
}) {
  const [url, set] = useState('');
  const button = useRef<HTMLButtonElement>(null);
  const [visible, observe] = useState(false);
  useEffect(() => {
    const observer = new IntersectionObserver((items) => observe(items.some((i) => i.isIntersecting)));
    if (button.current) observer.observe(button.current);
    return () => observer.disconnect();
  }, []);
  const file = useRef<File>(undefined);
  const [failed, fail] = useState(false);
  useEffect(() => {
    if (!visible) {
      set('');
      return;
    }
    let mounted = true;
    let src = '';
    void loadFile(session, item.id, item.media, 'animation.gif')
      .then(async (bytes) => {
        if (!/^GIF8[79]a/.test(await bytes.slice(0, 6).text())) throw Error();
        if (!mounted) return;
        file.current = new File([bytes], 'animation.gif', { type: 'image/gif' });
        src = URL.createObjectURL(file.current);
        set(src);
      })
      .catch(() => {
        if (mounted) fail(true);
      });
    return () => {
      mounted = false;
      file.current = undefined;
      if (src) URL.revokeObjectURL(src);
    };
  }, [item.id, session, visible]);
  return (
    <button
      type="button"
      ref={button}
      className={styles.gifButton}
      aria-label="Reuse GIF"
      disabled={!url || failed}
      onClick={() => {
        if (file.current) choose([file.current]);
      }}
    >
      {failed ? (
        'Unavailable'
      ) : url ? (
        <img src={url} alt="GIF" onError={() => fail(true)} />
      ) : (
        <span className="spinner" />
      )}
    </button>
  );
}
const EMOJIS: Array<[string, string]> = [
  ['😀', 'grin happy'],
  ['😃', 'smile happy'],
  ['😄', 'laugh happy'],
  ['😁', 'beam grin'],
  ['😆', 'laugh squint'],
  ['😅', 'sweat smile'],
  ['😂', 'joy laugh tears'],
  ['🤣', 'rofl laugh'],
  ['😊', 'blush happy'],
  ['😇', 'angel halo'],
  ['🙂', 'slightly smile'],
  ['🙃', 'upside down'],
  ['😉', 'wink'],
  ['😌', 'relieved'],
  ['😍', 'heart eyes love'],
  ['🥰', 'smiling hearts'],
  ['😘', 'kiss heart'],
  ['😗', 'kiss'],
  ['😙', 'kissing smile'],
  ['😚', 'kiss closed'],
  ['😋', 'yum tongue'],
  ['😛', 'tongue out'],
  ['😝', 'squint tongue'],
  ['😜', 'wink tongue'],
  ['🤪', 'zany crazy'],
  ['🤨', 'raised eyebrow'],
  ['🧐', 'monocle'],
  ['🤓', 'nerd glasses'],
  ['😎', 'cool sunglasses'],
  ['🤩', 'star struck'],
  ['🥳', 'party celebrate'],
  ['😏', 'smirk'],
  ['😒', 'unamused'],
  ['😞', 'disappointed'],
  ['😔', 'pensive sad'],
  ['😟', 'worried'],
  ['😕', 'confused'],
  ['🙁', 'frown'],
  ['☹️', 'frowning'],
  ['😣', 'persevere'],
  ['😖', 'confounded'],
  ['😫', 'tired'],
  ['😩', 'weary'],
  ['🥺', 'pleading puppy'],
  ['😢', 'cry tear'],
  ['😭', 'sob crying'],
  ['😤', 'triumph steam'],
  ['😠', 'angry'],
  ['😡', 'rage pouting'],
  ['🤬', 'cursing'],
  ['🤯', 'mind blown exploding'],
  ['😳', 'flushed embarrassed'],
  ['🥵', 'hot'],
  ['🥶', 'cold'],
  ['😱', 'scream fear'],
  ['😨', 'fearful'],
  ['😰', 'anxious sweat'],
  ['😥', 'sad relieved'],
  ['😓', 'downcast sweat'],
  ['🤗', 'hug'],
  ['🤔', 'thinking'],
  ['🤭', 'hand over mouth'],
  ['🤫', 'shushing quiet'],
  ['🤥', 'lying pinocchio'],
  ['😶', 'neutral no mouth'],
  ['😐', 'neutral'],
  ['😑', 'expressionless'],
  ['😬', 'grimace'],
  ['🙄', 'eye roll'],
  ['😯', 'hushed'],
  ['😦', 'frowning open mouth'],
  ['😧', 'anguished'],
  ['😮', 'open mouth wow'],
  ['😲', 'astonished shock'],
  ['🥱', 'yawn'],
  ['😴', 'sleeping zzz'],
  ['🤤', 'drooling'],
  ['😪', 'sleepy'],
  ['🤧', 'sneeze'],
  ['🤒', 'sick thermometer'],
  ['👍', 'thumbs up yes good ok'],
  ['👎', 'thumbs down no bad'],
  ['👌', 'ok hand perfect'],
  ['✌️', 'victory peace'],
  ['🤞', 'fingers crossed luck'],
  ['🤙', 'call me shaka'],
  ['👏', 'clap applause'],
  ['🙌', 'raised hands praise'],
  ['🙏', 'pray thanks please'],
  ['💪', 'muscle strong flex'],
  ['🤝', 'handshake deal'],
  ['👋', 'wave hello hi'],
  ['❤️', 'red heart love'],
  ['🧡', 'orange heart'],
  ['💛', 'yellow heart'],
  ['💚', 'green heart loom'],
  ['💙', 'blue heart'],
  ['💜', 'purple heart'],
  ['🖤', 'black heart'],
  ['🤍', 'white heart'],
  ['💔', 'broken heart'],
  ['💯', 'hundred perfect score'],
  ['✨', 'sparkles shiny'],
  ['🔥', 'fire hot lit'],
  ['🎉', 'party tada confetti celebrate'],
  ['🎊', 'confetti ball party'],
  ['🌿', 'herb leaf green loom'],
  ['🌱', 'seedling sprout grow'],
  ['🍀', 'four leaf clover luck'],
  ['☀️', 'sun sunny'],
  ['🌙', 'moon night'],
  ['⭐', 'star favorite'],
  ['🚀', 'rocket launch'],
  ['⚡', 'zap lightning energy'],
  ['🔒', 'lock secure private encrypted'],
  ['🔑', 'key recovery'],
  ['🛡️', 'shield security protect'],
  ['📎', 'paperclip attachment file'],
  ['📷', 'camera photo'],
  ['📝', 'memo write note'],
  ['🐶', 'dog'],
  ['🐱', 'cat'],
  ['🐭', 'mouse'],
  ['🐹', 'hamster'],
  ['🐰', 'rabbit'],
  ['🦊', 'fox'],
  ['🐻', 'bear'],
  ['🐼', 'panda'],
  ['🐨', 'koala'],
  ['🐯', 'tiger'],
  ['🦁', 'lion'],
  ['🐮', 'cow'],
  ['🐸', 'frog'],
  ['🐔', 'chicken'],
  ['🐵', 'monkey'],
  ['🐣', 'chick'],
  ['🍏', 'apple green'],
  ['🍎', 'apple red'],
  ['🍉', 'watermelon'],
  ['🍌', 'banana'],
  ['🍒', 'cherry'],
  ['🍓', 'strawberry'],
  ['🍑', 'peach'],
  ['🍔', 'burger'],
  ['🍕', 'pizza'],
  ['🍟', 'fries'],
  ['🍿', 'popcorn'],
  ['🍫', 'chocolate'],
  ['🥤', 'drink'],
  ['☕', 'coffee'],
  ['⚽', 'football'],
  ['🏀', 'basketball'],
  ['🏈', 'football american'],
  ['🎾', 'tennis'],
  ['🏐', 'volleyball'],
  ['🎱', 'pool'],
  ['🚗', 'car'],
  ['🚕', 'taxi'],
  ['🚲', 'bicycle'],
  ['🚊', 'tram'],
  ['🚁', 'helicopter'],
  ['✈️', 'airplane'],
  ['🛳️', 'ship'],
  ['🇮🇷', 'iran'],
  ['🇩🇪', 'germany'],
  ['🇺🇸', 'usa'],
  ['🇫🇷', 'france'],
  ['🇬🇧', 'united kingdom'],
  ['🇨🇦', 'canada'],
  ['🇦🇺', 'australia'],
];

const categories = [
  { name: 'All emoji', icon: 'smile', start: '😀' },
  { name: 'People', icon: 'thumb-up', start: '👍' },
  { name: 'Hearts', icon: 'heart-outline', start: '❤️' },
  { name: 'Symbols', icon: 'star', start: '💯' },
  { name: 'Animals', icon: 'animals', start: '🐶' },
  { name: 'Food', icon: 'eats', start: '🍏' },
  { name: 'Sports', icon: 'sport', start: '⚽' },
  { name: 'Travel', icon: 'car', start: '🚗' },
  { name: 'Flags', icon: 'flag', start: '🇮🇷' },
].map((c) => ({ ...c, index: EMOJIS.findIndex((e) => e[0] === c.start) }));

export function EmojiPicker({
  session,
  choose,
  onSelect,
  onClose,
  onEnter,
  onLeave,
  trigger,
  messages,
}: {
  session: LoomSession;
  choose: (files: File[]) => void;
  onSelect: (emoji: string) => void;
  onClose: () => void;
  onEnter: () => void;
  onLeave: () => void;
  trigger: React.RefObject<HTMLButtonElement | null>;
  messages?: VisibleMessage[];
}) {
  const [gif, show] = useState(false);
  const [saved, update] = useState<SavedGif[]>([]);
  const [query, setQuery] = useState('');
  const [category, select] = useState(0);
  const ref = useRef<HTMLDivElement>(null);
  const key = 'emojiRecent:' + session.vault?.accountId;
  const [recent, recently] = useState<string[]>([]);
  useEffect(() => {
    let alive = true;
    void session.store
      .kvGet<string[]>(key)
      .then((v) => {
        if (alive && v) recently(v);
      })
      .catch(() => {});
    if (gif)
      void savedGifs(session)
        .then((gifs) => {
          if (alive) update(gifs);
        })
        .catch(() => session.setError('Saved GIFs unavailable'));
    return () => {
      alive = false;
    };
  }, [session, gif, key]);
  useEffect(() => {
    const down = (e: PointerEvent) => {
      if (!ref.current?.contains(e.target as Node) && !trigger.current?.contains(e.target as Node)) onClose();
    };
    const escape = (e: KeyboardEvent) => {
      if (e.key === 'Escape') onClose();
    };
    document.addEventListener('pointerdown', down);
    document.addEventListener('keydown', escape);
    return () => {
      document.removeEventListener('pointerdown', down);
      document.removeEventListener('keydown', escape);
    };
  }, [onClose, trigger]);
  const gifs = new Map(saved.map((g) => [g.id, g]));
  if (gif)
    for (const m of (messages || session.visibleMessages(session.activeConversationId || ''))
      .filter(isGif)
      .slice(-12)
      .reverse()) {
      const media = m.content.attachment!,
        id = attachmentIdFromMedia(media);
      if (id && !gifs.has(id)) gifs.set(id, { id, media });
    }
  const q = query.toLowerCase().trim();
  const filtered = (
    category && !q ? EMOJIS.slice(categories[category].index, categories[category + 1]?.index) : EMOJIS
  ).filter(([emoji, keywords]) => !q || emoji === q || keywords.includes(q));
  function renderEmoji(emoji: string, label: string) {
    return (
      <button
        type="button"
        key={emoji + label}
        aria-label={'Insert ' + emoji}
        title={label}
        onClick={() => {
          onSelect(emoji);
          const next = [emoji, ...recent.filter((e) => e !== emoji)].slice(0, 8);
          recently(next);
          void session.store.kvSet(key, next).catch(() => {});
        }}
      >
        {emoji}
      </button>
    );
  }
  function renderTabButton(tab: boolean) {
    return (
      <button
        type="button"
        className={'ui-icon-btn Button symbol-tab-button ' + (gif === tab ? 'activated' : '')}
        aria-pressed={gif === tab}
        aria-label={tab ? 'GIF' : 'Emoji'}
        onClick={() => show(tab)}
      >
        <Icon name={tab ? 'gifs' : 'smile'} />
      </button>
    );
  }
  return (
    <div
      ref={ref}
      className="SymbolMenu emoji-popover"
      role="dialog"
      aria-label="Emoji picker"
      onPointerEnter={onEnter}
      onPointerLeave={onLeave}
    >
      {gif ? (
        <>
          <label className="menu-item">
            <Icon name="attach" />
            Choose GIF from device
            <input
              type="file"
              hidden
              accept="image/gif,.gif"
              onChange={async (e) => {
                const file = e.target.files?.[0];
                e.target.value = '';
                if (!file) return;
                if (!/^GIF8[79]a/.test(await file.slice(0, 6).text()))
                  return session.setError('Choose a valid GIF file');
                choose([new File([file], file.name, { type: 'image/gif' })]);
              }}
            />
          </label>
          <div className={'gif-grid ' + styles.root}>
            <div className={styles.grid} style={{ gridColumn: '1/-1' }}>
              {[...gifs.values()].map((item) => (
                <Gif key={item.id} item={item} session={session} choose={choose} />
              ))}
              {!gifs.size && (
                <div className={styles.pickerDisabled}>Use Add to GIFs on an animation to keep it here.</div>
              )}
            </div>
          </div>
        </>
      ) : (
        <>
          <EmojiCategoryPill
            categories={categories}
            activeCategoryIndex={category}
            onCategorySelect={(i) => {
              setQuery('');
              select(i);
            }}
          />
          <div className="emoji-search">
            <input
              type="search"
              placeholder="Search Emoji"
              value={query}
              aria-label="Search emoji"
              onChange={(e) => setQuery(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') e.preventDefault();
              }}
            />
          </div>
          <div className="emoji-grid" key={category}>
            {!category && !q && !!recent.length && (
              <>
                <div className="emoji-heading">Recently Used</div>
                {recent.map((e) => renderEmoji(e, 'Recent'))}
              </>
            )}
            {!q && (
              <div className="emoji-heading">{category ? categories[category].name : 'Emoji & People'}</div>
            )}
            {filtered.map(([emoji, label]) => renderEmoji(emoji, label))}
            {!filtered.length && <div className="emoji-heading">No matching emoji</div>}
          </div>
        </>
      )}
      <div className="SymbolMenu-footer">
        {renderTabButton(false)}
        {renderTabButton(true)}
        <button
          type="button"
          className="ui-icon-btn Button symbol-delete-button"
          aria-label="Close picker"
          onClick={onClose}
        >
          <Icon name="close" />
        </button>
      </div>
    </div>
  );
}
