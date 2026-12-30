import type { ReactNode } from 'react';
import type { VisibleMessage } from '../../../../src/lib/loom/session';

// Retain each encrypted message's own ID, actions, read receipts and search anchor.
export function renderAlbums(messages: VisibleMessage[], render: (m: VisibleMessage, index: number) => ReactNode) {
  const result: ReactNode[] = [];
  for (let i = 0; i < messages.length;) {
    const start = i;
    const first = messages[i++];
    const album = first.content.attachment;
    if (typeof album?.albumId === 'string' && album.albumId.length === 36) {
      while (i < messages.length && i - start < 10) {
        const next = messages[i];
        if (next.senderAddress !== first.senderAddress || next.content.attachment?.albumId !== album.albumId ||
          new Date(next.createdAt).toDateString() !== new Date(first.createdAt).toDateString()) break;
        i++;
      }
    }
    if (i === start + 1) result.push(render(first, start));
    else result.push(<div key={first.clientId} className={'loom-album ' + (first.outgoing ? 'own' : 'incoming')}
      role="group" aria-label={'Album of ' + (i - start) + ' items'}>
      {messages.slice(start, i).map((m, j) => render(m, start + j))}
    </div>);
  }
  return result;
}
