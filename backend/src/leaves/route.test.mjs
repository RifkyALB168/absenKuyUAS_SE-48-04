import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { after, before, beforeEach, test } from 'node:test';

import multer from 'multer';

import { registerAttendanceRoute } from '../attendance/route.mjs';
import { authenticate } from '../auth/auth.middleware.mjs';
import { registerHistoryRoutes } from '../history/route.mjs';
import { anonymizeUser, purgeExpiredEvidence } from '../privacy/deletion.service.mjs';
import { createRecapRouter } from '../recap/route.mjs';
import { startApi, useMysql } from '../testing/api-harness.mjs';
import { createLeavesRouter, createSubmitHandler } from './route.mjs';

const ids = { arif: 1, budi: 2, citra: 3, dewi: 4 };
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
  async get(key) {
    if (!key) throw new Error('ID file tidak valid');
    return files.get(key) ?? null;
  },
  remove: async (key) => files.delete(key),
};

before(async () => {
  api = await startApi({
    users: ids,
    mount: (app, pool) => {
      const deps = { authenticate, multer, pool, photoStore };
      registerAttendanceRoute(app, deps);
      registerHistoryRoutes(app, deps);
      app.use(createRecapRouter(deps));
      app.use(createLeavesRouter(deps));
    },
  });
});

after(() => api?.stop());

// Arif Pengurus UKM A, Budi dan Dewi Anggota UKM A, Citra Pengurus UKM B.
// Kegiatan 1 sedang dibuka, 2 sudah ditutup, 3 dibatalkan.
beforeEach(async () => {
  files.clear();
  for (const table of ['leave_requests', 'attendances', 'events', 'memberships']) {
    await api.pool.query(`DELETE FROM ${table}`);
  }
  for (const [user, group, role] of [
    [ids.arif, 1, 'pengurus_ukm'],
    [ids.budi, 1, 'user'],
    [ids.dewi, 1, 'user'],
    [ids.citra, 2, 'pengurus_ukm'],
  ]) {
    await api.pool.execute(
      `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
       VALUES (?, ?, ?, 'active', ?)`,
      [user, group, role, utc(-100)],
    );
  }
  for (const [id, open, close, status] of [
    [1, -1, 1, 'published'],
    [2, -3, -2, 'published'],
    [3, -1, 1, 'cancelled'],
  ]) {
    await api.pool.execute(
      `INSERT INTO events (id, group_id, title, schedule, window_open,
         window_close, lat, lng, radius_m, status, creator_id)
       VALUES (?, 1, ?, ?, ?, ?, -6.97, 107.63, 50, ?, 1)`,
      [id, `Kegiatan ${id}`, utc(open), utc(open), utc(close), status],
    );
  }
});

const newKey = () => randomBytes(16).toString('hex');

function submit(name, options = {}) {
  const {
    event = 1, type = 'sakit', reason = 'Demam', file = jpeg, key = newKey(),
  } = options;
  const body = new FormData();
  body.set('type', type);
  body.set('reason', reason);
  if (file) body.set('evidence', new Blob([file]), 'surat.jpg');
  return api.call(name, `/events/${event}/leaves`, {
    method: 'POST', body, headers: { 'Idempotency-Key': key },
  });
}

function attend(name) {
  const body = new FormData();
  body.set('latitude', '-6.97');
  body.set('longitude', '107.63');
  body.set('accuracy', '5');
  body.set('is_mocked', 'false');
  body.set('photo', new Blob([jpeg]), 'selfie.jpg');
  return api.call(name, '/events/1/attendances', {
    method: 'POST', body, headers: { 'Idempotency-Key': newKey() },
  });
}

const decide = (name, id, status) =>
  api.call(name, `/leaves/${id}`, { method: 'PATCH', body: { status } });

async function statusInRecap() {
  const { body } = await api.call('arif', '/events/1/attendances');
  return body.data.participants.find((p) => p.name === 'budi').status;
}

async function history() {
  return (await api.call('budi', '/attendances/me')).body.data;
}

test('pengajuan, keputusan, riwayat, dan rekap memakai status yang sama', async () => {
  const sent = await submit('budi', { reason: ' Demam tinggi ' });
  assert.equal(sent.status, 201);
  assert.equal(sent.body.data.status, 'izin_pending');
  assert.equal(await statusInRecap(), 'izin_pending');
  assert.equal((await history())[0].status, 'izin_pending');

  const { body } = await api.call('arif', '/groups/1/leaves');
  assert.equal(body.data.length, 1);
  const [leave] = body.data;
  assert.equal(leave.id, sent.body.data.id);
  assert.equal(leave.reason, 'Demam tinggi');
  assert.equal(leave.type, 'sakit');
  assert.equal(leave.name, 'budi');
  assert.equal(leave.event_title, 'Kegiatan 1');
  assert.ok(Math.abs(Date.parse(leave.submitted_at) - Date.now()) < 5000);
  assert.equal(JSON.stringify(body).includes('rahasia'), false);

  const decided = await decide('arif', leave.id, 'izin_disetujui');
  assert.equal(decided.status, 200);
  assert.equal(await statusInRecap(), 'izin_disetujui');
  const [item] = await history();
  assert.equal(item.status, 'izin_disetujui');
  assert.equal(item.lat, null);

  const again = await decide('arif', leave.id, 'izin_ditolak');
  assert.equal(again.status, 409);
  assert.equal(await statusInRecap(), 'izin_disetujui');
  const [[row]] = await api.pool.query('SELECT decided_by FROM leave_requests');
  assert.equal(row.decided_by, ids.arif);
});

test('bukti dan keputusan hanya untuk Pengurus UKM kegiatan', async () => {
  const { id } = (await submit('budi')).body.data;
  for (const name of ['budi', 'dewi', 'citra']) {
    assert.equal((await api.call(name, '/groups/1/leaves')).status, 403);
    assert.equal((await api.call(name, `/leaves/${id}/evidence`)).status, 403);
    assert.equal((await decide(name, id, 'izin_disetujui')).status, 403);
  }
  assert.equal((await api.call(null, `/leaves/${id}/evidence`)).status, 401);
  assert.equal((await decide('arif', 999, 'izin_disetujui')).status, 403);
  assert.equal((await decide('arif', id, 'hadir')).status, 400);
  assert.equal(await statusInRecap(), 'izin_pending');

  const evidence = await api.fetch('arif', `/leaves/${id}/evidence`);
  assert.equal(evidence.headers.get('content-type'), 'image/jpeg');
  assert.equal(evidence.headers.get('cache-control'), 'private, no-store');
  assert.deepEqual(Buffer.from(await evidence.arrayBuffer()), jpeg);

  // Pengaju melihat buktinya sendiri lewat riwayat, anggota lain tidak.
  const [{ id: attendanceId }] = await history();
  const own = await api.fetch('budi', `/attendances/${attendanceId}/photo`);
  assert.equal(own.status, 200);
  const other = await api.fetch('dewi', `/attendances/${attendanceId}/photo`);
  assert.equal(other.status, 403);

  await api.pool.query("UPDATE memberships SET status = 'inactive' WHERE user_id = 1");
  assert.equal((await api.call('arif', `/leaves/${id}/evidence`)).status, 403);
});

test('pengajuan yang tidak sah ditolak tanpa meninggalkan file', async () => {
  const cases = [
    [{ reason: '  ' }, 422, 'INVALID_REASON'],
    [{ reason: 'a'.repeat(201) }, 422, 'INVALID_REASON'],
    [{ type: 'bolos' }, 400, 'INVALID_REQUEST'],
    [{ key: 'x' }, 400, 'INVALID_REQUEST'],
    [{ file: null }, 400, 'INVALID_EVIDENCE'],
    [{ file: Buffer.from('%PDF-1.7 bukan gambar') }, 400, 'INVALID_EVIDENCE'],
    [{ file: Buffer.concat([jpeg, Buffer.alloc(2 * 1024 * 1024)]) }, 400, 'INVALID_EVIDENCE'],
    [{ event: 2 }, 422, 'LEAVE_CLOSED'],
    [{ event: 3 }, 403, 'FORBIDDEN'],
    [{ event: 999 }, 403, 'FORBIDDEN'],
  ];
  for (const [options, status, code] of cases) {
    const res = await submit('budi', options);
    assert.deepEqual([res.status, res.body.code], [status, code]);
  }
  assert.equal((await submit('citra')).status, 403);
  assert.equal(files.size, 0);
  // 200 emoji tetap di dalam batas.
  assert.equal((await submit('budi', { reason: '🤒'.repeat(200) })).status, 201);
});

test('kiriman ulang dengan kunci sama tidak membuat pengajuan kedua', async () => {
  const key = newKey();
  const first = await submit('budi', { key });
  const retry = await submit('budi', { key });
  assert.equal(retry.status, 200);
  assert.deepEqual(retry.body, first.body);
  const other = await submit('budi');
  assert.deepEqual([other.status, other.body.code], [409, 'LEAVE_EXISTS']);
  assert.equal(files.size, 1);
});

test('presensi mengganti izin, dan izin tidak mengganti presensi', async () => {
  const { id } = (await submit('budi')).body.data;
  assert.equal((await attend('budi')).status, 201);
  assert.equal(await statusInRecap(), 'hadir');
  assert.equal((await history()).length, 1);
  assert.equal((await api.call('arif', '/groups/1/leaves')).body.data.length, 0);
  assert.equal((await decide('arif', id, 'izin_disetujui')).status, 409);
  assert.equal(await statusInRecap(), 'hadir');

  assert.equal((await attend('budi')).body.code, 'ALREADY_ATTENDED');
  assert.equal((await submit('budi')).body.code, 'ALREADY_ATTENDED');
});

test('keputusan dan pengajuan serentak hanya berlaku sekali', { skip: !useMysql }, async () => {
  const sent = await Promise.all([submit('budi'), submit('budi')]);
  assert.deepEqual(sent.map((r) => r.status).sort(), [201, 409]);
  const id = sent.find((r) => r.status === 201).body.data.id;
  const results = await Promise.all([
    decide('arif', id, 'izin_disetujui'),
    decide('arif', id, 'izin_ditolak'),
  ]);
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 409]);
});

test('bukti izin dihapus ketika INSERT leave_requests gagal', async () => {
  const storedFiles = new Map();
  const requestId = randomBytes(16).toString('hex');

  let removedKey;
  let insertCount = 0;
  let rolledBack = false;
  let released = false;

  const connection = {
    async beginTransaction() {},

    async execute(sql) {
      if (/SELECT DATE_FORMAT/i.test(sql)) {
        return [[{
          window_close: new Date(Date.now() + hour).toISOString(),
        }]];
      }

      if (/SELECT l\.id/i.test(sql)) {
        return [[]];
      }

      if (/INSERT INTO attendances/i.test(sql)) {
        insertCount++;
        return [{ insertId: 123, affectedRows: 1 }];
      }

      if (/INSERT INTO leave_requests/i.test(sql)) {
        insertCount++;
        throw new Error('simulated leave insert failure');
      }

      throw new Error(`Unexpected query: ${sql}`);
    },

    async commit() {
      throw new Error('commit tidak seharusnya dijalankan');
    },

    async rollback() {
      rolledBack = true;
    },

    release() {
      released = true;
    },

    destroy() {},
  };

  const handler = createSubmitHandler({
    pool: {
      getConnection: async () => connection,
    },
    photoStore: {
      async put(buffer, mimeType) {
        storedFiles.set('private-evidence-key', { buffer, mimeType });
        return 'private-evidence-key';
      },

      async remove(key) {
        removedKey = key;
        storedFiles.delete(key);
      },
    },
  });

  const req = {
    params: { id: '1' },
    user: { id: ids.budi },
    get: () => requestId,
    body: { type: 'sakit', reason: 'Demam' },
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

  await assert.rejects(
    handler(req, res),
    /simulated leave insert failure/,
  );

  assert.equal(insertCount, 2);
  assert.equal(removedKey, 'private-evidence-key');
  assert.equal(storedFiles.size, 0);
  assert.equal(rolledBack, true);
  assert.equal(released, true);
});

test('retensi menghapus bukti izin peserta yang akhirnya hadir', async () => {
  const { body } = await submit('budi');
  assert.equal((await attend('budi')).status, 201);
  assert.equal(files.size, 2);

  const now = new Date(Date.now() + 181 * 24 * hour);
  const purge = () => purgeExpiredEvidence({ pool: api.pool, photoStore, now });
  assert.deepEqual(await purge(), { purged: 1, failed: 0 });
  assert.equal(files.size, 0);
  assert.deepEqual(await purge(), { purged: 0, failed: 0 });

  const evidence = await api.call('arif', `/leaves/${body.data.id}/evidence`);
  assert.equal(evidence.status, 404);
  assert.equal(await statusInRecap(), 'hadir');
});

test('penghapusan akun menghapus selfie dan bukti izin', async () => {
  if (!useMysql) await api.pool.query('CREATE TABLE auth_tokens (user_id INTEGER)');
  await submit('dewi');
  assert.equal((await attend('dewi')).status, 201);
  await submit('budi');
  assert.equal(files.size, 3);

  await anonymizeUser(api.pool, photoStore, ids.dewi, new Date());
  assert.equal(files.size, 1, 'hanya bukti milik akun lain yang tersisa');
});
