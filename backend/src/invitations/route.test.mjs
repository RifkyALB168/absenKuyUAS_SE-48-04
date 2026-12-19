import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import { authenticate } from '../auth/auth.middleware.mjs';
import { startApi, useMysql } from '../testing/api-harness.mjs';
import {
  createInvitationsRouter,
  invitationDays,
  maxInvitationsPerHour,
} from './route.mjs';

const ids = { arif: 1, budi: 2, citra: 3, dewi: 4 };

let api;
let outbox;
let mailerFails;

before(async () => {
  api = await startApi({
    users: ids,
    mount: (app, pool) =>
      app.use(
        createInvitationsRouter({
          authenticate,
          pool,
          sendInvitation: async (mail) => {
            if (mailerFails) throw new Error('SMTP mati');
            outbox.push(mail);
          },
        }),
      ),
  });
});

// Arif Pengurus UKM A dan Anggota UKM B. Citra Pengurus UKM B.
beforeEach(async () => {
  outbox = [];
  mailerFails = false;
  await api.pool.query('DELETE FROM group_invitations');
  await api.pool.query('DELETE FROM memberships');
  await api.pool.query("UPDATE user_groups SET status = 'active' WHERE id = 1");
  await api.pool.query(
    "UPDATE users SET email_verified_at = '2026-01-01 00:00:00'",
  );
  await api.pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (1, 1, 'pengurus_ukm', 'active', NOW()),
            (1, 2, 'user', 'active', NOW()),
            (3, 2, 'pengurus_ukm', 'active', NOW())`,
  );
});

after(() => api?.stop());

const invite = (email, { by = 'arif', groupId = 1 } = {}) =>
  api.call(by, `/groups/${groupId}/invitations`, {
    method: 'POST',
    body: { email },
  });
const accept = (name, token) =>
  api.call(name, '/invitations/accept', { method: 'POST', body: { token } });
const preview = (name, token) =>
  api.call(name, '/invitations/preview', { method: 'POST', body: { token } });
const revoke = (name, id, groupId = 1) =>
  api.call(name, `/groups/${groupId}/invitations/${id}`, { method: 'DELETE' });

async function inviteBudi() {
  const res = await invite('budi@contoh.test');
  assert.equal(res.status, 201);
  return { id: res.body.data.id, token: outbox.at(-1).token };
}

async function memberships(userId, groupId = 1) {
  const [rows] = await api.pool.execute(
    'SELECT role, status FROM memberships WHERE user_id = ? AND group_id = ?',
    [userId, groupId],
  );
  return rows.map((row) => ({ ...row }));
}

const statuses = async () =>
  (await api.call('arif', '/groups/1/invitations')).body.data.map(
    (item) => item.status,
  );

test('undangan sah membentuk satu keanggotaan dan hanya berlaku sekali', async () => {
  const { token } = await inviteBudi();
  assert.equal(outbox[0].to, 'budi@contoh.test');
  assert.equal(outbox[0].groupName, 'UKM A');

  const shown = await preview('budi', token);
  assert.equal(shown.status, 200);
  assert.equal(shown.body.data.group_name, 'UKM A');
  assert.equal(shown.body.data.invited_by, 'arif');
  assert.deepEqual(await memberships(ids.budi), []);

  const accepted = await accept('budi', token);
  assert.equal(accepted.status, 200);
  assert.deepEqual(accepted.body.data, { group_id: 1, group_name: 'UKM A' });
  assert.deepEqual(await memberships(ids.budi), [
    { role: 'user', status: 'active' },
  ]);

  const again = await accept('budi', token);
  assert.equal(again.status, 410);
  assert.equal(again.body.code, 'INVITATION_USED');
  assert.deepEqual(await statuses(), ['accepted']);
});

test('email dinormalisasi dan masa berlaku 7 hari', async () => {
  const before = Date.now();
  const res = await invite('  BUDI@Contoh.test ');
  assert.equal(res.status, 201);
  assert.equal(res.body.data.email, 'budi@contoh.test');
  assert.equal(invitationDays, 7);
  const lifetime = Date.parse(res.body.data.expires_at) - before;
  assert.ok(Math.abs(lifetime - 7 * 24 * 3600 * 1000) < 5000);
  // Nilai yang dibaca ulang dari database harus sama persis.
  const list = await api.call('arif', '/groups/1/invitations');
  assert.deepEqual(list.body.data, [res.body.data]);
});

test('token tidak disimpan maupun dikirim ke Pengurus', async () => {
  const { token } = await inviteBudi();
  const [rows] = await api.pool.query('SELECT * FROM group_invitations');
  const list = await api.call('arif', '/groups/1/invitations');
  assert.equal(JSON.stringify([rows, list.body]).includes(token), false);
  assert.equal('token_hash' in list.body.data[0], false);
});

test('akun lain ditolak tanpa melihat nama UKM', async () => {
  const { token } = await inviteBudi();
  for (const res of [await accept('dewi', token), await preview('dewi', token)]) {
    assert.equal(res.status, 403);
    assert.equal(res.body.code, 'INVITATION_WRONG_ACCOUNT');
    assert.equal(JSON.stringify(res.body).includes('UKM A'), false);
  }
  assert.deepEqual(await memberships(ids.dewi), []);
  assert.equal((await accept('budi', token)).status, 200);
});

test('email belum terverifikasi ditolak', async () => {
  const { token } = await inviteBudi();
  await api.pool.query('UPDATE users SET email_verified_at = NULL WHERE id = 2');
  const res = await accept('budi', token);
  assert.equal(res.status, 403);
  assert.equal(res.body.code, 'EMAIL_NOT_VERIFIED');
  assert.deepEqual(await memberships(ids.budi), []);
});

test('undangan kedaluwarsa, dicabut, dan UKM nonaktif ditolak', async () => {
  const first = await inviteBudi();
  await api.pool.query(
    "UPDATE group_invitations SET expires_at = '2026-01-01 00:00:00'",
  );
  assert.equal((await accept('budi', first.token)).body.code, 'INVITATION_EXPIRED');
  assert.deepEqual(await statuses(), ['expired']);

  const second = await inviteBudi();
  assert.equal((await revoke('arif', second.id)).status, 200);
  assert.equal((await revoke('arif', second.id)).status, 200);
  assert.equal((await accept('budi', second.token)).body.code, 'INVITATION_REVOKED');

  const third = await inviteBudi();
  await api.pool.query("UPDATE user_groups SET status = 'inactive' WHERE id = 1");
  assert.equal((await accept('budi', third.token)).body.code, 'GROUP_INACTIVE');
  assert.deepEqual(await memberships(ids.budi), []);
});

test('undangan ulang membatalkan undangan sebelumnya', async () => {
  const first = await inviteBudi();
  const second = await inviteBudi();
  assert.deepEqual(await statuses(), ['pending', 'revoked']);
  assert.equal((await accept('budi', first.token)).status, 410);
  assert.equal((await accept('budi', second.token)).status, 200);
});

test('token rusak atau tidak dikenal ditolak', async () => {
  for (const token of [undefined, 'abc', 'f'.repeat(64), { a: 1 }]) {
    const res = await accept('budi', token);
    assert.equal(res.status, 404);
    assert.equal(res.body.code, 'INVITATION_NOT_FOUND');
  }
});

test('hanya Pengurus UKM tersebut yang mengelola undangan', async () => {
  const { id, token } = await inviteBudi();
  for (const [name, groupId] of [
    ['budi', 1], // bukan anggota
    ['citra', 1], // Pengurus UKM B
    ['arif', 2], // Anggota UKM B
  ]) {
    assert.equal((await invite('x@y.test', { by: name, groupId })).status, 403);
    assert.equal((await revoke(name, id, groupId)).status, 403);
    assert.equal(
      (await api.call(name, `/groups/${groupId}/invitations`)).status,
      403,
    );
  }
  // Pengurus UKM B tidak dapat mencabut undangan UKM A lewat path UKM B.
  assert.equal((await revoke('citra', id, 2)).status, 404);
  assert.equal((await api.call(null, '/groups/1/invitations')).status, 401);
  assert.equal((await accept(null, token)).status, 401);
  assert.equal((await accept('budi', token)).status, 200);
});

test('anggota aktif dan email tidak valid ditolak', async () => {
  const { id, token } = await inviteBudi();
  await accept('budi', token);
  const member = await invite('budi@contoh.test');
  assert.equal(member.status, 409);
  assert.equal(member.body.code, 'ALREADY_MEMBER');
  assert.equal((await revoke('arif', id)).status, 409);

  for (const email of [undefined, '', 'bukan-email', 'a b@c.test', 5]) {
    const res = await invite(email);
    assert.equal(res.status, 400);
    assert.ok(res.body.errors.email);
  }
});

test('mantan Pengurus yang diundang kembali hanya menjadi Anggota', async () => {
  await api.pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status)
     VALUES (2, 1, 'pengurus_ukm', 'inactive')`,
  );
  const { token } = await inviteBudi();
  assert.equal((await accept('budi', token)).status, 200);
  assert.deepEqual(await memberships(ids.budi), [
    { role: 'user', status: 'active' },
  ]);
});

test('email gagal terkirim tidak meninggalkan atau mencabut undangan', async () => {
  const { token } = await inviteBudi();
  mailerFails = true;
  const res = await invite('budi@contoh.test');
  assert.equal(res.status, 503);
  assert.equal(res.body.code, 'EMAIL_UNAVAILABLE');
  assert.deepEqual(await statuses(), ['pending']);
  assert.equal((await accept('budi', token)).status, 200);
});

test('jumlah undangan per jam dibatasi', async () => {
  for (let i = 0; i < maxInvitationsPerHour; i += 1) {
    assert.equal((await invite(`a${i}@contoh.test`)).status, 201);
  }
  assert.equal((await invite('lebih@contoh.test')).status, 429);
  assert.equal(outbox.length, maxInvitationsPerHour);
});

test(
  'penerimaan serentak hanya berhasil sekali',
  { skip: useMysql ? false : 'Butuh MySQL untuk transaksi serentak' },
  async () => {
    const { token } = await inviteBudi();
    const results = await Promise.all(
      Array.from({ length: 5 }, () => accept('budi', token)),
    );
    assert.deepEqual(
      results.map((res) => res.status).sort(),
      [200, 410, 410, 410, 410],
    );
    assert.equal((await memberships(ids.budi)).length, 1);
  },
);
