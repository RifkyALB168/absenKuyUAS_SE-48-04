import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import { authenticate } from '../auth/auth.middleware.mjs';
import { startApi } from '../testing/api-harness.mjs';
import { createGroupsRouter } from './route.mjs';

const ids = { arif: 1, budi: 2, citra: 3, dewi: 4 };
const groups = { a: 1, b: 2, nonaktif: 3 };

let api;

before(async () => {
  api = await startApi({
    users: ids,
    mount: (app, pool) =>
      app.use('/groups', createGroupsRouter({ authenticate, pool })),
  });
});

// Arif: Pengurus UKM A sekaligus Anggota UKM B (contoh PRD bagian 2).
beforeEach(async () => {
  await api.pool.query('DELETE FROM memberships');
  await api.pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (1, 1, 'pengurus_ukm', 'active', NOW()),
            (1, 2, 'user', 'active', NOW()),
            (1, 3, 'pengurus_ukm', 'active', NOW()),
            (2, 1, 'user', 'active', NOW()),
            (3, 2, 'pengurus_ukm', 'active', NOW()),
            (3, 1, 'pengurus_ukm', 'active', NOW()),
            (4, 1, 'user', 'pending', NULL)`,
  );
});

after(() => api?.stop());

const call = (...args) => api.call(...args);

const revoke = (name, groupId, userId, body = { status: 'inactive' }) =>
  call(name, `/groups/${groupId}/members/${userId}`, { method: 'PATCH', body });

async function membershipStatus(groupId, userId) {
  const [[row]] = await api.pool.execute(
    'SELECT status FROM memberships WHERE group_id = ? AND user_id = ?',
    [groupId, userId],
  );
  return row?.status;
}

test('daftar UKM memuat dua UKM dengan peran masing-masing', async () => {
  const res = await call('arif', '/groups');
  assert.equal(res.status, 200);
  assert.deepEqual(
    res.body.data.map((g) => [g.id, g.role, g.member_count]),
    [
      [groups.a, 'pengurus_ukm', 3],
      [groups.b, 'user', 2],
    ],
  );
});

test('akun tanpa keanggotaan aktif mendapat daftar kosong', async () => {
  const res = await call('dewi', '/groups');
  assert.equal(res.status, 200);
  assert.deepEqual(res.body.data, []);
});

test('permintaan tanpa sesi ditolak', async () => {
  assert.equal((await call(null, '/groups')).status, 401);
  assert.equal((await call(null, '/groups/1/members')).status, 401);
});

test('Pengurus melihat anggota aktif UKM yang dikelola', async () => {
  const res = await call('arif', `/groups/${groups.a}/members`);
  assert.equal(res.status, 200);
  assert.deepEqual(
    res.body.data.map((m) => m.name),
    ['arif', 'citra', 'budi'],
  );
  assert.equal('password_hash' in res.body.data[0], false);
});

test('daftar anggota ditolak untuk bukan Pengurus UKM tersebut', async () => {
  for (const [name, groupId] of [
    ['budi', groups.a], // Anggota biasa
    ['arif', groups.b], // Pengurus UKM A, Anggota UKM B
    ['arif', groups.nonaktif],
    ['arif', 999],
  ]) {
    const res = await call(name, `/groups/${groupId}/members`);
    assert.equal(res.status, 403, `${name} pada UKM ${groupId}`);
    assert.equal(res.body.code, 'FORBIDDEN');
    assert.equal('data' in res.body, false);
  }
});

test('pencabutan anggota berlaku langsung dan aman diulang', async () => {
  assert.equal((await revoke('arif', groups.a, ids.budi)).status, 200);
  assert.equal(await membershipStatus(groups.a, ids.budi), 'inactive');
  assert.deepEqual((await call('budi', '/groups')).body.data, []);
  assert.equal((await revoke('arif', groups.a, ids.budi)).status, 200);
});

test('Pengurus tidak dapat mencabut anggota UKM lain', async () => {
  assert.equal((await revoke('arif', groups.b, ids.arif)).status, 403);
  assert.equal(await membershipStatus(groups.b, ids.arif), 'active');
});

test('akses Pengurus tidak dapat dicabut lewat API', async () => {
  for (const userId of [ids.citra, ids.arif]) {
    assert.equal((await revoke('arif', groups.a, userId)).status, 403);
    assert.equal(await membershipStatus(groups.a, userId), 'active');
  }
});

test('status selain inactive, anggota asing, dan ID rusak ditolak', async () => {
  for (const body of [{ status: 'active' }, { role: 'pengurus_ukm' }, undefined]) {
    const res = await call('arif', `/groups/${groups.a}/members/${ids.budi}`, {
      method: 'PATCH',
      body,
    });
    assert.equal(res.status, 400);
  }
  assert.equal(await membershipStatus(groups.a, ids.budi), 'active');
  assert.equal((await revoke('arif', groups.a, 999)).status, 404);
  assert.equal((await revoke('arif', groups.a, ids.dewi)).status, 404);
  assert.equal((await revoke('arif', groups.a, 'abc')).status, 400);
  assert.equal((await call('arif', '/groups/abc/members')).status, 400);
});

test('hak Pengurus yang dicabut Admin berlaku pada permintaan berikutnya', async () => {
  assert.equal((await call('arif', '/groups/1/members')).status, 200);
  await api.pool.query(
    "UPDATE memberships SET status = 'inactive' WHERE user_id = 1 AND group_id = 1",
  );
  assert.equal((await call('arif', '/groups/1/members')).status, 403);
  assert.equal((await revoke('arif', groups.a, ids.budi)).status, 403);
  assert.equal(await membershipStatus(groups.a, ids.budi), 'active');
});
