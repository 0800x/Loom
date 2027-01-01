import { expect, test } from 'vitest';
import { contactIndex } from '../web-a/components/left/main/contactIndex';

const names = ['كیان', 'کیانا', '🍃', 'Zoe', 'Ali'];
const contacts = names.map((displayName, n) => ({
  displayName, address: `@name${n}:home.test`, identityId: `identity${n}`,
  publicKey: '', fingerprint: '', addedAt: n,
}));

test('groups Arabic and Persian variants without changing names or addresses', () => {
  const groups = contactIndex(contacts, 'كِي');
  expect([...groups.keys()]).toEqual(['ک']);
  expect(groups.get('ک')?.map(c => c.displayName)).toEqual(['كیان', 'کیانا']);
  expect(contactIndex(contacts, '').get('#')).toEqual([contacts[2]]);
  expect(contacts.map(c => c.displayName)).toEqual(names);
});

test('filter accepts local aliases, addresses and identity IDs', () => {
  expect(contactIndex(contacts, ' @NAME4 ').get('A')).toEqual([contacts[4]]);
  expect(contactIndex(contacts, 'Identity3').get('Z')).toEqual([contacts[3]]);
  expect(contactIndex(contacts, 'zo').get('Z')).toEqual([contacts[3]]);
  expect(contactIndex(contacts, 'absent').size).toBe(0);
});
