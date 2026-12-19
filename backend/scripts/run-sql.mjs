// Menjalankan satu file migrasi SQL memakai koneksi dari .env.
// Pemakaian: node scripts/run-sql.mjs migrations/007_account_deletion.sql
import { readFile } from 'node:fs/promises';
import pool from '../config/database.mjs';

const file = process.argv[2];

if (!file) {
  console.error('Pemakaian: node scripts/run-sql.mjs <file.sql>');
  process.exit(1);
}

export function splitStatements(sql) {
  return sql
    .split('\n')
    .filter((line) => !line.trim().startsWith('--'))
    .join('\n')
    .split(';')
    .map((statement) => statement.trim())
    .filter(Boolean);
}

try {
  const statements = splitStatements(await readFile(file, 'utf8'));

  for (const statement of statements) {
    await pool.query(statement);
    console.log(`OK: ${statement.split('\n')[0].slice(0, 70)}`);
  }

  console.log(`Selesai: ${statements.length} perintah dijalankan.`);
} catch (error) {
  console.error('Gagal:', error.message);
  process.exitCode = 1;
} finally {
  await pool.end();
}