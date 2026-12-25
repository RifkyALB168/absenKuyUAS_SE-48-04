import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { after, before, beforeEach, test } from 'node:test';

import multer from 'multer';

import { authenticate } from '../auth/auth.middleware.mjs';
import { startApi } from '../testing/api-harness.mjs';
import { createAttendanceHandler, registerAttendanceRoute } from './route.mjs';

const ids = { arif: 1, budi: 2, citra: 3 };
const jpeg = Buffer.concat([Buffer.from([255, 216, 255]), Buffer.alloc(20, 7)]);
const hour = 3600 * 1000;
const utc = (hours) =>
  new Date(Date.now() + hours * hour).toISOString().slice(0, 19).replace('T', ' ');

let api;
const files = new Map();
const photoStore = {
  async put(buffer, mimeType) {
    const key = `rahasia-${files.size}-${randomBytes(4).toString('hex')}`;
    files.set(key, { buffer, mimeType });
    return key;
  },
  get: async (key) => files.get(key) ?? null,
  remove: async (key) => files.delete(key),
};

before(async () => {
  api = await startApi({
    users: ids,
    mount: (app, pool) => {
      registerAttendanceRoute(app, { authenticate, multer, pool, photoStore });
    },
  });
});

after(() => api?.stop());

// Arif Pengurus UKM A, Budi Anggota UKM A, Citra Pengurus UKM B.
// Kegiatan 1 milik UKM A sedang dibuka.
beforeEach(async () => {
  files.clear();
  for (const table of ['attendances', 'events', 'memberships']) {
    await api.pool.query(`DELETE FROM ${table}`);
  }
  for (const [user, group, role] of [
    [ids.arif, 1, 'pengurus_ukm'],
    [ids.budi, 1, 'user'],
    [ids.citra, 2, 'pengurus_ukm'],
  ]) {
    await api.pool.execute(
      `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
       VALUES (?, ?, ?, 'active', ?)`,
      [user, group, role, utc(-100)],
    );
  }
  await api.pool.execute(
    `INSERT INTO events (id, group_id, title, schedule, window_open,
       window_close, lat, lng, radius_m, status, creator_id)
     VALUES (1, 1, 'Kegiatan 1', ?, ?, ?, -6.97, 107.63, 50, 'published', 1)`,
    [utc(-1), utc(-1), utc(1)],
  );
});

const newKey = () => randomBytes(16).toString('hex');

function attend(name, options = {}) {
  const {
    event = 1,
    key = newKey(),
    latitude = '-6.97',
    longitude = '107.63',
    accuracy = '5',
    isMocked = 'false',
    photo = jpeg,
  } = options;
  const body = new FormData();
  body.set('latitude', latitude);
  body.set('longitude', longitude);
  body.set('accuracy', accuracy);
  body.set('is_mocked', isMocked);
  if (photo) body.set('photo', new Blob([photo]), 'selfie.jpg');
  return api.call(name, `/events/${event}/attendances`, {
    method: 'POST',
    body,
    headers: { 'Idempotency-Key': key },
  });
}

test('presensi sah membuat data hadir dengan foto tersimpan', async () => {
  const res = await attend('budi');
  assert.equal(res.status, 201);
  assert.equal(typeof res.body.id, 'number');
  assert.equal(res.body.status, 'hadir');
  assert.equal(files.size, 1);
  const [[row]] = await api.pool.query(
    'SELECT event_id, user_id, status, request_id FROM attendances',
  );
  assert.deepEqual(
    [row.event_id, row.user_id, row.status],
    [1, ids.budi, 'hadir'],
  );
  assert.match(row.request_id, /^[a-f0-9]{32}$/);
});

test('kunci idempoten mengembalikan presensi yang sama, kunci lain ditolak', async () => {
  const key = newKey();
  const first = await attend('budi', { key });
  assert.equal(first.status, 201);
  const retry = await attend('budi', { key });
  assert.equal(retry.status, 200);
  assert.deepEqual(retry.body, first.body);

  const other = await attend('budi');
  assert.equal(other.status, 409);
  assert.equal(other.body.code, 'ALREADY_ATTENDED');
  assert.equal(files.size, 1);
});

test('lokasi di luar radius atau kegiatan ditutup ditolak tanpa menyimpan foto', async () => {
  const far = await attend('budi', { latitude: '-6.98' });
  assert.equal(far.status, 422);
  assert.equal(far.body.code, 'OUT_OF_RANGE');
  assert.ok(far.body.distance_m > far.body.radius_m);

  await api.pool.execute(
    'UPDATE events SET window_open = ?, window_close = ? WHERE id = 1',
    [utc(-3), utc(-2)],
  );
  const closed = await attend('budi');
  assert.equal(closed.status, 422);
  assert.equal(closed.body.code, 'WINDOW_CLOSED');
  assert.equal(files.size, 0);
});

test('lokasi palsu, foto hilang, dan UKM lain ditolak dengan kode yang sesuai', async () => {
  const mocked = await attend('budi', { isMocked: 'true' });
  assert.deepEqual([mocked.status, mocked.body.code], [422, 'MOCKED_LOCATION']);

  const noPhoto = await attend('budi', { photo: null });
  assert.deepEqual([noPhoto.status, noPhoto.body.code], [400, 'INVALID_PHOTO']);

  const cross = await attend('citra');
  assert.equal(cross.status, 403);
  assert.equal(cross.body.code, 'ATTENDANCE_FORBIDDEN');

  assert.equal(files.size, 0);
});

test('foto dihapus ketika INSERT presensi gagal', async () => {
  const storedFiles = new Map();
  let removedKey;
  let insertAttempted = false;
  let committed = false;
  let rolledBack = false;
  let released = false;
  let forwardedError;

  let queryCount = 0;

  const connection = {
    async beginTransaction() {},
    async execute(sql) {
      queryCount++;

      if (queryCount === 1) {
        return [[{
          lat: -6.97,
          lng: 107.63,
          radius_m: 50,
          window_open: new Date(Date.now() - hour).toISOString(),
          window_close: new Date(Date.now() + hour).toISOString(),
        }]];
      }

      if (queryCount === 2) return [[]];

      insertAttempted = true;
      throw new Error('simulated insert failure');
    },
    async commit() {
      committed = true;
    },
    async rollback() {
      rolledBack = true;
    },
    release() {
      released = true;
    },
    destroy() {},
  };

  const handler = createAttendanceHandler({
    pool: {
      getConnection: async () => connection,
    },
    photoStore: {
      async put(buffer, mimeType) {
        storedFiles.set('private-photo-key', { buffer, mimeType });
        return 'private-photo-key';
      },
      async remove(key) {
        removedKey = key;
        storedFiles.delete(key);
      },
    },
  });

  const req = {
    user: { id: ids.budi },
    params: { id: '1' },
    get: (name) => name === 'Idempotency-Key' ? newKey() : undefined,
    body: {
      latitude: '-6.97',
      longitude: '107.63',
      accuracy: '5',
      is_mocked: 'false',
    },
    file: { buffer: jpeg },
  };

  const res = {
    status() {
      return this;
    },
    json() {
      return this;
    },
  };

  await handler(req, res, (error) => {
    forwardedError = error;
  });

  assert.equal(insertAttempted, true);
  assert.equal(committed, false);
  assert.equal(removedKey, 'private-photo-key');
  assert.equal(storedFiles.size, 0);
  assert.equal(forwardedError?.message, 'simulated insert failure');
  assert.equal(rolledBack, true);
  assert.equal(released, true);
});
