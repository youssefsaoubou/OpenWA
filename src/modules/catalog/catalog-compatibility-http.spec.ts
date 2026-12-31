import { Test } from '@nestjs/testing';
import request from 'supertest';
import type { Server } from 'http';
import { CatalogController } from './catalog.controller';
import { CatalogService } from './catalog.service';
import { EngineRegistry } from '../../engine/engine-registry.service';
import { SendPacingService } from '../message/send-pacing.service';
import { HookManager } from '../../core/hooks';
import { applyGlobalValidation } from '../../config/app-validation';

describe('catalog compatibility HTTP contract', () => {
  it('preserves photos when omitted, validates replacements, and exposes collections', async () => {
    const engine = {
      updateProduct: jest.fn().mockResolvedValue({ id: 'p1', name: 'Mug' }),
      getCatalogCollections: jest.fn().mockResolvedValue([{ id: 'c1', name: 'Summer' }]),
      createCatalogCollection: jest.fn().mockResolvedValue({ id: 'c2', name: 'Winter' }),
    };
    const moduleRef = await Test.createTestingModule({
      controllers: [CatalogController],
      providers: [
        CatalogService,
        { provide: EngineRegistry, useValue: { require: jest.fn().mockReturnValue(engine) } },
        { provide: SendPacingService, useValue: {} },
        { provide: HookManager, useValue: {} },
      ],
    }).compile();
    const app = moduleRef.createNestApplication();
    applyGlobalValidation(app);
    await app.init();
    const base = '/api/sessions/s1/catalog';
    const fields = { name: 'Mug', price: 120, currency: 'MAD' };
    const png = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10, 0]);
    try {
      await request(app.getHttpServer() as Server)
        .put(base + '/products/p1')
        .send(fields)
        .expect(200);
      expect(engine.updateProduct).toHaveBeenLastCalledWith('p1', { ...fields, images: [] });
      for (const imagesBase64 of [[], null]) {
        await request(app.getHttpServer() as Server)
          .put(base + '/products/p1')
          .send({ ...fields, imagesBase64 })
          .expect(400);
      }
      expect(engine.updateProduct).toHaveBeenCalledTimes(1);
      await request(app.getHttpServer() as Server)
        .put(base + '/products/p1')
        .send({ ...fields, imagesBase64: [png.toString('base64')] })
        .expect(200);
      expect(engine.updateProduct).toHaveBeenLastCalledWith('p1', { ...fields, images: [png] });
      await request(app.getHttpServer() as Server)
        .get(base + '/collections')
        .expect(200, [{ id: 'c1', name: 'Summer' }]);
      for (const productIds of [['p1', 'p1'], { p1: true }, [], [123]]) {
        await request(app.getHttpServer() as Server)
          .post(base + '/collections')
          .send({ name: 'Winter', productIds })
          .expect(400);
      }
      expect(engine.createCatalogCollection).not.toHaveBeenCalled();
      await request(app.getHttpServer() as Server)
        .post(base + '/collections')
        .send({ name: 'Winter', productIds: ['p1'] })
        .expect(201, { id: 'c2', name: 'Winter' });
      expect(engine.createCatalogCollection).toHaveBeenCalledWith('Winter', ['p1']);
    } finally {
      await app.close();
    }
  });
});
