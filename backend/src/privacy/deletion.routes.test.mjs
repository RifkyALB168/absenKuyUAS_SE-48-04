import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import { startApi, useMysql } from '../testing/api-harness.mjs';
import { deletionApiRouter } from './deletion.routes.mjs';

let api;
const sent = [];

before(async () => {
  for (const key of ['SMTP_HOST', 'SMTP_PORT', 'SMTP_USER', 'SMTP_PASS']) {
    process.env[key] ??= 'tes';
  }
  process.env.APP_URL ??= 'http://localhost:3000';

  api = await startApi({
    users: { budi: 1 },
    mount: (app) => {
      app.locals.sendEmail = async (mail) => sent.push(mail);
      app.use('/me', deletionApiRouter);
    },
  });

  // Skema SQLite bawaan harness belum memuat tabel hapus akun.
  if (!useMysql) {
    await api.pool.query(
      `CREATE TABLE auth_tokens (id INTEGER PRIMARY KEY, user_id INTEGER,
        token_type TEXT, token_hash TEXT, expires_at TEXT, used_at TEXT,
        revoked_at TEXT)`,
    );
    await api.pool.query(
      `CREATE TABLE account_deletion_requests (id INTEGER PRIMARY KEY,
        user_id INTEGER, status TEXT, requested_at TEXT, confirmed_at TEXT,
        execute_after TEXT, cancelled_at TEXT, completed_at TEXT)`,
    );
  }
});

after(() => api?.stop());

beforeEach(async () => {
  sent.length = 0;
  await api.pool.query('DELETE FROM account_deletion_requests');
  await api.pool.query('DELETE FROM auth_tokens');
});

// Layar Hapus akun di Flutter hanya menerima 200 dan 201 sebagai sukses.
test('permintaan hapus akun baru dibalas 201 dan mengirim email', async () => {
  const res = await api.call('budi', '/me/deletion-requests', {
    method: 'POST',
    body: {},
  });

  assert.equal(res.status, 201);
  assert.equal(res.body.data.status, 'pending_confirmation');
  assert.equal(sent.length, 1);
  assert.equal(sent[0].to, 'budi@contoh.test');
});

test('permintaan yang sudah dijadwalkan dibalas 200 tanpa email', async () => {
  await api.pool.execute(
    `INSERT INTO account_deletion_requests
       (user_id, status, requested_at, execute_after)
     VALUES (1, 'scheduled', ?, ?)`,
    [new Date(), new Date(Date.now() + 7 * 24 * 3600 * 1000)],
  );

  const res = await api.call('budi', '/me/deletion-requests', {
    method: 'POST',
    body: {},
  });

  assert.equal(res.status, 200);
  assert.equal(res.body.data.status, 'scheduled');
  assert.equal(sent.length, 0);
});
