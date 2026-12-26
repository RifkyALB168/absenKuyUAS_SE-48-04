import { createHash } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

import dotenv from 'dotenv';
import mysql from 'mysql2/promise';

dotenv.config();

const config = {
  host: process.env.DB_HOST || 'localhost',
  port: Number(process.env.DB_PORT) || 3306,
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || '',
  database: process.env.DB_NAME || 'absenkuy_db',
  timezone: '+00:00',
  multipleStatements: true,
};

const LOCK_NAME = 'absenkuy_schema_migrations';
const migrationDir = fileURLToPath(new URL('../migrations/', import.meta.url));

function checksum(content) {
  return createHash('sha256').update(content).digest('hex');
}


async function main() {
  const connection = await mysql.createConnection(config);
  let lockAcquired = false;

  try {
    const [[lock]] = await connection.query(
      'SELECT GET_LOCK(?, 10) AS acquired',
      [LOCK_NAME],
    );

    lockAcquired = lock.acquired === 1;

    if (!lockAcquired) {
      throw new Error('Tidak berhasil memperoleh kunci migrasi.');
    }

    const [[tracking]] = await connection.query(`
      SELECT COUNT(*) AS total
      FROM information_schema.tables
      WHERE table_schema = DATABASE()
        AND table_name = 'schema_migrations'
    `);

    if (Number(tracking.total) === 0) {
      const [[existing]] = await connection.query(`
        SELECT COUNT(*) AS total
        FROM information_schema.tables
        WHERE table_schema = DATABASE()
      `);

      if (Number(existing.total) > 0) {
        throw new Error(
          'Database sudah berisi tabel tetapi belum memiliki schema_migrations. Periksa riwayat migrasi secara manual.',
        );
      }
    }

    await connection.query(`
      CREATE TABLE IF NOT EXISTS schema_migrations (
        id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
        migration VARCHAR(255) NOT NULL UNIQUE,
        checksum CHAR(64) NOT NULL,
        applied_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
      ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
    `);

    const files = (await readdir(migrationDir))
      .filter((file) => /^\d{3}_.*\.sql$/.test(file))
      .sort();

    if (files.length === 0) {
      throw new Error('Tidak ada file migrasi yang ditemukan.');
    }

    const versions = files.map((file) => file.slice(0, 3));
    if (new Set(versions).size !== versions.length) {
      throw new Error('Ditemukan nomor migrasi duplikat. Periksa nama file migrasi.');
    }

    for (const file of files) {
      const fullPath = path.join(migrationDir, file);
      const sql = await readFile(fullPath, 'utf8');
      const fileChecksum = checksum(sql);

      const [rows] = await connection.execute(
        'SELECT checksum FROM schema_migrations WHERE migration = ?',
        [file],
      );

      if (rows.length > 0) {
        if (rows[0].checksum !== fileChecksum) {
          throw new Error(
            `${file} sudah diterapkan tetapi isinya berubah. Periksa manual.`,
          );
        }

        console.log(`SKIP  ${file}`);
        continue;
      }

      console.log(`RUN   ${file}`);

      await connection.query(sql);

      await connection.execute(
        'INSERT INTO schema_migrations (migration, checksum) VALUES (?, ?)',
        [file, fileChecksum],
      );

      console.log(`OK    ${file}`);
    }

    console.log('Migrasi database selesai.');
  } finally {
    try {
      if (lockAcquired) {
        await connection.query('SELECT RELEASE_LOCK(?)', [LOCK_NAME]);
      }
    } finally {
      await connection.end();
    }
  }
}

main().catch((error) => {
  console.error('Migrasi gagal:', error);
  console.error('Kode error:', error?.code);
  console.error('Stack:', error?.stack);
  process.exitCode = 1;
});
