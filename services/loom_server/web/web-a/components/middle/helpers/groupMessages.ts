// Adapted from telegram-tt groupMessages for Loom timestamps and sender addresses.
import { isSameDay } from '../../../../src/lib/clipboard';
import type { VisibleMessage } from '../../../../src/lib/loom/session';
export function together(a?: VisibleMessage, b?: VisibleMessage) {
  return (
    !!a &&
    !!b &&
    a.senderAddress === b.senderAddress &&
    a.outgoing === b.outgoing &&
    isSameDay(a.createdAt, b.createdAt) &&
    Math.abs(a.sortTime - b.sortTime) <= 600000
  );
}
export function groupMessages(rows: VisibleMessage[]) {
  const groups: { messages: VisibleMessage[]; date?: string }[] = [];
  rows.forEach((m, i) => {
    const previous = rows[i - 1];
    if (!together(previous, m))
      groups.push({
        messages: [],
        date: !previous || !isSameDay(previous.createdAt, m.createdAt) ? m.createdAt : undefined,
      });
    groups[groups.length - 1].messages.push(m);
  });
  return groups;
}
