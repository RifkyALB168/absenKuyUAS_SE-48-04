import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import { hashRecoveryCode } from '../auth/auth.recovery.service.mjs';
import { startApi, useMysql } from '../testing/api-harness.mjs';
import { deletionApiRouter } from './deletion.routes.mjs';

let api;
const recoveryCode = 'kode-pemulihan-budi-test';

before(async () => {
  api = await startApi({
    users: { budi: 1 },
    mount: (app) => {
      app.use('/me', deletionApiRouter);
    },
  });

  if (!useMysql) {
    await api.pool.query(
      `CREATE TABLE account_deletion_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER, status TEXT, requested_at TEXT,
        confirmed_at TEXT, execute_after TEXT,
        cancelled_at TEXT, completed_at TEXT
      )`,
    );
  }
});

after(() => api?.stop());

beforeEach(async () => {
  await api.pool.query('DELETE FROM account_deletion_requests');
  await api.pool.query('DELETE FROM account_recovery_audit');
  await api.pool.query('DELETE FROM account_recovery_codes');

  await api.pool.execute(
    `INSERT INTO account_recovery_codes
       (user_id, code_hash, code_type, expires_at)
     VALUES (?, ?, 'personal', NULL)`,
    [1, hashRecoveryCode(recoveryCode)],
  );
});

test('permintaan hapus akun dengan kode pemulihan valid dijadwalkan', async () => {
  const beforeRequest = Date.now();

  const res = await api.call('budi', '/me/deletion-requests', {
    method: 'POST',
    body: { code: recoveryCode },
  });

  assert.equal(res.status, 201);
  assert.equal(res.body.data.status, 'scheduled');

  const executeAfter = new Date(res.body.data.executeAfter).getTime();
  const expectedDelay = 7 * 24 * 60 * 60 * 1000;

  assert.ok(executeAfter >= beforeRequest + expectedDelay - 2000);
  assert.ok(executeAfter <= Date.now() + expectedDelay + 2000);

  const [requests] = await api.pool.execute(
    `SELECT status FROM account_deletion_requests WHERE user_id = ?`,
    [1],
  );
  assert.equal(requests.length, 1);
  assert.equal(requests[0].status, 'scheduled');

  const [codes] = await api.pool.execute(
    `SELECT used_at FROM account_recovery_codes WHERE user_id = ?`,
    [1],
  );
  assert.ok(codes[0].used_at);

  const [audit] = await api.pool.execute(
    `SELECT action, reason FROM account_recovery_audit WHERE user_id = ?`,
    [1],
  );
  assert.equal(audit.length, 1);
  assert.equal(audit[0].action, 'consumed');
  assert.equal(audit[0].reason, 'account_deletion');
});

test('permintaan berulang mempertahankan jadwal dan menolak kode yang sudah dipakai', async () => {
  const existingDate = new Date(Date.now() + 5 * 24 * 60 * 60 * 1000);

  await api.pool.execute(
    `INSERT INTO account_deletion_requests
       (user_id, status, requested_at, execute_after)
     VALUES (?, 'scheduled', ?, ?)`,
    [1, new Date(), existingDate],
  );

  const res = await api.call('budi', '/me/deletion-requests', {
    method: 'POST',
    body: { code: recoveryCode },
  });

  assert.equal(res.status, 201);
  const storedDate = existingDate.toISOString().slice(0, 19).replace('T', ' ');
  const expectedDate = new Date(storedDate).getTime();

  assert.equal(
    new Date(res.body.data.executeAfter).getTime(),
    expectedDate,
  );

  const repeated = await api.call('budi', '/me/deletion-requests', {
    method: 'POST',
    body: { code: recoveryCode },
  });

  assert.equal(repeated.status, 400);
  assert.equal(repeated.body.code, 'INVALID_RECOVERY_CODE');

  const [requests] = await api.pool.execute(
    `SELECT id FROM account_deletion_requests WHERE user_id = ?`,
    [1],
  );
  assert.equal(requests.length, 1);
});
