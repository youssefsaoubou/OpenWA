import { filterContacts, parseContactSearch } from './contact-search';
import type { Contact } from '../../engine/interfaces/whatsapp-engine.interface';

const make = (id: string, name: string, saved = true, blocked = false): Contact => ({
  id,
  name,
  number: id.split('@')[0],
  isMyContact: saved,
  isBlocked: blocked,
});

describe('contact search', () => {
  const contacts = [
    ...Array.from({ length: 120 }, (_, i) => make(`21260000${String(i).padStart(4, '0')}@c.us`, 'Other')),
    make('212612345678@c.us', 'Éléonore', true, true),
    make('123456789@lid', 'Private', false),
    { ...make('212676543210@c.us', 'Other', false), pushName: 'Éléonore' },
  ];
  it('matches all available contacts across page boundaries and folds accents and case', () => {
    expect(filterContacts(contacts, 'ELEONORE', 'all').map(c => c.id)).toEqual([
      '212612345678@c.us',
      '212676543210@c.us',
    ]);
    expect(filterContacts(contacts, 'eleonore', 'blocked')).toHaveLength(1);
    expect(filterContacts(contacts, '', 'unsaved')).toHaveLength(2);
    expect(filterContacts(contacts, '', 'saved')).toHaveLength(121);
  });
  it('matches formatted phone digits and explicit IDs without treating LID digits as a phone', () => {
    expect(filterContacts(contacts, '+212 612-345-678', 'all').map(c => c.id)).toEqual(['212612345678@c.us']);
    expect(filterContacts(contacts, '123456789', 'all')).toEqual([]);
    expect(filterContacts(contacts, '123456789@lid', 'all').map(c => c.id)).toEqual(['123456789@lid']);
    const mapped = { ...make('123456789@lid', 'Mapped'), number: '212612345678' };
    expect(filterContacts([mapped], '+212 612-345-678', 'all')).toEqual([mapped]);
    expect(filterContacts([mapped], '123456789', 'all')).toEqual([]);
  });
  it('validates search parameters without asking the engine', () => {
    expect(parseContactSearch('  Ada ', 'saved', 'true')).toEqual({ search: 'Ada', filter: 'saved', fresh: true });
    for (const input of [['a', 'b'], {}, 'x'.repeat(121), 'A\0B']) {
      expect(() => parseContactSearch(input, undefined, undefined)).toThrow();
    }
    expect(() => parseContactSearch('', 'invalid', undefined)).toThrow();
    expect(() => parseContactSearch('', 'all', 'yes')).toThrow();
  });
});
