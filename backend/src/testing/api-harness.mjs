import { createHash, randomUUID } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import { DatabaseSync } from 'node:sqlite';

import express from 'express';
import jwt from 'jsonwebtoken';
import mysql from 'mysql2/promise';

/**
 * Server dan database untuk tes API.
 *
 * Bawaan: SQLite di memori dengan skema ringkas, cukup untuk logika akses.
 * Dengan TEST_DB_HOST: MySQL sungguhan dan migrasi asli, pada database khusus
 * tes yang dihapus setelah selesai.
 */
export const useMysql = Boolean(process.env.TEST_DB_HOST);

export async function startApi({ users, mount }) {
  process.env.JWT_SECRET = 'rahasia-tes';
  const { pool, dropDatabase } = useMysql
    ? await createMysqlPool()
    : createSqlitePool();

  const tokens = {};
  for (const [name, id] of Object.entries(users)) {
    await pool.execute(
      `INSERT INTO users
         (id, name, username, nim, email, password_hash, email_verified_at)
       VALUES (?, ?, ?, ?, ?, 'x', '2026-01-01 00:00:00')`,
      [id, name, name.toLowerCase(), `NIM${id}`, `${name}@contoh.test`],
    );
    tokens[name] = jwt.sign({ sub: String(id) }, process.env.JWT_SECRET);
    await pool.execute(
      `INSERT INTO sessions (user_id, token_hash, expires_at)
       VALUES (?, ?, '2099-01-01 00:00:00')`,
      [id, createHash('sha256').update(tokens[name]).digest('hex')],
    );
  }
  await pool.query(
    `INSERT INTO user_groups (id, name, status)
     VALUES (1, 'UKM A', 'active'), (2, 'UKM B', 'active'),
            (3, 'UKM Nonaktif', 'inactive')`,
  );

  const app = express();
  app.locals.pool = pool;
  app.use(express.json());
  mount(app, pool);
  const server = await new Promise((resolve) => {
    const listening = app.listen(0, '127.0.0.1', () => resolve(listening));
  });
  const baseUrl = `http://127.0.0.1:${server.address().port}`;

  const request = (name, path, { method = 'GET', body, headers } = {}) =>
    fetch(`${baseUrl}${path}`, {
      method,
      headers: {
        ...(name && { Authorization: `Bearer ${tokens[name]}` }),
        ...(body && !(body instanceof FormData) && {
          'Content-Type': 'application/json',
        }),
        ...headers,
      },
      body: body instanceof FormData ? body : body && JSON.stringify(body),
    });

  return {
    pool,
    baseUrl,
    /** Respons mentah untuk jawaban yang bukan JSON. */
    fetch: request,
    async call(...args) {
      const res = await request(...args);
      return { status: res.status, body: await res.json() };
    },
    async stop() {
      server.closeAllConnections();
      await new Promise((resolve) => server.close(resolve));
      await dropDatabase();
      await pool.end();
    },
  };
}

async function createMysqlPool() {
  const database = `absenkuy_test_${randomUUID().replaceAll('-', '')}`;
  const config = {
    host: process.env.TEST_DB_HOST,
    port: Number(process.env.TEST_DB_PORT) || 3306,
    user: process.env.TEST_DB_USER || 'root',
    password: process.env.TEST_DB_PASSWORD || '',
    ...(process.env.TEST_DB_SSL_CA ? {
      ssl: {
        ca: await readFile(process.env.TEST_DB_SSL_CA, 'utf8'),
        rejectUnauthorized: true,
        verifyIdentity: true,
      },
    } : {}),
  };
  const setup = await mysql.createConnection({
    ...config,
    multipleStatements: true,
  });
  await setup.query(`CREATE DATABASE ${database}; USE ${database}`);
  const migrations = new URL('../../migrations/', import.meta.url);
  for (const file of (await readdir(migrations)).sort()) {
    await setup.query(await readFile(new URL(file, migrations), 'utf8'));
  }
  await setup.end();

  const pool = mysql.createPool({ ...config, database, timezone: '+07:00' });
  return {
    pool,
    dropDatabase: () => pool.query(`DROP DATABASE IF EXISTS ${database}`),
  };
}

function createSqlitePool() {
  const toSql = (date) => date.toISOString().slice(0, 19).replace('T', ' ');
  const db = new DatabaseSync(':memory:');
  db.function('NOW', () => toSql(new Date()));
  db.function('UTC_TIMESTAMP', () => toSql(new Date()));
  // Semua pemanggil memakai format ISO UTC yang sama.
  db.function('DATE_FORMAT', (value, _format) => value && `${value.replace(' ', 'T')}Z`);
  db.exec(`
    CREATE TABLE users (id INTEGER PRIMARY KEY, name TEXT,
      username TEXT UNIQUE, nim TEXT, email TEXT,
      password_hash TEXT, status TEXT DEFAULT 'active',
      email_verified_at TEXT, password_changed_at TEXT);
    CREATE TABLE sessions (user_id INTEGER, token_hash TEXT, expires_at TEXT,
      revoked_at TEXT);
    CREATE TABLE user_groups (id INTEGER PRIMARY KEY, name TEXT,
      description TEXT, join_code TEXT UNIQUE, status TEXT);
    CREATE TABLE group_join_requests (id INTEGER PRIMARY KEY AUTOINCREMENT,
      group_id INTEGER, user_id INTEGER, status TEXT DEFAULT 'pending',
      requested_at TEXT, decided_at TEXT, decided_by INTEGER,
      UNIQUE (group_id, user_id));
    CREATE TABLE memberships (user_id INTEGER, group_id INTEGER, role TEXT,
      status TEXT, joined_at TEXT, left_at TEXT,
      created_at TEXT DEFAULT CURRENT_TIMESTAMP, UNIQUE (user_id, group_id));
    CREATE TABLE events (id INTEGER PRIMARY KEY, group_id INTEGER, title TEXT,
      description TEXT, address TEXT, schedule TEXT, ends_at TEXT, window_open TEXT,
      window_close TEXT, lat REAL, lng REAL, radius_m INTEGER, status TEXT,
      creator_id INTEGER, created_at TEXT DEFAULT CURRENT_TIMESTAMP,
      updated_at TEXT DEFAULT CURRENT_TIMESTAMP);
    CREATE TABLE attendances (id INTEGER PRIMARY KEY, event_id INTEGER,
      user_id INTEGER, lat REAL, lng REAL, jarak_m REAL, accuracy_m REAL,
      photo_path TEXT, is_mocked INTEGER DEFAULT 0, status TEXT,
      request_id TEXT, created_at TEXT);
    CREATE TABLE leave_requests (id INTEGER PRIMARY KEY, attendance_id INTEGER,
      type TEXT, reason TEXT, evidence_path TEXT, created_at TEXT,
      decided_by INTEGER, decided_at TEXT);
    CREATE TABLE group_invitations (id INTEGER PRIMARY KEY AUTOINCREMENT,
      group_id INTEGER, email TEXT, token_hash TEXT UNIQUE, expires_at TEXT,
      accepted_at TEXT, revoked_at TEXT, invited_by INTEGER, created_at TEXT);
    CREATE TABLE account_recovery_codes (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL,
      code_hash TEXT NOT NULL UNIQUE,
      code_type TEXT NOT NULL DEFAULT 'personal',
      expires_at TEXT,
      used_at TEXT,
      revoked_at TEXT,
      created_at TEXT DEFAULT CURRENT_TIMESTAMP
    );
    CREATE INDEX idx_recovery_codes_user
      ON account_recovery_codes(user_id);
    CREATE INDEX idx_recovery_codes_expiry
      ON account_recovery_codes(expires_at);
    CREATE TABLE account_recovery_audit (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER,
      actor_type TEXT NOT NULL,
      actor_identifier TEXT NOT NULL,
      action TEXT NOT NULL,
      reason TEXT,
      created_at TEXT DEFAULT CURRENT_TIMESTAMP
    );
    CREATE TABLE access_audit (id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER, group_id INTEGER, actor_identifier TEXT, action TEXT,
      reason TEXT, created_at TEXT DEFAULT CURRENT_TIMESTAMP);
    CREATE INDEX idx_recovery_audit_user
      ON account_recovery_audit(user_id);
    CREATE INDEX idx_recovery_audit_created
      ON account_recovery_audit(created_at);
  `);

  // mysql2 mengembalikan kolom DATETIME sebagai Date.
  const withDates = (row) => {
    for (const key of ['joined_at', 'left_at', 'member_since']) {
      if (row[key]) row[key] = new Date(`${row[key].replace(' ', 'T')}Z`);
    }
    return row;
  };

  const execute = async (sql, params = []) => {
    const statement = db.prepare(sql.replace('FOR UPDATE', ''));
    const values = params.map((v) => (v instanceof Date ? toSql(v) : v));
    if (/^\s*SELECT/i.test(sql)) return [statement.all(...values).map(withDates)];
    const { changes, lastInsertRowid } = statement.run(...values);
    return [
      { affectedRows: Number(changes), insertId: Number(lastInsertRowid) },
    ];
  };
  // SQLite hanya punya satu koneksi; transaksi serentak diuji di MySQL.
  const connection = {
    execute,
    beginTransaction: async () => db.exec('BEGIN'),
    commit: async () => db.exec('COMMIT'),
    rollback: async () => db.isTransaction && db.exec('ROLLBACK'),
    release() {},
    destroy() {},
  };
  return {
    pool: {
      execute,
      query: execute,
      getConnection: async () => connection,
      end: async () => db.close(),
    },
    dropDatabase: async () => {},
  };
}
