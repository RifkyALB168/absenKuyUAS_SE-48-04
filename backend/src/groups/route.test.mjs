import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import { readdir, readFile } from 'node:fs/promises';
import { DatabaseSync } from 'node:sqlite';
import { after, before, beforeEach, test } from 'node:test';

import express from 'express';
import jwt from 'jsonwebtoken';
import mysql from 'mysql2/promise';

import { authenticate } from '../auth/auth.middleware.mjs';
import { createGroupsRouter } from './route.mjs';

// Bawaan: SQLite di memori dengan skema ringkas, cukup untuk logika akses.
// Dengan TEST_DB_HOST: MySQL sungguhan dan migrasi asli, pada database khusus
// tes yang dihapus setelah selesai.
const useMysql = Boolean(process.env.TEST_DB_HOST);
const database = `absenkuy_test_${randomUUID().replaceAll('-', '')}`;

const ids = { arif: 1, budi: 2, citra: 3, dewi: 4 };
const groups = { a: 1, b: 2, nonaktif: 3 };

let pool;
let server;
let baseUrl;
const tokens = {};

async function createMysqlPool() {
  const config = {
    host: process.env.TEST_DB_HOST,
    port: Number(process.env.TEST_DB_PORT) || 3306,
    user: process.env.TEST_DB_USER || 'root',
    password: process.env.TEST_DB_PASSWORD || '',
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
  return mysql.createPool({ ...config, database, timezone: '+07:00' });
}

function createSqlitePool() {
  const db = new DatabaseSync(':memory:');
  db.function('NOW', () =>
    new Date().toISOString().slice(0, 19).replace('T', ' '),
  );
  db.exec(`
    CREATE TABLE users (id INTEGER PRIMARY KEY, name TEXT, email TEXT,
      password_hash TEXT, status TEXT DEFAULT 'active');
    CREATE TABLE sessions (user_id INTEGER, token_hash TEXT, expires_at TEXT,
      revoked_at TEXT);
    CREATE TABLE user_groups (id INTEGER PRIMARY KEY, name TEXT,
      description TEXT, status TEXT);
    CREATE TABLE memberships (user_id INTEGER, group_id INTEGER, role TEXT,
      status TEXT, joined_at TEXT, UNIQUE (user_id, group_id));
  `);
  const execute = async (sql, params = []) => {
    const statement = db.prepare(sql);
    if (/^\s*SELECT/i.test(sql)) return [statement.all(...params)];
    return [{ affectedRows: Number(statement.run(...params).changes) }];
  };
  return { execute, query: execute, end: async () => db.close() };
}

before(async () => {
  process.env.JWT_SECRET = 'rahasia-tes';
  pool = useMysql ? await createMysqlPool() : createSqlitePool();
  for (const [name, id] of Object.entries(ids)) {
    await pool.execute(
      "INSERT INTO users (id, name, email, password_hash) VALUES (?, ?, ?, 'x')",
      [id, name, `${name}@contoh.test`],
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
  app.use('/groups', createGroupsRouter({ authenticate, pool }));
  await new Promise((resolve) => {
    server = app.listen(0, '127.0.0.1', resolve);
  });
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

// Arif: Pengurus UKM A sekaligus Anggota UKM B (contoh PRD bagian 2).
beforeEach(async () => {
  await pool.query('DELETE FROM memberships');
  await pool.query(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
     VALUES (1, 1, 'pengurus_ukm', 'active', NOW()),
            (1, 2, 'user', 'active', NOW()),
            (1, 3, 'pengurus_ukm', 'active', NOW()),
            (2, 1, 'user', 'active', NOW()),
            (3, 2, 'pengurus_ukm', 'active', NOW()),
            (3, 1, 'pengurus_ukm', 'active', NOW()),
            (4, 1, 'user', 'pending', NULL)`,
  );
});

after(async () => {
  if (server) {
    server.closeAllConnections();
    await new Promise((resolve) => server.close(resolve));
  }
  if (pool) {
    if (useMysql) await pool.query(`DROP DATABASE IF EXISTS ${database}`);
    await pool.end();
  }
});

async function call(name, path, { method = 'GET', body } = {}) {
  const res = await fetch(`${baseUrl}${path}`, {
    method,
    headers: {
      ...(name && { Authorization: `Bearer ${tokens[name]}` }),
      ...(body && { 'Content-Type': 'application/json' }),
    },
    body: body && JSON.stringify(body),
  });
  return { status: res.status, body: await res.json() };
}

const revoke = (name, groupId, userId, body = { status: 'inactive' }) =>
  call(name, `/groups/${groupId}/members/${userId}`, { method: 'PATCH', body });

async function membershipStatus(groupId, userId) {
  const [[row]] = await pool.execute(
    'SELECT status FROM memberships WHERE group_id = ? AND user_id = ?',
    [groupId, userId],
  );
  return row?.status;
}

test('daftar UKM memuat dua UKM dengan peran masing-masing', async () => {
  const res = await call('arif', '/groups');
  assert.equal(res.status, 200);
  assert.deepEqual(
    res.body.data.map((g) => [g.id, g.role, g.member_count]),
    [
      [groups.a, 'pengurus_ukm', 3],
      [groups.b, 'user', 2],
    ],
  );
});

test('akun tanpa keanggotaan aktif mendapat daftar kosong', async () => {
  const res = await call('dewi', '/groups');
  assert.equal(res.status, 200);
  assert.deepEqual(res.body.data, []);
});

test('permintaan tanpa sesi ditolak', async () => {
  assert.equal((await call(null, '/groups')).status, 401);
  assert.equal((await call(null, '/groups/1/members')).status, 401);
});

test('Pengurus melihat anggota aktif UKM yang dikelola', async () => {
  const res = await call('arif', `/groups/${groups.a}/members`);
  assert.equal(res.status, 200);
  assert.deepEqual(
    res.body.data.map((m) => m.name),
    ['arif', 'citra', 'budi'],
  );
  assert.equal('password_hash' in res.body.data[0], false);
});

test('daftar anggota ditolak untuk bukan Pengurus UKM tersebut', async () => {
  for (const [name, groupId] of [
    ['budi', groups.a], // Anggota biasa
    ['arif', groups.b], // Pengurus UKM A, Anggota UKM B
    ['arif', groups.nonaktif],
    ['arif', 999],
  ]) {
    const res = await call(name, `/groups/${groupId}/members`);
    assert.equal(res.status, 403, `${name} pada UKM ${groupId}`);
    assert.equal(res.body.code, 'FORBIDDEN');
    assert.equal('data' in res.body, false);
  }
});

test('pencabutan anggota berlaku langsung dan aman diulang', async () => {
  assert.equal((await revoke('arif', groups.a, ids.budi)).status, 200);
  assert.equal(await membershipStatus(groups.a, ids.budi), 'inactive');
  assert.deepEqual((await call('budi', '/groups')).body.data, []);
  assert.equal((await revoke('arif', groups.a, ids.budi)).status, 200);
});

test('Pengurus tidak dapat mencabut anggota UKM lain', async () => {
  assert.equal((await revoke('arif', groups.b, ids.arif)).status, 403);
  assert.equal(await membershipStatus(groups.b, ids.arif), 'active');
});

test('akses Pengurus tidak dapat dicabut lewat API', async () => {
  for (const userId of [ids.citra, ids.arif]) {
    assert.equal((await revoke('arif', groups.a, userId)).status, 403);
    assert.equal(await membershipStatus(groups.a, userId), 'active');
  }
});

test('status selain inactive, anggota asing, dan ID rusak ditolak', async () => {
  for (const body of [{ status: 'active' }, { role: 'pengurus_ukm' }, undefined]) {
    const res = await call('arif', `/groups/${groups.a}/members/${ids.budi}`, {
      method: 'PATCH',
      body,
    });
    assert.equal(res.status, 400);
  }
  assert.equal(await membershipStatus(groups.a, ids.budi), 'active');
  assert.equal((await revoke('arif', groups.a, 999)).status, 404);
  assert.equal((await revoke('arif', groups.a, ids.dewi)).status, 404);
  assert.equal((await revoke('arif', groups.a, 'abc')).status, 400);
  assert.equal((await call('arif', '/groups/abc/members')).status, 400);
});

test('hak Pengurus yang dicabut Admin berlaku pada permintaan berikutnya', async () => {
  assert.equal((await call('arif', '/groups/1/members')).status, 200);
  await pool.query(
    "UPDATE memberships SET status = 'inactive' WHERE user_id = 1 AND group_id = 1",
  );
  assert.equal((await call('arif', '/groups/1/members')).status, 403);
  assert.equal((await revoke('arif', groups.a, ids.budi)).status, 403);
  assert.equal(await membershipStatus(groups.a, ids.budi), 'active');
});
