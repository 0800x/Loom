import { Icon } from './Icon';

const PALETTE = ['#0B7D57', '#0E7C95', '#2F6F5E', '#356859', '#4C6B61', '#6B5B95', '#3B8C6E', '#0F5E68'];
// Loom brand accent stays emerald; other hues are muted, non-neon tones for user differentiation.

export function Avatar({ name, seed, size = 52, kind = 'direct', online = false, image }: {
  name: string; seed?: string; size?: number; kind?: 'direct' | 'self' | 'group'; online?: boolean; image?: string | null;
}) {
  const key = seed || name || '?';
  let hash = 0;
  for (let i = 0; i < key.length; i++) hash = (hash * 31 + key.charCodeAt(i)) | 0;
  const bg = PALETTE[Math.abs(hash) % PALETTE.length];
  const initials = kind === 'self' ? '' : name.trim().startsWith('@')
    ? name.trim().slice(1).split(':')[0].slice(0, 2).toUpperCase()
    : name.trim().split(/\s+/).slice(0, 2).map((part) => part[0] ?? '').join('').toUpperCase() || '?';
  return (
    <div className={`Avatar avatar-${kind}`} style={{ width: size, height: size, fontSize: Math.round(size * 0.36) }} aria-hidden="true">
      {image ? <img src={image} alt="" /> : kind === 'self'
        ? <Icon name="bookmark" size={Math.round(size * 0.44)} />
        : kind === 'group' ? <Icon name="group" size={Math.round(size * 0.52)} />
        : <span style={{ backgroundColor: bg }} className="avatar-fill">{initials}</span>}
      {online && <span className="online-dot" />}
    </div>
  );
}
