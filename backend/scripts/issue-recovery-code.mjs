import readline from 'node:readline/promises';
import { stdin as input, stdout as output } from 'node:process';
import pool from '../config/database.mjs';
import {
  issueTemporaryRecoveryCode,
  TEMPORARY_CODE_TTL_MINUTES,
} from '../src/auth/auth.recovery.service.mjs';

// Bantuan Admin untuk pengguna yang kehilangan kata sandi dan kode pemulihan.
// Prosedur pemeriksaan identitas: docs/auth.md, bagian "Bantuan Admin".
const rl = readline.createInterface({ input, output });

async function ask(question, maxLength) {
  const answer = (await rl.question(question)).trim();
  if (!answer) throw new Error('Semua isian wajib diisi.');
  if (answer.length > maxLength) {
    throw new Error(`Isian maksimal ${maxLength} karakter.`);
  }
  return answer;
}

async function main() {
  console.log('\n=== Kode Pemulihan Sementara (Bantuan Admin) ===\n');

  const operator = await ask('Identitas Admin/operator: ', 100);
  const username = (await ask('Username akun: ', 50)).toLowerCase();

  const [[user]] = await pool.execute(
    `SELECT id, name, username, nim
     FROM users
     WHERE username = ? AND status = 'active'
     LIMIT 1`,
    [username],
  );
  if (!user) throw new Error('Akun tidak ditemukan atau tidak aktif.');

  const [groups] = await pool.execute(
    `SELECT g.name, m.role
     FROM memberships m
     JOIN user_groups g ON g.id = m.group_id
     WHERE m.user_id = ? AND m.status = 'active'
     ORDER BY g.name`,
    [user.id],
  );

  console.log('\nCocokkan data ini dengan bukti dari pemohon:');
  console.log(`Nama     : ${user.name}`);
  console.log(`NIM      : ${user.nim ?? '(belum diisi)'}`);
  console.log(
    `UKM      : ${groups.map((g) => `${g.name} (${g.role})`).join(', ') || '-'}`,
  );
  console.log('Username atau NIM saja tidak cukup sebagai bukti.\n');

  const evidence = await ask('Bukti yang diperiksa (mis. KTM + keanggotaan UKM): ', 150);
  const channel = await ask('Kanal terverifikasi untuk menyerahkan kode: ', 100);
  const why = await ask('Alasan pemulihan: ', 200);
  const confirmation = await ask('Ketik YA jika identitas sudah cocok: ', 10);

  if (confirmation !== 'YA') throw new Error('Dibatalkan oleh operator.');

  const code = await issueTemporaryRecoveryCode(pool, {
    userId: user.id,
    operator,
    reason: `Alasan: ${why}; bukti: ${evidence}; kanal: ${channel}`,
  });

  console.log('\nKODE PEMULIHAN SEMENTARA (TAMPIL SEKALI):');
  console.log(code);
  console.log(`\nBerlaku ${TEMPORARY_CODE_TTL_MINUTES} menit dan hanya sekali pakai.`);
  console.log('Kode pemulihan sebelumnya sudah dibatalkan.');
  console.log('Pengguna memakainya di Lupa Kata Sandi dan menetapkan sandinya sendiri.');
}

try {
  await main();
} catch (error) {
  console.error('\nPenerbitan kode gagal:', error.message);
  process.exitCode = 1;
} finally {
  rl.close();
  await pool.end();
}
