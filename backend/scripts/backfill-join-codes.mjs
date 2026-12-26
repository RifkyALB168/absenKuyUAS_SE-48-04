// Mengisi Kode UKM permanen untuk UKM yang belum punya (KHA-02).
// Jalankan sekali setelah migrasi 010: npm run backfill:join-code
// Aman diulang: UKM yang sudah punya kode tidak diubah.
import pool from '../config/database.mjs';
import { backfillJoinCodes } from '../src/groups/join-code.mjs';

try {
  const filled = await backfillJoinCodes(pool);
  console.log(
    filled === 0
      ? 'Semua UKM sudah punya kode. Tidak ada yang diubah.'
      : `Kode dibuat untuk ${filled} UKM.`,
  );
} catch (error) {
  console.error('Backfill kode UKM gagal:', error.message);
  process.exitCode = 1;
} finally {
  await pool.end();
}
