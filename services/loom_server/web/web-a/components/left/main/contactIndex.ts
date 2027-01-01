import type { StoredContact } from '../../../../src/lib/loom/storage';

// Only fold names for display and search. Address resolution uses the stored address unchanged.
export function contactSearchKey(text: string) {
  return text.normalize('NFKC').trim().toLowerCase().replace(/^@/, '')
    .replace(/[يى]/g, 'ی').replace(/ك/g, 'ک').replace(/[\u0640\u064b-\u065f\u200c\u200d]/g, '');
}

export function contactIndex(contacts: readonly StoredContact[], filter: string) {
  const query = contactSearchKey(filter);
  const groups = new Map<string, StoredContact[]>();
  const collator = new Intl.Collator(undefined, { sensitivity: 'base', numeric: true });
  const matches = contacts.filter(c => !query ||
    [c.displayName, c.address, c.identityId].some(s => contactSearchKey(s).includes(query)));
  matches.sort((a, b) => collator.compare(contactSearchKey(a.displayName), contactSearchKey(b.displayName)));
  for (const contact of matches) {
    const initial = contactSearchKey(contact.displayName).match(/^\p{L}/u)?.[0].toUpperCase() ?? '#';
    const group = groups.get(initial);
    if (group) group.push(contact);
    else groups.set(initial, [contact]);
  }
  return groups;
}
