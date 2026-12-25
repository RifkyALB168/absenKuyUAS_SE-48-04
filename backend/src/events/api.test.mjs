import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import { authenticate } from '../auth/auth.middleware.mjs';
import { startApi } from '../testing/api-harness.mjs';
import { registerEventsRoutes } from './route.mjs';

const ids = { arif: 1, budi: 2, citra: 3, dewi: 4 };
const hour = 3600 * 1000;
const utc = (hours) =>
  new Date(Date.now() + hours * hour).toISOString().slice(0, 19).replace('T', ' ');
const iso = (hours) => new Date(Date.now() + hours * hour).toISOString();

let api;

before(async () => {
  api = await startApi({
    users: ids,
    mount: (app, pool) => {
      registerEventsRoutes(app, { authenticate, pool });
    },
  });
});

after(() => api?.stop());

// Arif Pengurus UKM A, Budi Anggota UKM A, Citra Pengurus UKM B, Dewi Anggota UKM B.
beforeEach(async () => {
  for (const table of ['events', 'memberships']) {
    await api.pool.query(`DELETE FROM ${table}`);
  }
  for (const [user, group, role] of [
    [ids.arif, 1, 'pengurus_ukm'],
    [ids.budi, 1, 'user'],
    [ids.citra, 2, 'pengurus_ukm'],
    [ids.dewi, 2, 'user'],
  ]) {
    await api.pool.execute(
      `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
       VALUES (?, ?, ?, 'active', ?)`,
      [user, group, role, utc(-100)],
    );
  }
});

function eventBody(overrides = {}) {
  return {
    title: 'Rapat Pleno UKM A',
    description: 'Pembahasan agenda',
    schedule: iso(0.5),
    window_open: iso(-1),
    window_close: iso(1),
    lat: -6.97,
    lng: 107.63,
    radius_m: 50,
    ...overrides,
  };
}

async function createAsArif(overrides = {}) {
  const res = await api.call('arif', '/groups/1/events', {
    method: 'POST',
    body: eventBody(overrides),
  });
  assert.equal(res.status, 201);
  return res.body.data;
}

test('kegiatan buatan Pengurus UKM A tampil untuk Anggota UKM A', async () => {
  const body = eventBody();
  const created = await api.call('arif', '/groups/1/events', {
    method: 'POST',
    body,
  });
  assert.equal(created.status, 201);
  const event = created.body.data;
  assert.equal(event.status, 'published');
  assert.equal(event.creator_id, ids.arif);
  assert.equal(event.group_id, 1);
  assert.equal(event.title, body.title);
  assert.equal(event.description, body.description);
  assert.equal(event.radius_m, 50);
  assert.ok(Math.abs(Date.parse(event.window_open) - Date.parse(body.window_open)) < 1000);
  assert.ok(Math.abs(Date.parse(event.window_close) - Date.parse(body.window_close)) < 1000);
  assert.ok(Number.isFinite(Date.parse(event.schedule)));
  assert.ok(Number.isFinite(Date.parse(event.created_at)));
  assert.ok(Number.isFinite(Date.parse(event.updated_at)));

  const list = await api.call('budi', '/groups/1/events');
  assert.equal(list.status, 200);
  assert.deepEqual(
    list.body.data.map((item) => item.id),
    [event.id],
  );
  assert.equal(list.body.data[0].title, body.title);

  const detail = await api.call('budi', `/events/${event.id}`);
  assert.equal(detail.status, 200);
  assert.equal(detail.body.data.id, event.id);
  assert.equal(detail.body.data.group_id, 1);
});

test('akses baca, buat, ubah, dan batal ditolak untuk akun tanpa hak', async () => {
  const event = await createAsArif();

  const budiCreate = await api.call('budi', '/groups/1/events', {
    method: 'POST',
    body: eventBody({ title: 'Tidak boleh' }),
  });
  assert.equal(budiCreate.status, 403);

  const budiPatch = await api.call('budi', `/events/${event.id}`, {
    method: 'PATCH',
    body: { title: 'Diubah anggota' },
  });
  assert.equal(budiPatch.status, 403);

  const citraList = await api.call('citra', '/groups/1/events');
  assert.equal(citraList.status, 403);

  const citraDetail = await api.call('citra', `/events/${event.id}`);
  assert.equal(citraDetail.status, 403);

  const citraPatch = await api.call('citra', `/events/${event.id}`, {
    method: 'PATCH',
    body: { title: 'Diubah pengurus UKM lain' },
  });
  assert.equal(citraPatch.status, 403);

  const [[row]] = await api.pool.query(
    'SELECT title, status, group_id FROM events WHERE id = ?',
    [event.id],
  );
  assert.deepEqual(
    { title: row.title, status: row.status, group_id: row.group_id },
    { title: 'Rapat Pleno UKM A', status: 'published', group_id: 1 },
  );
  const [[{ total }]] = await api.pool.query('SELECT COUNT(*) AS total FROM events');
  assert.equal(total, 1);
});

test('validasi radius dan jendela waktu menolak sebelum INSERT', async () => {
  const tooSmall = await api.call('arif', '/groups/1/events', {
    method: 'POST',
    body: eventBody({ radius_m: 29 }),
  });
  assert.equal(tooSmall.status, 400);
  assert.equal(tooSmall.body.code, 'RADIUS_TOO_SMALL');
  assert.equal(
    (await api.pool.query('SELECT COUNT(*) AS total FROM events'))[0][0].total,
    0,
  );

  const exact = await api.call('arif', '/groups/1/events', {
    method: 'POST',
    body: eventBody({ radius_m: 30 }),
  });
  assert.equal(exact.status, 201);
  assert.equal(exact.body.data.radius_m, 30);

  const windowClose = iso(1);
  const badSchedule = await api.call('arif', '/groups/1/events', {
    method: 'POST',
    body: eventBody({ window_open: windowClose, window_close: windowClose }),
  });
  assert.equal(badSchedule.status, 400);
  assert.equal(badSchedule.body.code, 'INVALID_SCHEDULE');
  assert.equal(
    (await api.pool.query('SELECT COUNT(*) AS total FROM events'))[0][0].total,
    1,
  );
});

test('kegiatan dibatalkan hilang dari daftar tetapi detailnya tetap terbaca', async () => {
  const event = await createAsArif();

  const cancelled = await api.call('arif', `/events/${event.id}`, {
    method: 'PATCH',
    body: { status: 'cancelled' },
  });
  assert.equal(cancelled.status, 200);
  assert.equal(cancelled.body.data.status, 'cancelled');
  assert.ok(Number.isFinite(Date.parse(cancelled.body.data.updated_at)));

  const list = await api.call('budi', '/groups/1/events');
  assert.equal(list.status, 200);
  assert.deepEqual(list.body.data, []);

  const detail = await api.call('budi', `/events/${event.id}`);
  assert.equal(detail.status, 200);
  assert.equal(detail.body.data.status, 'cancelled');
});

test('id kegiatan tidak dikenal menghasilkan 404 NOT_FOUND', async () => {
  const res = await api.call('budi', '/events/999');
  assert.equal(res.status, 404);
  assert.equal(res.body.code, 'NOT_FOUND');
});

test('anggota aktif tanpa email_verified_at tetap bisa mengakses events; user nonaktif tetap 403', async () => {
  await api.pool.execute('UPDATE users SET email_verified_at = NULL WHERE id = ?', [ids.arif]);

  const created = await api.call('arif', '/groups/1/events', {
    method: 'POST',
    body: eventBody(),
  });
  assert.equal(created.status, 201);

  const list = await api.call('arif', '/groups/1/events');
  assert.equal(list.status, 200);
  assert.deepEqual(
    list.body.data.map((item) => item.id),
    [created.body.data.id],
  );

  const detail = await api.call('arif', `/events/${created.body.data.id}`);
  assert.equal(detail.status, 200);
  assert.equal(detail.body.data.id, created.body.data.id);

  await api.pool.execute(`UPDATE users SET status = 'inactive' WHERE id = ?`, [ids.budi]);
  try {
    const inactiveList = await api.call('budi', '/groups/1/events');
    assert.equal(inactiveList.status, 403);
  } finally {
    await api.pool.execute(`UPDATE users SET status = 'active' WHERE id = ?`, [ids.budi]);
    await api.pool.execute(
      `UPDATE users SET email_verified_at = '2026-01-01 00:00:00' WHERE id = ?`,
      [ids.arif],
    );
  }
});

for (const status of ['pending', 'rejected']) {
  test(`keanggotaan ${status} ditolak pada daftar, detail, buat, dan ubah kegiatan`, async () => {
    const event = await createAsArif();
    await api.pool.execute(
      'UPDATE memberships SET status = ? WHERE user_id = ? AND group_id = 1',
      [status, ids.budi],
    );

    const list = await api.call('budi', '/groups/1/events');
    assert.equal(list.status, 403);

    const detail = await api.call('budi', `/events/${event.id}`);
    assert.equal(detail.status, 403);

    const create = await api.call('budi', '/groups/1/events', {
      method: 'POST',
      body: eventBody({ title: 'Tidak boleh' }),
    });
    assert.equal(create.status, 403);

    const patch = await api.call('budi', `/events/${event.id}`, {
      method: 'PATCH',
      body: { title: 'Diubah anggota' },
    });
    assert.equal(patch.status, 403);

    const [[row]] = await api.pool.query(
      'SELECT title, status, group_id FROM events WHERE id = ?',
      [event.id],
    );
    assert.deepEqual(
      { title: row.title, status: row.status, group_id: row.group_id },
      { title: 'Rapat Pleno UKM A', status: 'published', group_id: 1 },
    );
    const [[{ total }]] = await api.pool.query('SELECT COUNT(*) AS total FROM events');
    assert.equal(total, 1);
  });
}

test('pengurus UKM dengan keanggotaan pending ditolak sampai keanggotaan aktif', async () => {
  const event = await createAsArif();
  await api.pool.execute(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (?, 1, 'pengurus_ukm', 'pending', ?)`,
    [ids.citra, utc(-50)],
  );

  const listPending = await api.call('citra', '/groups/1/events');
  assert.equal(listPending.status, 403);

  const detailPending = await api.call('citra', `/events/${event.id}`);
  assert.equal(detailPending.status, 403);

  const createPending = await api.call('citra', '/groups/1/events', {
    method: 'POST',
    body: eventBody({ title: 'Tidak boleh' }),
  });
  assert.equal(createPending.status, 403);

  const patchPending = await api.call('citra', `/events/${event.id}`, {
    method: 'PATCH',
    body: { title: 'Diubah pengurus pending' },
  });
  assert.equal(patchPending.status, 403);

  await api.pool.execute(
    `UPDATE memberships SET status = 'active' WHERE user_id = ? AND group_id = 1`,
    [ids.citra],
  );

  const listActive = await api.call('citra', '/groups/1/events');
  assert.equal(listActive.status, 200);
  assert.deepEqual(
    listActive.body.data.map((item) => item.id),
    [event.id],
  );

  const createActive = await api.call('citra', '/groups/1/events', {
    method: 'POST',
    body: eventBody({ title: 'Kegiatan pengurus baru' }),
  });
  assert.equal(createActive.status, 201);
  assert.equal(createActive.body.data.creator_id, ids.citra);
});
