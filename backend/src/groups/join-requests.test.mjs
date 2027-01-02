import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import { authenticate } from '../auth/auth.middleware.mjs';
import { createRetiredInvitationsRouter } from '../invitations/retired.mjs';
import { startApi, useMysql } from '../testing/api-harness.mjs';
import { createJoinRequestsRouter } from './join-requests.mjs';
import { createGroupsRouter } from './route.mjs';

const ids = { arif: 1, budi: 2, citra: 3, dewi: 4, eko: 5 };
const groups = { a: 1, b: 2, nonaktif: 3 };
const codes = { a: 'AAAA2222', b: 'BBBB3333', nonaktif: 'CCCC4444' };

let api;

before(async () => {
  api = await startApi({
    users: ids,
    mount: (app, pool) => {
      app.use(createJoinRequestsRouter({ authenticate, pool, limit: 1000 }));
      app.use('/groups', createGroupsRouter({ authenticate, pool }));
      app.use(createRetiredInvitationsRouter({ authenticate }));
    },
  });
});

// Arif Pengurus UKM A. Citra Pengurus UKM B. Budi, Dewi, dan Eko belum
// bergabung ke UKM mana pun.
beforeEach(async () => {
  await api.pool.query('DELETE FROM group_join_requests');
  await api.pool.query('DELETE FROM memberships');
  await api.pool.query("UPDATE users SET status = 'active'");
  await api.pool.query("UPDATE user_groups SET status = 'active' WHERE id IN (1, 2)");
  await api.pool.query("UPDATE user_groups SET status = 'inactive' WHERE id = 3");
  await api.pool.query('UPDATE user_groups SET join_code = NULL');
  for (const [key, id] of Object.entries(groups)) {
    await api.pool.execute('UPDATE user_groups SET join_code = ? WHERE id = ?', [
      codes[key],
      id,
    ]);
  }
  await api.pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (1, 1, 'pengurus_ukm', 'active', NOW()),
            (3, 2, 'pengurus_ukm', 'active', NOW())`,
  );
});

after(() => api?.stop());

const call = (...args) => api.call(...args);
const lookup = (name, code) =>
  call(name, '/groups/lookup-code', { method: 'POST', body: { code } });
const submit = (name, code) =>
  call(name, '/group-join-requests', { method: 'POST', body: { code } });
const decide = (name, groupId, requestId, status) =>
  call(name, `/groups/${groupId}/join-requests/${requestId}`, {
    method: 'PATCH',
    body: { status },
  });

async function membership(userId, groupId = groups.a) {
  const [rows] = await api.pool.execute(
    'SELECT role, status FROM memberships WHERE user_id = ? AND group_id = ?',
    [userId, groupId],
  );
  return rows.map((row) => ({ ...row }));
}

async function requestCount(groupId = groups.a) {
  const [[{ total }]] = await api.pool.execute(
    'SELECT COUNT(*) AS total FROM group_join_requests WHERE group_id = ?',
    [groupId],
  );
  return Number(total);
}

// ---- Kode UKM ----

test('Pengurus membaca kode UKM yang sama setiap kali', async () => {
  const first = await call('arif', `/groups/${groups.a}/join-code`);
  assert.equal(first.status, 200);
  assert.equal(first.body.data.join_code, codes.a);
  assert.equal(first.body.data.display_code, 'AAAA-2222');
  const again = await call('arif', `/groups/${groups.a}/join-code`);
  assert.equal(again.body.data.join_code, codes.a);
});

test('UKM tanpa kode dibuatkan sekali lalu tetap', async () => {
  await api.pool.query('UPDATE user_groups SET join_code = NULL WHERE id = 1');
  const first = (await call('arif', `/groups/${groups.a}/join-code`)).body.data;
  assert.match(first.join_code, /^[A-Z2-9]{8}$/);
  const again = (await call('arif', `/groups/${groups.a}/join-code`)).body.data;
  assert.equal(again.join_code, first.join_code);
});

test('kode UKM hanya untuk Pengurus UKM tersebut', async () => {
  for (const [name, groupId] of [
    ['budi', groups.a],
    ['citra', groups.a],
    ['arif', groups.b],
    ['arif', groups.nonaktif],
  ]) {
    const res = await call(name, `/groups/${groupId}/join-code`);
    assert.equal(res.status, 403, `${name} pada UKM ${groupId}`);
    assert.equal('data' in res.body, false);
  }
  assert.equal((await call(null, `/groups/${groups.a}/join-code`)).status, 401);
});

// ---- Lookup ----

test('lookup menampilkan nama UKM tanpa data anggota', async () => {
  const res = await lookup('budi', 'aaaa-2222');
  assert.equal(res.status, 200);
  assert.deepEqual(res.body.data, {
    group_id: groups.a,
    group_name: 'UKM A',
    description: null,
    is_member: false,
    request_status: null,
  });
  // Lookup tidak membuat permintaan.
  assert.equal(await requestCount(), 0);
});

test('kode salah dan UKM nonaktif dibedakan', async () => {
  for (const code of ['ZZZZ9999', 'salah', '', undefined]) {
    const res = await lookup('budi', code);
    assert.equal(res.status, 404, String(code));
    assert.equal(res.body.code, 'INVALID_JOIN_CODE');
  }
  const inactive = await lookup('budi', codes.nonaktif);
  assert.equal(inactive.status, 403);
  assert.equal(inactive.body.code, 'GROUP_INACTIVE');
  assert.equal((await submit('budi', codes.nonaktif)).status, 403);
  assert.equal(await requestCount(groups.nonaktif), 0);
});

test('lookup dan pengajuan memerlukan login', async () => {
  assert.equal((await lookup(null, codes.a)).status, 401);
  assert.equal((await submit(null, codes.a)).status, 401);
  assert.equal((await call(null, '/me/group-join-requests')).status, 401);
});

test('akun ditangguhkan ditolak', async () => {
  await api.pool.query("UPDATE users SET status = 'suspended' WHERE id = 5");
  assert.equal((await lookup('eko', codes.a)).status, 403);
  assert.equal((await submit('eko', codes.a)).status, 403);
});

// ---- Pengajuan ----

test('dua akun memakai kode yang sama dan mendapat permintaan masing-masing', async () => {
  const budi = await submit('budi', codes.a);
  const dewi = await submit('dewi', codes.a);
  assert.equal(budi.status, 201);
  assert.equal(dewi.status, 201);
  assert.notEqual(budi.body.data.id, dewi.body.data.id);
  assert.equal(budi.body.data.status, 'pending');
  assert.equal(budi.body.data.group_name, 'UKM A');
  assert.equal(await requestCount(), 2);
  // Kode tidak berubah setelah dipakai.
  const code = (await call('arif', `/groups/${groups.a}/join-code`)).body.data;
  assert.equal(code.join_code, codes.a);
});

test('pengajuan ulang saat pending tidak membuat duplikat', async () => {
  const first = await submit('budi', codes.a);
  const again = await submit('budi', codes.a);
  assert.equal(again.status, 200);
  assert.equal(again.body.data.id, first.body.data.id);
  assert.equal(await requestCount(), 1);
});

test('pending dan ditolak tidak memberi akses UKM', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  assert.deepEqual((await call('budi', '/groups')).body.data, []);
  assert.deepEqual(await membership(ids.budi), []);

  assert.equal((await decide('arif', groups.a, id, 'rejected')).status, 200);
  assert.deepEqual((await call('budi', '/groups')).body.data, []);
  assert.deepEqual(await membership(ids.budi), []);
});

test('status permintaan sendiri terlihat di /me/group-join-requests', async () => {
  await submit('budi', codes.a);
  await submit('budi', codes.b);
  await submit('dewi', codes.a);
  const res = await call('budi', '/me/group-join-requests');
  assert.equal(res.status, 200);
  assert.deepEqual(
    res.body.data.map((r) => [r.group_name, r.status]).sort(),
    [
      ['UKM A', 'pending'],
      ['UKM B', 'pending'],
    ],
  );
  assert.match(res.body.data[0].requested_at, /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$/);
});

test('anggota aktif yang memakai kode mendapat ALREADY_MEMBER', async () => {
  await api.pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (2, 1, 'user', 'active', NOW())`,
  );
  const res = await submit('budi', codes.a);
  assert.equal(res.status, 409);
  assert.equal(res.body.code, 'ALREADY_MEMBER');
  assert.equal((await lookup('budi', codes.a)).body.data.is_member, true);
  assert.equal(await requestCount(), 0);
});

test('akun Pengurus tidak dapat memakai kode UKM', async () => {
  for (const res of [await lookup('arif', codes.a), await submit('citra', codes.a)]) {
    assert.equal(res.status, 403);
    assert.equal(res.body.code, 'ANGGOTA_REQUIRED');
  }
  assert.equal(await requestCount(), 0);
});

test('pengajuan ulang setelah ditolak memakai baris yang sama', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  await decide('arif', groups.a, id, 'rejected');
  assert.equal((await lookup('budi', codes.a)).body.data.request_status, 'rejected');

  const again = await submit('budi', codes.a);
  assert.equal(again.status, 201);
  assert.equal(again.body.data.id, id);
  assert.equal(again.body.data.status, 'pending');
  assert.equal(await requestCount(), 1);
  assert.deepEqual(await membership(ids.budi), []);
});

test('akses yang dicabut tidak pulih hanya dengan kode', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  await decide('arif', groups.a, id, 'approved');
  await call('arif', `/groups/${groups.a}/members/${ids.budi}`, {
    method: 'PATCH',
    body: { status: 'inactive' },
  });

  const again = await submit('budi', codes.a);
  assert.equal(again.status, 201);
  assert.equal(again.body.data.status, 'pending');
  assert.deepEqual(await membership(ids.budi), [{ role: 'user', status: 'inactive' }]);
  assert.deepEqual((await call('budi', '/groups')).body.data, []);
});

// ---- Peninjauan Pengurus ----

test('Pengurus melihat permintaan menunggu dengan identitas pemohon', async () => {
  await submit('budi', codes.a);
  await submit('dewi', codes.a);
  await submit('budi', codes.b);
  const res = await call('arif', `/groups/${groups.a}/join-requests`);
  assert.equal(res.status, 200);
  assert.deepEqual(
    res.body.data.map((r) => [r.user_id, r.name, r.status]),
    [
      [ids.budi, 'budi', 'pending'],
      [ids.dewi, 'dewi', 'pending'],
    ],
  );
  assert.equal('password_hash' in res.body.data[0], false);
});

test('filter status dan status tidak dikenal', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  await decide('arif', groups.a, id, 'rejected');
  const pending = await call('arif', `/groups/${groups.a}/join-requests`);
  assert.deepEqual(pending.body.data, []);
  const rejected = await call('arif', `/groups/${groups.a}/join-requests?status=rejected`);
  assert.deepEqual(rejected.body.data.map((r) => r.id), [id]);
  const bad = await call('arif', `/groups/${groups.a}/join-requests?status=semua`);
  assert.equal(bad.status, 400);
});

test('persetujuan mengaktifkan satu keanggotaan Anggota', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  const res = await decide('arif', groups.a, id, 'approved');
  assert.equal(res.status, 200);
  assert.deepEqual(res.body.data, {
    id,
    group_id: groups.a,
    user_id: ids.budi,
    status: 'approved',
  });
  assert.deepEqual(await membership(ids.budi), [{ role: 'user', status: 'active' }]);
  const mine = (await call('budi', '/groups')).body.data;
  assert.deepEqual(mine.map((g) => [g.id, g.role]), [[groups.a, 'user']]);

  // Keputusan berulang aman dan tidak menambah keanggotaan.
  assert.equal((await decide('arif', groups.a, id, 'approved')).status, 200);
  assert.equal((await membership(ids.budi)).length, 1);
});

test('mantan Pengurus dengan akses nonaktif tetap akun Pengurus', async () => {
  await api.pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (4, 1, 'pengurus_ukm', 'inactive', NOW())`,
  );
  const res = await submit('dewi', codes.a);
  assert.equal(res.status, 403);
  assert.equal(res.body.code, 'ANGGOTA_REQUIRED');
  assert.equal(await requestCount(), 0);
  assert.deepEqual(await membership(ids.dewi), [{ role: 'pengurus_ukm', status: 'inactive' }]);
});

test('permintaan akun yang kemudian menjadi Pengurus tidak dapat disetujui', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  await api.pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (2, 2, 'pengurus_ukm', 'active', NOW())`,
  );
  const res = await decide('arif', groups.a, id, 'approved');
  assert.equal(res.status, 409);
  assert.equal(res.body.code, 'ANGGOTA_REQUIRED');
  assert.deepEqual(await membership(ids.budi), []);
});

test('keputusan yang bertentangan dengan keputusan sebelumnya ditolak', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  await decide('arif', groups.a, id, 'rejected');
  const res = await decide('arif', groups.a, id, 'approved');
  assert.equal(res.status, 409);
  assert.equal(res.body.code, 'REQUEST_ALREADY_DECIDED');
  assert.deepEqual(await membership(ids.budi), []);
});

test('Pengurus UKM lain tidak dapat meninjau atau memutuskan', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  // Citra Pengurus UKM B mencoba lewat UKM A dan lewat UKM miliknya.
  assert.equal((await call('citra', `/groups/${groups.a}/join-requests`)).status, 403);
  assert.equal((await decide('citra', groups.a, id, 'approved')).status, 403);
  assert.equal((await decide('citra', groups.b, id, 'approved')).status, 404);
  // Pemohon sendiri juga tidak dapat menyetujui.
  assert.equal((await decide('budi', groups.a, id, 'approved')).status, 403);
  assert.deepEqual(await membership(ids.budi), []);
});

test('pemohon yang ditangguhkan tidak dapat disetujui', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  await api.pool.query("UPDATE users SET status = 'suspended' WHERE id = 2");
  const res = await decide('arif', groups.a, id, 'approved');
  assert.equal(res.status, 409);
  assert.equal(res.body.code, 'ACCOUNT_INACTIVE');
  assert.deepEqual(await membership(ids.budi), []);
});

test('keputusan dan ID rusak ditolak', async () => {
  const { id } = (await submit('budi', codes.a)).body.data;
  for (const status of ['active', 'pending', undefined]) {
    assert.equal((await decide('arif', groups.a, id, status)).status, 400);
  }
  assert.equal((await decide('arif', groups.a, 'abc', 'approved')).status, 400);
  assert.equal((await decide('arif', groups.a, 999, 'approved')).status, 404);
});

// ---- Undangan email lama ----

test('endpoint undangan email lama mengarahkan ke kode UKM', async () => {
  for (const [method, path] of [
    ['POST', `/groups/${groups.a}/invitations`],
    ['GET', `/groups/${groups.a}/invitations`],
    ['POST', '/invitations/preview'],
    ['POST', '/invitations/accept'],
  ]) {
    const res = await call('arif', path, { method, body: method === 'POST' ? {} : undefined });
    assert.equal(res.status, 410, `${method} ${path}`);
    assert.equal(res.body.code, 'INVITATIONS_REPLACED');
  }
});

// ---- Batas percobaan ----

test('percobaan kode dibatasi per akun', async () => {
  const limited = await startApi({
    users: { budi: 2, dewi: 4 },
    mount: (app, pool) =>
      app.use(createJoinRequestsRouter({ authenticate, pool, limit: 3 })),
  });
  try {
    for (let i = 0; i < 3; i += 1) {
      assert.equal((await limited.call('budi', '/groups/lookup-code', {
        method: 'POST',
        body: { code: 'ZZZZ9999' },
      })).status, 404);
    }
    const blocked = await limited.call('budi', '/groups/lookup-code', {
      method: 'POST',
      body: { code: 'ZZZZ9999' },
    });
    assert.equal(blocked.status, 429);
    assert.equal(blocked.body.code, 'RATE_LIMIT_EXCEEDED');
    // Akun lain tidak ikut terblokir.
    const other = await limited.call('dewi', '/groups/lookup-code', {
      method: 'POST',
      body: { code: 'ZZZZ9999' },
    });
    assert.equal(other.status, 404);
  } finally {
    await limited.stop();
  }
});

// ---- Serentak (MySQL) ----

test(
  'persetujuan serentak menghasilkan satu keanggotaan',
  { skip: useMysql ? false : 'Butuh MySQL untuk transaksi serentak' },
  async () => {
    const { id } = (await submit('budi', codes.a)).body.data;
    const results = await Promise.all(
      Array.from({ length: 5 }, () => decide('arif', groups.a, id, 'approved')),
    );
    assert.deepEqual(results.map((r) => r.status), [200, 200, 200, 200, 200]);
    assert.equal((await membership(ids.budi)).length, 1);
  },
);

test(
  'pengajuan serentak menghasilkan satu permintaan',
  { skip: useMysql ? false : 'Butuh MySQL untuk transaksi serentak' },
  async () => {
    const results = await Promise.all(
      Array.from({ length: 5 }, () => submit('budi', codes.a)),
    );
    for (const res of results) assert.ok([200, 201].includes(res.status));
    assert.equal(results.filter((res) => res.status === 201).length, 1);
    assert.equal(await requestCount(), 1);
  },
);

test(
  'pengajuan ulang saat disetujui tidak mengembalikan anggota ke antrean',
  { skip: useMysql ? false : 'Butuh MySQL untuk transaksi serentak' },
  async () => {
    const { id } = (await submit('budi', codes.a)).body.data;
    const [approval, ...repeats] = await Promise.all([
      decide('arif', groups.a, id, 'approved'),
      ...Array.from({ length: 4 }, () => submit('budi', codes.a)),
    ]);
    assert.equal(approval.status, 200);
    for (const res of repeats) assert.ok([200, 409].includes(res.status));
    const [[request]] = await api.pool.query(
      'SELECT status FROM group_join_requests WHERE id = ' + Number(id),
    );
    assert.equal(request.status, 'approved');
    assert.deepEqual(await membership(ids.budi), [{ role: 'user', status: 'active' }]);
  },
);
