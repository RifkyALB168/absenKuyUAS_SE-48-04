import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import express from 'express';
import { startApi, useMysql } from '../testing/api-harness.mjs';
import { createHealthRouter } from './route.mjs';

let api;

before(async () => {
  api = await startApi({
    users: {},
    mount(app, pool) {
      app.use(createHealthRouter({ pool }));
    },
  });
});

after(async () => {
  await api.stop();
});

test('GET /health mengembalikan status API aktif', async () => {
  const response = await api.call(null, '/health');

  assert.equal(response.status, 200);
  assert.equal(response.body.status, 'success');
  assert.equal(response.body.message, 'absenKuy API is running');
});

test('GET /health/db mengembalikan status database aktif', {
  skip: !useMysql,
}, async () => {
  const response = await api.call(null, '/health/db');

  assert.equal(response.status, 200);
  assert.equal(response.body.status, 'success');
  assert.equal(response.body.message, 'Database connection is healthy');
  assert.ok(response.body.database);
});

test('GET /health/db mengembalikan 503 ketika database gagal', async () => {
  const app = express();

  app.use(createHealthRouter({
    pool: {
      async query() {
        throw new Error('Simulated database failure');
      },
    },
  }));

  const server = app.listen(0, '127.0.0.1');

  try {
    await new Promise((resolve) => server.once('listening', resolve));

    const address = server.address();
    const response = await fetch(
      `http://127.0.0.1:${address.port}/health/db`
    );
    const body = await response.json();

    assert.equal(response.status, 503);
    assert.equal(body.status, 'error');
    assert.equal(body.message, 'Database connection failed');
  } finally {
    server.closeAllConnections();
    await new Promise((resolve) => server.close(resolve));
  }
});

