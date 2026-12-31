import { BadRequestException } from '@nestjs/common';
import type { Contact } from '../../engine/interfaces/whatsapp-engine.interface';

export const CONTACT_SEARCH_MAX = 120;
export type ContactFilter = 'all' | 'saved' | 'unsaved' | 'blocked';

export function parseContactSearch(
  search: unknown,
  filter: unknown,
  fresh: unknown,
): { search: string; filter: ContactFilter; fresh: boolean } {
  if (
    search !== undefined &&
    (typeof search !== 'string' || search.length > CONTACT_SEARCH_MAX || search.includes('\0'))
  ) {
    throw new BadRequestException('search must be a single string of at most 120 characters without NUL bytes');
  }
  if (filter !== undefined && filter !== 'all' && filter !== 'saved' && filter !== 'unsaved' && filter !== 'blocked') {
    throw new BadRequestException('filter must be all, saved, unsaved or blocked');
  }
  if (fresh !== undefined && fresh !== 'true' && fresh !== 'false') {
    throw new BadRequestException('fresh must be true or false');
  }
  return {
    search: search?.trim() ?? '',
    filter: filter ?? 'all',
    fresh: fresh === 'true',
  };
}

function fold(value: string) {
  return value
    .normalize('NFKD')
    .replace(/\p{M}/gu, '')
    .toLowerCase()
    .replace(/[٠-٩۰-۹]/g, digit => String(digit.charCodeAt(0) - (digit.charCodeAt(0) >= 0x6f0 ? 0x6f0 : 0x660)));
}

/** Apply the requested search to only the contacts already visible to the API key. No provider lookups. */
export function filterContacts(contacts: Contact[], search: string, filter: ContactFilter): Contact[] {
  if (!search && filter === 'all') return contacts;
  const q = fold(search);
  // Numeric queries match phone-based IDs or a distinct known mapping on a privacy ID.
  // Never treat a privacy ID itself (or an echoed number field containing it) as a phone number.
  const numeric = /^\+?[0-9][0-9 ().-]*$/.test(q);
  let digits = numeric ? q.replace(/[^0-9]/g, '') : '';
  if (digits.startsWith('00') && !q.startsWith('+')) digits = digits.slice(2);
  return contacts.filter(contact => {
    if (filter === 'saved' && !contact.isMyContact) return false;
    if (filter === 'unsaved' && contact.isMyContact) return false;
    if (filter === 'blocked' && !contact.isBlocked) return false;
    if (!q) return true;
    if ([contact.name, contact.pushName].some(value => value && fold(value).includes(q))) return true;
    if (!numeric) return fold(contact.id).includes(q);
    if (!digits) return false;
    const local = contact.id.split('@')[0];
    if (/^\d+@(?:c\.us|s\.whatsapp\.net)$/.test(contact.id)) return local.includes(digits);
    return (
      /^\d+@lid$/.test(contact.id) &&
      /^[1-9]\d{4,19}$/.test(contact.number) &&
      contact.number !== local &&
      contact.number.includes(digits)
    );
  });
}
