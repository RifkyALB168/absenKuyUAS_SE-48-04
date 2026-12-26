import readline from 'node:readline/promises';
import { stdin as input, stdout as output } from 'node:process';
import pool from '../config/database.mjs';
import { accessActions, changeAccess } from '../src/groups/admin-access.mjs';

// Perubahan akses oleh Admin. Prosedur: docs/kelola-akses.md.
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
  console.log('\n=== Kelola Akses (Admin) ===\n');
  const entries = Object.entries(accessActions);
  entries.forEach(([, { label }], index) => console.log(`${index + 1}. ${label}`));

  const choice = entries[Number(await ask('\nPilih nomor: ', 2)) - 1];
  if (!choice) throw new Error('Pilihan tidak dikenal.');
  const [action, { label, needs }] = choice;

  const request = { action, operator: await ask('Identitas Admin/operator: ', 100) };

  if (needs.includes('username')) {
    request.username = (await ask('Username akun: ', 50)).toLowerCase();
    const [[user]] = await pool.execute(
      `SELECT name, nim, status FROM users
        WHERE username = ? AND status <> 'deleted'`,
      [request.username],
    );
    if (!user) throw new Error('Akun tidak ditemukan.');
    console.log(`  ${user.name}, NIM ${user.nim ?? '(belum diisi)'}, status ${user.status}`);
  }
  if (needs.includes('groupId')) {
    request.groupId = await ask('ID UKM: ', 20);
    const [[group]] = await pool.execute(
      'SELECT name, status FROM user_groups WHERE id = ?',
      [Number(request.groupId) || 0],
    );
    if (!group) throw new Error('UKM tidak ditemukan.');
    console.log(`  ${group.name}, status ${group.status}`);
  }

  request.reason = await ask('Alasan (tanpa data pribadi): ', 500);
  const confirmation = await ask(`Ketik YA untuk "${label}": `, 10);
  if (confirmation !== 'YA') throw new Error('Dibatalkan oleh operator.');

  await changeAccess(pool, request);
  console.log('\nPerubahan disimpan dan berlaku pada permintaan berikutnya.');
}

try {
  await main();
} catch (error) {
  console.error('\nPerubahan akses gagal:', error.message);
  process.exitCode = 1;
} finally {
  rl.close();
  await pool.end();
}
