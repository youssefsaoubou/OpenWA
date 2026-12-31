import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { CreateCollectionDto } from './create-collection.dto';

const errors = (value: object) =>
  validate(plainToInstance(CreateCollectionDto, value, { enableImplicitConversion: true }), {
    whitelist: true,
    forbidNonWhitelisted: true,
  });
describe('collection mutation DTO', () => {
  it('accepts the name and unique owned IDs shape', async () =>
    expect(await errors({ name: 'Summer', productIds: ['a', 'b'] })).toEqual([]));
  it.each([
    { name: ' ' },
    { name: 'a'.repeat(31) },
    { productIds: [] },
    { productIds: ['a', 'a'] },
    { productIds: ['path/unsafe'] },
    { productIds: ['a'.repeat(256)] },
    { productIds: Array.from({ length: 501 }, (_, i) => String(i)) },
    { productIds: [1] },
    { biz_jid: 'foreign' },
    { productIds: null },
  ])('rejects invalid fields %p', async override =>
    expect(await errors({ name: 'Summer', productIds: ['a'], ...override })).not.toEqual([]),
  );
});
