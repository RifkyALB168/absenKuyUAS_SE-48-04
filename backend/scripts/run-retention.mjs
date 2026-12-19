// Menjalankan pekerjaan privasi berkala:
//   1. melaksanakan penghapusan akun yang masa tunggunya sudah habis;
//   2. menghapus foto selfie dan koordinat presensi yang lewat masa retensi.
// Jadwalkan sekali sehari, mis. cron: 0 3 * * * node scripts/run-retention.mjs
import pool from '../config/database.mjs';
import { photoStore } from '../src/storage/index.mjs';
import {
  executeDueDeletions,
  purgeExpiredEvidence,
} from '../src/privacy/deletion.service.mjs';

try {
  const deletions = await executeDueDeletions({ pool, photoStore });
  const evidence = await purgeExpiredEvidence({ pool, photoStore });

  console.log(
    `Akun dihapus: ${deletions.completed}, gagal: ${deletions.failed.length}`
  );
  console.log(
    `Bukti presensi dibersihkan: ${evidence.purged}, gagal: ${evidence.failed}`
  );

  if (deletions.failed.length > 0 || evidence.failed > 0) {
    process.exitCode = 1;
  }
} catch (error) {
  console.error('Pekerjaan retensi gagal:', error.message);
  process.exitCode = 1;
} finally {
  await pool.end();
}
