/** @jsxImportSource ../../../lib/teact */
import type { View } from '../../../model';
import Chat from './Chat';

export default function ChatList({ rows, active, open }: Extract<View, { kind: 'chats' }>) {
  return (
    <div className="chat-list custom-scroll" role="list" aria-label="Conversations">
      {rows.map((item) => (
        <Chat key={item.id} item={item} selected={item.id === active} open={open} />
      ))}
    </div>
  );
}
