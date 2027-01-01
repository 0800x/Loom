import type { ReactNode } from 'react';
import type { VisibleMessage } from '../../../../src/lib/loom/session';
import { calculateAlbumLayout } from './helpers/calculateAlbumLayout';

// Preserve space for captions, quotes, and recovery actions in the regular layout.
export function photoLayout(messages: VisibleMessage[]) {
  if (messages.length < 2 || messages.length > 10) return;
  const ratios: number[] = [];
  for (const message of messages) {
    const { attachment, text, reply, forwarded, location } = message.content;
    if ((attachment?.kind !== 'image' && attachment?.kind !== 'video') || attachment.mime === 'image/gif' || !message.readable ||
      text || reply || forwarded || location || message.reactions?.length || message.delivery === 'failed') return;
    const w = attachment.width;
    const h = attachment.height;
    const ratio = typeof w === 'number' && typeof h === 'number' && w > 0 && h > 0 ? w / h : 1;
    ratios.push(Number.isFinite(ratio) ? Math.min(2.75, Math.max(0.5, ratio)) : 1);
  }
  const layout = calculateAlbumLayout(ratios);
  if (!Number.isFinite(layout.aspectRatio) || layout.aspectRatio <= 0 ||
    layout.items.length !== ratios.length || layout.items.some(({rect:r}) =>
      !(r.x >= 0 && r.y >= 0 && r.width >= .15 && r.height > 0 &&
        r.x + r.width <= 1.001 && r.y + r.height <= 1.001))) return;
  return layout;
}

// Retain each encrypted message's own ID, actions, read receipts and search anchor.
export function renderAlbums(messages: VisibleMessage[], render: (m: VisibleMessage, index: number) => ReactNode,
  before?: (m: VisibleMessage, index: number) => ReactNode) {
  const result: ReactNode[] = [];
  for (let i = 0; i < messages.length;) {
    const start = i;
    const first = messages[i++];
    const divider = before?.(first, start);
    if (divider) result.push(divider);
    const album = first.content.attachment;
    if (typeof album?.albumId === 'string' && album.albumId.length === 36) {
      while (i < messages.length && i - start < 10) {
        const next = messages[i];
        if (next.senderAddress !== first.senderAddress || next.content.attachment?.albumId !== album.albumId ||
          new Date(next.createdAt).toDateString() !== new Date(first.createdAt).toDateString()) break;
        i++;
      }
    }
    if (i === start + 1) {
      result.push(render(first, start));
      continue;
    }
    const group = messages.slice(start, i);
    const layout = photoLayout(group);
    result.push(<div key={first.clientId} className={'loom-album ' + (first.outgoing ? 'own' : 'incoming') +
      (layout ? ' mosaic' : ' stacked')} style={layout ? {aspectRatio: layout.aspectRatio} : undefined}
      role="group" aria-label={'Album of ' + group.length + ' items'}>
      {group.map((m, j) => {
        const rect = layout?.items[j].rect;
        const item = render(m, start + j);
        if (!rect) return item;
        return <div key={m.clientId} className="album-tile" style={{
          left: rect.x * 100 + '%', top: rect.y * 100 + '%',
          width: rect.width * 100 + '%', height: rect.height * 100 + '%',
        }}>{item}</div>;
      })}
    </div>);
  }
  return result;
}
