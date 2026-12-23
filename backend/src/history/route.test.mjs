import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { after, before, beforeEach, test } from 'node:test';

import multer from 'multer';

import { registerAttendanceRoute } from '../attendance/route.mjs';
import { authenticate } from '../auth/auth.middleware.mjs';
import { createLeavesRouter } from '../leaves/route.mjs';
import { startApi } from '../testing/api-harness.mjs';
import {
  createHistoryDetailHandler,
  createHistoryPhotoHandler,
  createListMyHistoryHandler,
  registerHistoryRoutes,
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

test('GET /attendances/:id menyembunyikan leave_type/reason lama saat status hadir dan menangani data retensi NULL', async () => {
  const retainedRow = {
    ...sampleRow,
    lat: null,
    lng: null,
    distance_m: null,
    accuracy_m: null,
    photo_path: null,
    status: 'hadir',
    leave_type: 'sakit',
    leave_reason: 'Izin lama sebelum hadir',
  };
  const pool = {
    async execute() {
      return [[retainedRow]];
    },
  };

  const detailRes = makeRes();
  await createHistoryDetailHandler({ pool })(
    { user: { id: 10 }, params: { id: '42' } },
    detailRes,
    (err) => {
      throw err;
    },
  );
  assert.equal(detailRes.statusCode, 200);
  assert.equal(detailRes.body.data.photo_url, null);
  assert.equal(detailRes.body.data.lat, null);
  assert.equal(detailRes.body.data.lng, null);
  assert.equal(detailRes.body.data.distance_m, null);
  assert.equal(detailRes.body.data.leave_type, null);
  assert.equal(detailRes.body.data.reason, null);

  const photoRes = makeRes();
  await createHistoryPhotoHandler({
    pool: {
      async execute() {
        return [[{ user_id: 10, photo_path: null }]];
      },
    },
    photoStore: { async get() { return null; } },
  })({ user: { id: 10 }, params: { id: '42' } }, photoRes, (err) => {
    throw err;
  });
  assert.equal(photoRes.statusCode, 404);
  assert.equal(photoRes.body.code, 'PHOTO_NOT_FOUND');

  const purgedRes = makeRes();
  await createHistoryPhotoHandler({
    pool: {
      async execute() {
        return [[{ user_id: 10, photo_path: 'purged-key' }]];
      },
    },
    photoStore: { async get() { return null; } },
  })({ user: { id: 10 }, params: { id: '42' } }, purgedRes, (err) => {
    throw err;
  });
  assert.equal(purgedRes.statusCode, 404);
  assert.equal(purgedRes.body.code, 'PHOTO_NOT_FOUND');
});

test('GET /attendances/me menyelaraskan filter status izin dan ditolak dengan PRD', async () => {
  const seenParams = [];
  const pool = {
    async execute(_sql, params) {
      seenParams.push(params);
      return [[]];
    },
  };
  const handler = createListMyHistoryHandler({ pool });

  const izinRes = makeRes();
  await handler({ user: { id: 10 }, query: { status: 'izin' } }, izinRes, (err) => {
    throw err;
  });
  assert.equal(izinRes.statusCode, 200);

  const ditolakRes = makeRes();
  await handler({ user: { id: 10 }, query: { status: 'ditolak' } }, ditolakRes, (err) => {
    throw err;
  });
  assert.equal(ditolakRes.statusCode, 200);

  assert.deepEqual(seenParams, [
    [10, 'izin_pending', 'izin_disetujui'],
    [10, 'ditolak', 'izin_ditolak'],
  ]);
});

const jpeg = Buffer.concat([Buffer.from([255, 216, 255]), Buffer.alloc(20, 7)]);
const utcOffset = (hours) =>
  new Date(Date.now() + hours * 3600 * 1000)
    .toISOString()
    .slice(0, 19)
    .replace('T', ' ');

let api;
const files = new Map();
const photoStore = {
  async put(buffer, mimeType) {
    const key = `priv-${files.size}-${randomBytes(4).toString('hex')}`;
    files.set(key, { buffer, mimeType });
    return key;
  },
  get: async (key) => files.get(key) ?? null,
  remove: async (key) => files.delete(key),
};

before(async () => {
  api = await startApi({
    users: { budi: 1, dewi: 2 },
    mount: (app, pool) => {
      const deps = { authenticate, multer, pool, photoStore };
      registerAttendanceRoute(app, deps);
      registerHistoryRoutes(app, deps);
      app.use(createLeavesRouter(deps));
    },
  });
});

after(() => api?.stop());

beforeEach(async () => {
  files.clear();
  for (const table of ['leave_requests', 'attendances', 'events', 'memberships']) {
    await api.pool.query(`DELETE FROM ${table}`);
  }
  for (const userId of [1, 2]) {
    await api.pool.execute(
      `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
       VALUES (?, 1, 'user', 'active', ?)`,
      [userId, utcOffset(-48)],
    );
  }
  for (const [id, title] of [
    [1, 'Rapat Pleno UKM A'],
    [2, 'Latihan Mingguan UKM A'],
  ]) {
    await api.pool.execute(
      `INSERT INTO events (id, group_id, title, address, schedule, window_open,
         window_close, lat, lng, radius_m, status, creator_id)
       VALUES (?, 1, ?, 'Gedung TULT Lt. 3', ?, ?, ?, -6.97305, 107.63030, 50, 'published', 1)`,
      [id, title, utcOffset(-1), utcOffset(-1), utcOffset(2)],
    );
  }
});

test('integrasi GET /attendances/:id & /photo memuat presensi asli dan menolak akun lain/404/400/401', async () => {
  const form = new FormData();
  form.set('latitude', '-6.97310');
  form.set('longitude', '107.63032');
  form.set('accuracy', '6');
  form.set('is_mocked', 'false');
  form.set('photo', new Blob([jpeg]), 'selfie.jpg');

  const submitted = await api.call('budi', '/events/1/attendances', {
    method: 'POST',
    body: form,
    headers: { 'Idempotency-Key': randomBytes(16).toString('hex') },
  });
  assert.equal(submitted.status, 201);

  const list = await api.call('budi', '/attendances/me');
  assert.equal(list.status, 200);
  assert.equal(list.body.data.length, 1);
  const attendanceId = list.body.data[0].id;

  const detail = await api.call('budi', `/attendances/${attendanceId}`);
  assert.equal(detail.status, 200);
  assert.equal(detail.body.data.event_title, 'Rapat Pleno UKM A');
  assert.equal(detail.body.data.group_name, 'UKM A');
  assert.equal(detail.body.data.status, 'hadir');
  assert.equal(detail.body.data.radius_m, 50);
  assert.equal(detail.body.data.address, 'Gedung TULT Lt. 3');
  assert.equal(detail.body.data.leave_type, null);
  assert.equal(detail.body.data.reason, null);
  assert.equal(typeof detail.body.data.distance_m, 'number');
  assert.equal(typeof detail.body.data.lat, 'number');
  assert.equal(typeof detail.body.data.lng, 'number');
  assert.match(detail.body.data.photo_url, new RegExp(`/attendances/${attendanceId}/photo$`));
  assert.equal('photo_path' in detail.body.data, false);

  const ownPhoto = await api.fetch('budi', `/attendances/${attendanceId}/photo`);
  assert.equal(ownPhoto.status, 200);
  assert.equal(ownPhoto.headers.get('content-type'), 'image/jpeg');
  assert.equal(ownPhoto.headers.get('cache-control'), 'private, no-store');
  assert.deepEqual(Buffer.from(await ownPhoto.arrayBuffer()), jpeg);

  assert.equal((await api.call('dewi', `/attendances/${attendanceId}`)).status, 403);
  assert.equal((await api.call('dewi', `/attendances/${attendanceId}/photo`)).status, 403);
  assert.equal((await api.call('budi', '/attendances/999999')).status, 404);
  assert.equal((await api.call('budi', '/attendances/abc')).status, 400);
  assert.equal((await api.call(null, `/attendances/${attendanceId}`)).status, 401);
});

test('integrasi GET /attendances/me & /:id menyertakan leave_type dan reason untuk pengajuan izin', async () => {
  const form = new FormData();
  form.set('type', 'sakit');
  form.set('reason', 'Demam tinggi');
  form.set('evidence', new Blob([jpeg]), 'surat.jpg');

  const leave = await api.call('budi', '/events/2/leaves', {
    method: 'POST',
    body: form,
    headers: { 'Idempotency-Key': randomBytes(16).toString('hex') },
  });
  assert.equal(leave.status, 201);

  const list = await api.call('budi', '/attendances/me?status=izin');
  assert.equal(list.status, 200);
  assert.equal(list.body.data.length, 1);
  assert.equal(list.body.data[0].status, 'izin_pending');
  assert.equal(list.body.data[0].leave_type, 'sakit');
  assert.equal(list.body.data[0].reason, 'Demam tinggi');

  const detail = await api.call('budi', `/attendances/${list.body.data[0].id}`);
  assert.equal(detail.status, 200);
  assert.equal(detail.body.data.leave_type, 'sakit');
  assert.equal(detail.body.data.reason, 'Demam tinggi');
  assert.match(detail.body.data.photo_url, /\/attendances\/\d+\/photo$/);
});
