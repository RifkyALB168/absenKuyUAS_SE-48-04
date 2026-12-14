import assert from 'node:assert/strict';
import test from 'node:test';

import {
  createHistoryDetailHandler,
  createHistoryPhotoHandler,
  createListMyHistoryHandler,
} from './route.mjs';

function makeRes() {
  const headers = {};
  return {
    statusCode: 200,
    headers,
    body: null,
    setHeader(key, value) {
      headers[key] = value;
    },
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
    send(payload) {
      this.body = payload;
      return this;
    },
  };
}

const sampleRow = {
  id: 42,
  event_id: 7,
  user_id: 10,
  lat: -6.97321,
  lng: 107.63034,
  distance_m: 18,
  accuracy_m: 6,
  photo_path: 'private-key-42',
  status: 'hadir',
  recorded_at: '2026-10-23T07:04:00.000000Z',
  event_title: 'Rapat Pleno UKM Robotika',
  event_lat: -6.97305,
  event_lng: 107.6303,
  radius_m: 50,
  address: 'Gedung TULT Lt. 3',
  group_name: 'UKM Robotika',
};

test('GET /attendances/me mengembalikan riwayat pemilik dan memfilter status', async () => {
  let capturedSql = '';
  let capturedParams = [];
  const pool = {
    async execute(sql, params) {
      capturedSql = sql;
      capturedParams = params;
      return [[sampleRow]];
    },
  };

  const handler = createListMyHistoryHandler({
    pool,
    publicBaseUrl: 'https://api.absenkuy.test',
  });
  const res = makeRes();

  await handler(
    { user: { id: 10 }, query: { status: 'hadir' } },
    res,
    (err) => {
      throw err;
    },
  );

  assert.equal(res.statusCode, 200);
  assert.match(capturedSql, /ORDER BY a\.created_at DESC/);
  assert.deepEqual(capturedParams, [10, 'hadir']);
  assert.equal(res.body.data.length, 1);
  assert.equal(
    res.body.data[0].photo_url,
    'https://api.absenkuy.test/attendances/42/photo',
  );
  assert.equal('photo_path' in res.body.data[0], false);
});

test('GET /attendances/:id mengembalikan 403 saat ID milik user lain', async () => {
  const pool = {
    async execute() {
      return [[sampleRow]]; // user_id = 10
    },
  };

  const handler = createHistoryDetailHandler({ pool });
  const res = makeRes();

  await handler(
    { user: { id: 99 }, params: { id: '42' } },
    res,
    (err) => {
      throw err;
    },
  );

  assert.equal(res.statusCode, 403);
  assert.equal(res.body.code, 'FORBIDDEN');
});

test('GET /attendances/:id/photo hanya melayani pemilik dan menolak akun lain dengan 403', async () => {
  const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0]);
  const pool = {
    async execute() {
      return [[{ user_id: 10, photo_path: 'private-key-42' }]];
    },
  };
  const photoStore = {
    async get(key) {
      return key === 'private-key-42'
        ? { buffer: jpeg, mimeType: 'image/jpeg' }
        : null;
    },
  };

  const handler = createHistoryPhotoHandler({ pool, photoStore });

  // Pemilik sah -> 200 + private cache header
  const okRes = makeRes();
  await handler({ user: { id: 10 }, params: { id: '42' } }, okRes, (err) => {
    throw err;
  });
  assert.equal(okRes.statusCode, 200);
  assert.equal(okRes.headers['Content-Type'], 'image/jpeg');
  assert.equal(okRes.headers['Cache-Control'], 'private, no-store');
  assert.deepEqual(okRes.body, jpeg);

  // User lain -> 403
  const forbiddenRes = makeRes();
  await handler(
    { user: { id: 99 }, params: { id: '42' } },
    forbiddenRes,
    (err) => {
      throw err;
    },
  );
  assert.equal(forbiddenRes.statusCode, 403);
  assert.equal(forbiddenRes.body.code, 'FORBIDDEN');
});
