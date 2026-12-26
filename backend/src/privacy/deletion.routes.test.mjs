import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import {
  hashRecoveryCode,
  resetPasswordWithRecoveryCode,
} from '../auth/auth.recovery.service.mjs';
import { resetRateLimits } from '../auth/auth.rate-limit.mjs';
import { startApi, useMysql } from '../testing/api-harness.mjs';
import { deletionApiRouter, deletionPagesRouter } from './deletion.routes.mjs';
import { executeDueDeletions } from './deletion.service.mjs';

let api;
const recoveryCode = 'kode-pemulihan-budi-test';

before(async () => {
  api = await startApi({
    users: { budi: 1 },
    mount: (app) => {
      app.use('/me', deletionApiRouter);
      app.use(deletionPagesRouter);
    },
  });

  if (!useMysql) {
    await api.pool.query('CREATE TABLE auth_tokens (user_id INTEGER)');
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
  resetRateLimits();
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

  // Dibaca ulang karena MySQL membulatkan pecahan detik, MariaDB memotongnya.
  const [[stored]] = await api.pool.execute(
    'SELECT execute_after FROM account_deletion_requests WHERE user_id = ?',
    [1],
  );

  const res = await api.call('budi', '/me/deletion-requests', {
    method: 'POST',
    body: { code: recoveryCode },
  });

  assert.equal(res.status, 201);
  const expectedDate = new Date(stored.execute_after).getTime();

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

const requestDeletion = (code) => api.call('budi', '/me/deletion-requests', {
  method: 'POST',
  body: { code },
});

const submitPublicForm = (username, code) => fetch(`${api.baseUrl}/hapus-akun`, {
  method: 'POST',
  body: new URLSearchParams({ username, code }),
});

test('jadwal dapat dilihat lalu dibatalkan dari aplikasi', async () => {
  await requestDeletion(recoveryCode);

  const status = () => api.call('budi', '/me/deletion-requests');
  const cancel = () => api.call('budi', '/me/deletion-requests', { method: 'DELETE' });

  const scheduled = await status();
  assert.equal(scheduled.body.data.status, 'scheduled');
  assert.ok(scheduled.body.data.executeAfter);

  assert.equal((await cancel()).status, 200);
  assert.equal((await status()).body.data.status, 'none');
  assert.equal((await cancel()).status, 404);
});

test('kode kedaluwarsa atau dibatalkan tidak dapat menghapus akun', async () => {
  for (const column of ['expires_at', 'revoked_at']) {
    await api.pool.execute(
      `UPDATE account_recovery_codes
       SET expires_at = NULL, revoked_at = NULL`,
    );
    await api.pool.execute(
      `UPDATE account_recovery_codes SET ${column} = '2020-01-01 00:00:00'`,
    );
    const res = await requestDeletion(recoveryCode);
    assert.equal(res.status, 400);
    assert.equal(res.body.code, 'INVALID_RECOVERY_CODE');
  }

  const [requests] = await api.pool.execute(
    'SELECT id FROM account_deletion_requests',
  );
  assert.equal(requests.length, 0);
});

test('halaman publik tidak membedakan username salah dan kode salah', async () => {
  const wrongUser = await submitPublicForm('tidakada', recoveryCode);
  const wrongCode = await submitPublicForm('budi', 'kode-salah');
  assert.equal(wrongUser.status, 400);
  assert.equal(wrongCode.status, 400);
  assert.equal(await wrongUser.text(), await wrongCode.text());

  const accepted = await submitPublicForm('budi', recoveryCode);
  assert.equal(accepted.status, 200);
  assert.match(await accepted.text(), /dijadwalkan/);
});

test(
  'reset kata sandi dan hapus akun serentak memakai kode hanya sekali',
  { skip: !useMysql },
  async () => {
    const code = 'ABCD-EFGH-JKMN-PQRS';
    for (let round = 0; round < 8; round += 1) {
      resetRateLimits();
      await api.pool.query('DELETE FROM account_recovery_codes');
      await api.pool.execute(
        `INSERT INTO account_recovery_codes (user_id, code_hash, code_type)
         VALUES (1, ?, 'personal')`,
        [hashRecoveryCode(code)],
      );
      const [reset, deletion] = await Promise.all([
        resetPasswordWithRecoveryCode(api.pool, {
          username: 'budi', code, newPassword: 'sandibaru1',
        }),
        new Promise((resolve) => { setTimeout(resolve, 180 + round * 10); })
          .then(() => requestDeletion(code)),
      ]);
      // 401: reset lebih dulu mencabut sesi.
      assert.ok([201, 400, 401].includes(deletion.status));
      assert.equal(Number(reset) + Number(deletion.status === 201), 1);
      await api.pool.query('UPDATE sessions SET revoked_at = NULL');
    }
  },
);

// Terakhir: akun uji hilang setelah tes ini.
test('akun jatuh tempo dianonimkan tanpa menghapus baris presensi', async () => {
  await api.pool.query(
    `INSERT INTO events
       (id, group_id, creator_id, title, address, schedule, window_open,
        window_close, lat, lng, radius_m, status)
     VALUES (5, 1, 1, 'Latihan', 'Aula', '2026-01-01 10:00:00',
             '2026-01-01 09:00:00', '2026-01-01 11:00:00', 1, 1, 100, 'draft')`,
  );
  await api.pool.query(
    `INSERT INTO attendances
       (id, event_id, user_id, photo_path, status, request_id, created_at)
     VALUES (9, 5, 1, 'bukti.jpg', 'izin_pending', 'r-9', '2026-01-01 09:30:00')`,
  );
  await api.pool.query(
    `INSERT INTO leave_requests
       (attendance_id, type, reason, evidence_path, created_at, decided_by)
     VALUES (9, 'sakit', 'Demam berdarah', 'bukti.jpg',
             '2026-01-01 09:30:00', 1)`,
  );
  await requestDeletion(recoveryCode);

  const removed = [];
  const photoStore = { remove: async (key) => removed.push(key) };
  const run = (days) => executeDueDeletions({
    pool: api.pool,
    photoStore,
    now: new Date(Date.now() + days * 24 * 60 * 60 * 1000),
  });

  assert.deepEqual(await run(6), { completed: 0, failed: [] });
  assert.deepEqual(await run(8), { completed: 1, failed: [] });
  assert.deepEqual(removed, ['bukti.jpg']);

  const [[user]] = await api.pool.execute(
    'SELECT name, username, nim, email, status FROM users WHERE id = 1',
  );
  assert.deepEqual({ ...user }, {
    name: 'Akun dihapus', username: null, nim: null, email: null, status: 'deleted',
  });

  const [[attendance]] = await api.pool.execute(
    'SELECT photo_path, status FROM attendances WHERE id = 9',
  );
  assert.deepEqual({ ...attendance }, { photo_path: null, status: 'izin_pending' });

  const [[leave]] = await api.pool.execute(
    'SELECT type, reason, evidence_path, decided_by FROM leave_requests',
  );
  assert.deepEqual({ ...leave }, {
    type: 'sakit', reason: '', evidence_path: '', decided_by: null,
  });

  assert.equal((await api.call('budi', '/me/deletion-requests')).status, 401);
});
