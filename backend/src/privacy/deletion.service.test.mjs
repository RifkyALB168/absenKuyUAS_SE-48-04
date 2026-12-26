import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  anonymizeUser,
  executeDueDeletions,
  purgeExpiredEvidence,
} from './deletion.service.mjs';

function recordingPool() {
  const statements = [];

  return {
    statements,
    async execute(sql, params = []) {
      statements.push({ sql: sql.replace(/\s+/g, ' ').trim(), params });

      if (/^SELECT id, email, username, nim/i.test(sql)) {
        return [[{
          id: params[0],
          email: 'budi@contoh.test',
          username: 'budi',
          nim: '123456',
        }]];
      }

      if (/^SELECT/i.test(sql)) return [[]];
      return [{ affectedRows: 1 }];
    },
  };
}

test('anonimisasi membersihkan identitas, sesi, dan kode recovery', async () => {
  const pool = recordingPool();
  const photoStore = { remove: async () => {} };

  await anonymizeUser(pool, photoStore, 7, new Date());

  const find = (pattern) =>
    pool.statements.find(({ sql }) => pattern.test(sql));

  const recoveryCodes = find(/^DELETE FROM account_recovery_codes/);
  assert.ok(recoveryCodes);
  assert.deepEqual(recoveryCodes.params, [7]);

  const audit = find(/^UPDATE account_recovery_audit/);
  assert.ok(audit);
  assert.match(audit.sql, /actor_identifier = 'account_deleted'/);
  assert.match(audit.sql, /reason = 'account_deleted'/);
  assert.deepEqual(audit.params, [7]);

  const sessions = find(/^DELETE FROM sessions/);
  assert.ok(sessions);

  const authTokens = find(/^DELETE FROM auth_tokens/);
  assert.ok(authTokens);

  const anonymized = find(/^UPDATE users SET name =/);
  assert.ok(anonymized);
  assert.match(anonymized.sql, /username = NULL/);
  assert.match(anonymized.sql, /nim = NULL/);
  assert.match(anonymized.sql, /email = NULL/);
  assert.match(anonymized.sql, /status = 'deleted'/);
  assert.match(anonymized.sql, /password_hash = '!'/);

  assert.ok(
    pool.statements.indexOf(anonymized) >
    pool.statements.indexOf(recoveryCodes),
    'identitas dianonimkan setelah kode recovery dibersihkan',
  );
});

test('penghapusan akun membersihkan permintaan bergabung Kode UKM', async () => {
  const pool = recordingPool();
  const photoStore = { remove: async () => {} };

  await anonymizeUser(pool, photoStore, 7, new Date());

  const find = (pattern) =>
    pool.statements.find(({ sql }) => pattern.test(sql));

  const removed = find(/^DELETE FROM group_join_requests WHERE user_id = \?/);
  assert.ok(removed, 'permintaan milik akun harus dihapus');
  assert.deepEqual(removed.params, [7]);

  const unlinked = find(
    /^UPDATE group_join_requests SET decided_by = NULL WHERE decided_by = \?/,
  );
  assert.ok(unlinked, 'keputusan Pengurus tidak boleh menunjuk akun terhapus');
  assert.deepEqual(unlinked.params, [7]);
});


test('penghapusan terjadwal menandai permintaan selesai setelah anonimisasi', async () => {
  const statements = [];
  const pool = {
    async execute(sql, params = []) {
      const normalized = sql.replace(/\s+/g, ' ').trim();
      statements.push({ sql: normalized, params });

      if (normalized.startsWith('SELECT id, user_id FROM account_deletion_requests')) {
        return [[{ id: 21, user_id: 7 }]];
      }

      if (normalized.startsWith('SELECT id, email, username, nim FROM users')) {
        return [[{
          id: 7, email: null, username: 'budi', nim: '123456',
        }]];
      }

      if (normalized.startsWith('SELECT id, photo_path FROM attendances')) {
        return [[]];
      }

      if (normalized.startsWith('SELECT')) return [[]];
      return [{ affectedRows: 1 }];
    },
  };

  const result = await executeDueDeletions({
    pool,
    photoStore: { remove: async () => {} },
    now: new Date('2026-12-26T00:00:00.000Z'),
  });

  assert.deepEqual(result, { completed: 1, failed: [] });
  assert.ok(statements.some(({ sql, params }) =>
    /SET status = 'completed', completed_at = \?/.test(sql)
    && params[1] === 21
  ));
});

test('retensi bukti menghapus foto dan koordinat tanpa menghapus baris presensi', async () => {
  const statements = [];
  const removedPhotos = [];

  const pool = {
    async execute(sql, params = []) {
      const normalized = sql.replace(/\s+/g, ' ').trim();
      statements.push({ sql: normalized, params });

      if (normalized.startsWith('SELECT id, photo_path FROM attendances')) {
        return [[{ id: 31, photo_path: 'attendance/31.jpg' }]];
      }

      if (normalized.startsWith('SELECT')) return [[]];
      return [{ affectedRows: 1 }];
    },
  };

  const result = await purgeExpiredEvidence({
    pool,
    photoStore: {
      remove: async (key) => removedPhotos.push(key),
    },
    now: new Date('2026-12-26T00:00:00.000Z'),
  });

  assert.deepEqual(result, { purged: 1, failed: 0 });
  assert.deepEqual(removedPhotos, ['attendance/31.jpg']);

  const update = statements.find(({ sql }) =>
    /^UPDATE attendances SET photo_path = NULL/.test(sql)
  );

  assert.ok(update);
  assert.match(update.sql, /lat = NULL/);
  assert.match(update.sql, /lng = NULL/);
  assert.match(update.sql, /jarak_m = NULL/);
  assert.match(update.sql, /accuracy_m = NULL/);
  assert.deepEqual(update.params, [31]);

  assert.ok(
    !statements.some(({ sql }) => /^DELETE FROM attendances/.test(sql)),
    'baris presensi harus tetap dipertahankan',
  );
  assert.ok(
    statements.some(({ sql, params }) =>
      /created_at < \?/.test(sql)
      && params[0] instanceof Date
      && params[0].getTime() ===
        new Date('2026-06-29T00:00:00.000Z').getTime()
    ),
    'batas retensi default harus 180 hari',
  );
});
