import { queueMetadata, albumThumbnail, type MusicTags as Tags, bookmark, shuffledOrder, nextIndex, playNextOrder, withoutTrack, type RepeatMode } from '../../lib/loom/playback';
import PlayerSeekLine from '../../../web-a/components/middle/panes/PlayerSeekLine';
import {
  registerMediaSession, clearMediaSession, buildMediaMetadata, updateMetadata, setPlaybackState, setPositionState,
} from '../../../web-a/util/mediaSession';
import { AudioPlayer } from '../../../web-a/components/middle/panes/AudioPlayer';
import { createContext, useContext, useEffect, useRef, useState, type ReactNode } from 'react';
import { createPortal } from 'react-dom';
import { Icon } from '../ui/Icon';
import { formatBytes } from '../../lib/clipboard';
import type { LoomSession, VisibleMessage } from '../../lib/loom/session';
import { isMusic, mediaKind, voiceBars } from '../../lib/loom/media';
import { attachmentFile } from './MediaAttachment';

type Track = VisibleMessage;
const empty = { title: '', artist: '' };
function info(m: Track): Tags {
  const a = m.content.attachment!;
  if (!isMusic(a)) return { title: 'Voice message', artist: m.senderAddress };
  const name = String(a.name || 'Music').replace(/\.[^.]+$/, '');
  const parts = name.split(' - ');
  return {
    title: parts.length > 1 ? parts.slice(1).join(' - ') : name,
    artist: parts.length > 1 ? parts[0] : m.senderAddress,
  };
}
function key(m?: Track) {
  return m?.conversationId + ':' + m?.clientId;
}
const clock = (time: number) => Math.floor(time / 60) + ':' + String(Math.floor(time % 60)).padStart(2, '0');
type Playback = {
  track?: Track;
  playing: boolean;
  loading: boolean;
  tags: Tags;
  metadata: ReturnType<typeof queueMetadata>;
  time: number;
  duration: number;
  start: (m: Track, q: Track[]) => void;
  toggle: () => void;
  seek: (n: number) => void;
};
const State = createContext<Playback | null>(null);
export const GroupQueue = createContext<Track[]>([]);

export function AudioRow({ message: m, session }: { message: Track; session: LoomSession }) {
  const player = useContext(State)!,
    group = useContext(GroupQueue),
    a = m.content.attachment!,
    music = isMusic(a);
  // Telegram Web A common/helpers/waveform.ts (GPL-3.0), normalized
  // peaks and DOM bars in place of canvas spikes.
  const peaks = music ? [] : voiceBars(a.waveform);
  const active = key(player.track) === key(m),
    tags = active ? player.tags : player.metadata.get(key(m)) ?? info(m);
  const duration = active ? player.duration : Number(a.durationMs || 0) / 1000;
  return (
    <div className="Audio inline">
      <button
        className="play-disc"
        aria-label={active && player.playing ? 'Pause' : music ? 'Play music' : 'Play voice message'}
        onClick={() => {
          if (active) player.toggle();
          else
            player.start(
              m,
              (group.length ? group : session.visibleMessages(m.conversationId)).filter(
                (t) =>
                  t.readable &&
                  t.content.attachment &&
                  mediaKind(t.content.attachment) === 'audio' &&
                  isMusic(t.content.attachment) === music,
              ),
            );
        }}
      >
        {tags.cover && <img src={tags.cover} alt="" />}
        {active && player.loading ? (
          <span className="spinner" />
        ) : (
          <Icon name={active && player.playing ? 'pause' : 'play'} size={24} />
        )}
      </button>
      <div className="audio-info">
         {music ? <strong dir="auto">{tags.title}</strong> :
          <div className="voice-bars" aria-hidden="true">
            {peaks.length ? peaks.map((peak, i) =>
              <i key={i} style={{height: Math.max(2, 23 * peak) + 'px', opacity: active && duration > 0 && i < peaks.length * player.time / duration ? 1 : .5}} />)
              : <span>Voice message</span>}
          </div>}
        {active && duration > 0 ? (
          <input
            aria-label="Seek audio"
            type="range"
            min="0"
            max={duration}
            value={player.time}
            step=".1"
            onInput={(e) => player.seek(e.currentTarget.valueAsNumber)}
          />
        ) : (
          <p className="performer" dir="auto">
            {music ? tags.artist : null}
          </p>
        )}
        <span className="duration">
          {duration > 0
            ? (active ? clock(player.time) + ' / ' : '') + clock(duration)
            : formatBytes(Number(a.bytes))}
        </span>
      </div>
    </div>
  );
}
export function Player({ children, session }: { children: ReactNode; session: LoomSession }) {
  const audio = useRef<HTMLAudioElement>(null),
    serial = useRef(0),
    sources = useRef<string[]>([]);
  const [metadata] = useState(queueMetadata);
  const [track, now] = useState<Track>(),
    [queue, list] = useState<Track[]>([]),
    [tags, describe] = useState<Tags>(empty);
  const [playing, play] = useState(false),
    [loading, wait] = useState(false),
    [time, tick] = useState(0),
    [duration, length] = useState(0);
  const [expanded, expand] = useState(false),
    [shuffle, mix] = useState(false),
    [order, setOrder] = useState<number[]>([]),
    [repeat, cycle] = useState<RepeatMode>('none'),
    [volume, gain] = useState(1),
    [speed, rate] = useState(1);
  const [compact, setCompact] = useState(() => matchMedia('(max-width: 925px)').matches);
  const history = useRef<ReturnType<typeof bookmark> | undefined>(undefined);
  const savedAt = useRef(0);
  const temporary = useRef(new Map<string, string>());
  function save() {
    const el = audio.current;
    if (el && history.current) {
      history.current.save(el.currentTime, el.duration);
      savedAt.current = el.currentTime;
    }
  }
  useEffect(() => {
    const media = matchMedia('(max-width: 925px)');
    const update = () => setCompact(media.matches);
    media.addEventListener('change', update);
    const hidden = () => { if (document.hidden) save(); };
    const clear = () => {
      history.current = undefined;
      temporary.current.clear();
      close();
    };
    document.addEventListener('visibilitychange', hidden);
    window.addEventListener('loom-session-cleared', clear);
    window.addEventListener('pagehide', save);
    return () => {
      media.removeEventListener('change', update);
      document.removeEventListener('visibilitychange', hidden);
      window.removeEventListener('loom-session-cleared', clear);
      window.removeEventListener('pagehide', save);
    };
  }, []);
  function reset() {
    save();
    history.current = undefined;
    savedAt.current = 0;
    serial.current++;
    const el = audio.current;
    if (el) {
      el.onloadedmetadata = null;
      el.pause();
      el.removeAttribute('src');
      el.load();
    }
    sources.current.forEach((u) => URL.revokeObjectURL(u));
    sources.current = [];
  }
  useEffect(() => () => {
    reset();
    metadata.retain(new Set());
  }, [metadata]);
  function close() {
    reset();
    metadata.retain(new Set());
    now(undefined);
    list([]);
    describe(empty);
    expand(false);
  }
  function seek(n: number) {
    const el = audio.current;
    if (!el || !Number.isFinite(n) || !Number.isFinite(el.duration) || el.duration <= 0) return;
    el.currentTime = Math.max(0, Math.min(el.duration, n));
    tick(el.currentTime);
    save();
  }
  function toggle() {
    const el = audio.current;
    if (!el || !track || loading) return;
    if (!el.src) {
      void start(track, queue);
      return;
    }
    if (el.paused) void el.play().catch(() => session.setError('Playback blocked or unsupported'));
    else el.pause();
  }
  async function start(m: Track, q: Track[]) {
    reset();
    const token = serial.current;
    now(m);
    const active = q.findIndex(t => key(t) === key(m));
    const tracks = active === -1 ? [m] : q;
    list(tracks);
    if (tracks !== queue) setOrder(shuffle ? shuffledOrder(tracks.length, Math.max(active, 0)) : []);
    metadata.retain(new Set(tracks.map(key)));
    const known = metadata.get(key(m));
    if (known) metadata.remember(key(m), known);
    describe(known ?? info(m));
    tick(0);
    length(0);
    play(false);
    wait(true);
    try {
      const file = await attachmentFile(m, session);
      if (token !== serial.current) return;
      const el = audio.current!,
        url = URL.createObjectURL(file);
      sources.current.push(url);
      el.src = url;
      if (isMusic(m.content.attachment!) && session.vault) {
        history.current = bookmark(session.vault.accountId, key(m), session.savedSession ? undefined : temporary.current);
        const position = history.current.read();
        if (position > 0) {
          el.onloadedmetadata = () => {
            if (token !== serial.current) return;
            el.onloadedmetadata = null;
            if (position < el.duration - 1) seek(position);
          };
        }
      }
      el.playbackRate = speed;
      if (!known && isMusic(m.content.attachment!))
        void import('music-metadata')
          .then(async ({ parseBlob }) => {
            const { common } = await parseBlob(file, { duration: false });
            if (token !== serial.current) return;
            const thumbnail = await albumThumbnail(common.picture).catch(() => undefined);
            if (token !== serial.current) return;
            const fallback = info(m);
            const details = {
              title: common.title || fallback.title,
              artist: common.artist || fallback.artist,
              album: common.album,
              cover: thumbnail ? URL.createObjectURL(thumbnail) : undefined,
            };
            metadata.remember(key(m), details);
            describe(details);
          })
          .catch(() => {});
      await el.play();
    } catch (e) {
      if (token === serial.current) {
        if (e instanceof DOMException && e.name === 'NotAllowedError')
          session.setNotice('Press play to resume audio');
        else {
          close();
          session.setError('Cannot decrypt or play this audio format');
        }
      }
    } finally {
      if (token === serial.current) wait(false);
    }
  }
  const index = queue.findIndex((m) => key(m) === key(track));
  // Adapted from telegram-tt 205684bc, AudioPlayer's shuffle and repeat actions.
  const sequence = shuffle ? order : queue.map((_, i) => i);
  function playNext(picked: number) {
    const next = playNextOrder(sequence, index, picked);
    if (shuffle) setOrder(next);
    else list(next.map(i => queue[i]));
  }
  function removeTrack(picked: number) {
    if (picked === index) return;
    metadata.remove(key(queue[picked]));
    list(queue.filter((_,i) => i !== picked));
    if (shuffle) setOrder(withoutTrack(order, picked));
  }
  function handleShuffleClick() {
    setOrder(shuffle ? [] : shuffledOrder(queue.length, index));
    mix(!shuffle);
  }
  function handleRepeatListClick() { cycle(repeat === 'all' ? 'none' : 'all'); }
  function handleRepeatSongClick() { cycle(repeat === 'one' ? 'none' : 'one'); }
  function move(d: number, ended = false) {
    const next = nextIndex(sequence, index, d, ended, repeat);
    if (next === undefined) return;
    if (next === index) {
      seek(0);
      resume();
    } else void start(queue[next], queue);
  }
  function resume() {
    const el = audio.current;
    if (el?.src && el.paused && !loading) {
      const token = serial.current;
      void el.play().catch(() => {
        if (token === serial.current) session.setNotice('Press play to resume audio');
      });
    }
  }
  useEffect(() => {
    if (!track || !navigator.mediaSession) return;
    registerMediaSession(undefined, {
      play: resume,
      pause: () => audio.current?.pause(),
      stop: close,
      previoustrack: queue.length > 1 ? () => move(-1) : undefined,
      nexttrack: queue.length > 1 ? () => move(1) : undefined,
      seekbackward: ({ seekOffset }) => seek((audio.current?.currentTime ?? 0) - (seekOffset ?? 10)),
      seekforward: ({ seekOffset }) => seek((audio.current?.currentTime ?? 0) + (seekOffset ?? 10)),
      seekto: ({ seekTime }) => { if (seekTime !== undefined) seek(seekTime); },
    });
  }, [track, loading, duration, queue, shuffle, order, repeat, speed]);
  useEffect(() => {
    if (!track || !navigator.mediaSession) return;
    // Keep private voice-message sender addresses off the lock screen.
    updateMetadata(buildMediaMetadata({
      title: tags.title,
      artist: tags.artist === track.senderAddress ? 'Loom' : tags.artist,
      album: tags.album,
      artwork: tags.cover ? [{ src: tags.cover }] : undefined,
    }));
  }, [track, tags]);
  useEffect(() => {
    if (track) setPlaybackState(playing ? 'playing' : 'paused');
  }, [track, playing]);
  useEffect(() => {
    if (track && duration > 0) setPositionState({ position: time, duration, playbackRate: speed });
  }, [track, time, duration, speed]);
  useEffect(() => {
    if (track) return clearMediaSession;
  }, [track]);

  const host = document.getElementById(compact && !session.activeConversationId ? 'LoomPlayerHost' : 'MiddleColumn');
  return (
    <State.Provider value={{ track, playing, loading, tags, metadata, time, duration, start, toggle, seek }}>
      {children}
      <audio
        ref={audio}
        onPlay={() => play(true)}
        onPause={() => { play(false); save(); }}
        onSeeked={save}
        onTimeUpdate={(e) => {
          tick(e.currentTarget.currentTime);
          if (Math.abs(e.currentTarget.currentTime - savedAt.current) >= 5) save();
        }}
        onDurationChange={(e) =>
          length(Number.isFinite(e.currentTarget.duration) ? e.currentTarget.duration : 0)
        }
        onEnded={() => { save(); move(1, true); }}
      />
      {track &&
        host &&
        createPortal(
          <AudioPlayer
            {...{ playing, loading, toggle, move, close, expanded, expand, ...tags }}
            position={clock(time) + ' / ' + clock(duration)}
            queue={
              <div className="playlist menu-popover">
                <div className="studio-tools">
                  <button aria-pressed={shuffle} title="Shuffle" onClick={handleShuffleClick}>
                    <Icon name="shuffle" />
                  </button>
                  <button aria-pressed={repeat === 'all'} title="Repeat playlist" onClick={handleRepeatListClick}>
                    <Icon name="repeat" />
                  </button>
                  <button aria-pressed={repeat === 'one'} title="Repeat song" onClick={handleRepeatSongClick}>
                    <Icon name="repeat-one" />
                  </button>
                  <button
                    title="Playback speed"
                    onClick={() => {
                      const s = speed >= 2 ? 1 : speed + 0.25;
                      rate(s);
                      audio.current!.playbackRate = s;
                    }}
                  >
                    {speed}×
                  </button>
                  <input
                    aria-label="Volume"
                    type="range"
                    value={volume}
                    max="1"
                    step=".01"
                    onChange={(e) => {
                      gain(+e.target.value);
                      audio.current!.volume = +e.target.value;
                    }}
                  />
                </div>
                {tags.cover && <img className="playlist-cover" src={tags.cover} alt="" />}
                {sequence.map(i => {
                  const item = i === index ? tags : metadata.get(key(queue[i])) ?? info(queue[i]);
                  const { title } = item;
                  return <div key={key(queue[i])} className="playlist-entry">
                    <button className="menu-item" aria-current={i === index}
                      onClick={() => (i === index ? toggle() : void start(queue[i], queue))}>
                      {item.cover && <img className="queue-thumb" src={item.cover} alt="" />}
                      <Icon name={i === index && playing ? 'pause' : 'play'} />
                      <span className="menu-item-label" dir="auto">{title}</span>
                    </button>
                    {i !== index && <>
                      <button className="ui-icon-btn" title="Play next" aria-label={'Play next: ' + title}
                        onClick={() => playNext(i)}><Icon name="skip-next" /></button>
                      <button className="ui-icon-btn" title="Remove from queue" aria-label={'Remove from queue: ' + title}
                        onClick={() => removeTrack(i)}><Icon name="close" /></button>
                    </>}
                  </div>;
                })}
              </div>
            }
          >
            <PlayerSeekLine
              key={key(track)}
              time={time}
              duration={duration}
              audio={audio.current}
              onSeek={seek}
              resume={resume}
            />
          </AudioPlayer>,
          host,
        )}
    </State.Provider>
  );
}
