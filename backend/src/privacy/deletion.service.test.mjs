import assert from 'node:assert/strict';
import { test } from 'node:test';

import { anonymizeUser } from './deletion.service.mjs';

/** Pool tiruan yang mencatat setiap perintah SQL. */
function recordingPool() {
  const statements = [];
  return {
    statements,
    async execute(sql, params = []) {
      statements.push({ sql: sql.replace(/\s+/g, ' ').trim(), params });
      if (/^\s*SELECT id, email/i.test(sql)) {
        return [[{ id: params[0], email: 'budi@contoh.test' }]];
      }
      // Tidak ada foto yang perlu dihapus.
      if (/^\s*SELECT/i.test(sql)) return [[]];
      return [{ affectedRows: 1 }];
    },
  };
}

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

  // Akun dianonimkan setelah semua data terkait dibersihkan.
  const anonymized = pool.statements.findIndex(({ sql }) =>
    sql.startsWith('UPDATE users SET name ='),
  );
  assert.ok(anonymized > pool.statements.indexOf(removed));
});
