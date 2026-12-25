import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import bcrypt from 'bcrypt';

import { startApi, useMysql } from '../testing/api-harness.mjs';
import authRouter from './auth.routes.mjs';

const PASSWORD = 'rahasia123';
const VERIFIED_AT = useMysql
  ? '2025-12-31T17:00:00.000Z'
  : '2026-01-01 00:00:00';
const ids = { arif: 1 };

let api;
let passwordHash;

before(async () => {
  passwordHash = bcrypt.hashSync(PASSWORD, 4);
  api = await startApi({
    users: ids,
    mount: (app) => app.use('/auth', authRouter),
  });
  // Skema SQLite harness belum memuat tabel token auth; MySQL memakai migrasi.
  if (!useMysql) {
    await api.pool.query(
      `CREATE TABLE IF NOT EXISTS auth_tokens (
         id INTEGER PRIMARY KEY,
         user_id INTEGER,
         token_type TEXT,
         token_hash TEXT,
         expires_at TEXT,
         used_at TEXT,
         revoked_at TEXT
       )`,
    );
  }
});

after(() => api?.stop());

// Arif dari harness (terverifikasi). Dina terverifikasi, Eko belum.
beforeEach(async () => {
  await api.pool.query('DELETE FROM sessions WHERE user_id > 1');
  await api.pool.query('DELETE FROM users WHERE id > 1');
  await api.pool.query(
    "UPDATE sessions SET revoked_at = NULL WHERE user_id = 1",
  );
  await api.pool.execute(
    `INSERT INTO users (id, name, email, password_hash, email_verified_at)
     VALUES (?, ?, ?, ?, ?)`,
    [10, 'dina', 'dina@contoh.test', passwordHash, '2026-01-01 00:00:00'],
  );
  await api.pool.execute(
    `INSERT INTO users (id, name, email, password_hash, email_verified_at)
     VALUES (?, ?, ?, ?, ?)`,
    [11, 'eko', 'eko@contoh.test', passwordHash, null],
  );
});

const login = (email, password, extra = {}) =>
  api.call(null, '/auth/login', {
    method: 'POST',
    body: { email, password, ...extra },
  });

test('GET /auth/me mengembalikan profil untuk token sah dan 401 tanpa token', async () => {
  const me = await api.call('arif', '/auth/me');
  assert.equal(me.status, 200);
  assert.deepEqual(me.body.data, {
    user: {
      id: ids.arif,
      nama: 'arif',
      email: 'arif@contoh.test',
      status: 'active',
      emailVerified: true,
      emailVerifiedAt: VERIFIED_AT,
    },
    memberships: [],
    canManage: false,
  });

  const anonymous = await api.call(null, '/auth/me');
  assert.equal(anonymous.status, 401);
  assert.equal(anonymous.body.code, 'AUTH_REQUIRED');
});

test('logout mencabut sesi sehingga token yang sama ditolak', async () => {
  const out = await api.call('arif', '/auth/logout', { method: 'POST' });
  assert.equal(out.status, 200);

  const afterLogout = await api.call('arif', '/auth/me');
  assert.equal(afterLogout.status, 401);
  assert.equal(afterLogout.body.code, 'SESSION_INVALID');
});

test('login menolak password salah dan menerima password benar', async () => {
  const wrong = await login('dina@contoh.test', 'salah-sekali');
  assert.equal(wrong.status, 401);
  assert.equal(wrong.body.code, 'INVALID_CREDENTIALS');

  const ok = await login('dina@contoh.test', PASSWORD);
  assert.equal(ok.status, 200);
  assert.equal(typeof ok.body.data.token, 'string');
  assert.equal(ok.body.data.loginAs, 'anggota');
  assert.deepEqual(ok.body.data.user, {
    id: 10,
    nama: 'dina',
    email: 'dina@contoh.test',
    status: 'active',
    emailVerified: true,
    emailVerifiedAt: VERIFIED_AT,
  });
});

// Login akun belum terverifikasi tetap 200 dengan emailVerified false;
// layar verifikasi dipilih klien (SessionPage), bukan ditolak 403.
test('login akun belum terverifikasi berhasil dengan emailVerified false', async () => {
  const res = await login('eko@contoh.test', PASSWORD);
  assert.equal(res.status, 200);
  assert.equal(res.body.data.user.emailVerified, false);
  assert.equal(res.body.data.user.emailVerifiedAt, null);

  const me = await api.call(null, '/auth/me', {
    headers: { Authorization: `Bearer ${res.body.data.token}` },
  });
  assert.equal(me.status, 200);
  assert.equal(me.body.data.user.emailVerified, false);
});

test('register membuat akun baru', async () => {
  const res = await api.call(null, '/auth/register', {
    method: 'POST',
    body: { nama: 'Fajar', email: 'fajar@contoh.test', password: PASSWORD },
  });
  assert.equal(res.status, 201);
  assert.equal(res.body.data.nama, 'Fajar');
  assert.equal(res.body.data.email, 'fajar@contoh.test');

  const [[row]] = await api.pool.query(
    "SELECT email, email_verified_at FROM users WHERE email = 'fajar@contoh.test'",
  );
  assert.equal(row.email, 'fajar@contoh.test');
  assert.equal(row.email_verified_at, null);
});

test('verify-email dengan token palsu ditolak 400 TOKEN_INVALID', async () => {
  const res = await api.call(null, '/auth/verify-email', {
    method: 'POST',
    body: { token: 'token-palsu-tidak-terdaftar' },
  });
  assert.equal(res.status, 400);
  assert.equal(res.body.code, 'TOKEN_INVALID');
});

// Kode ER_DUP_ENTRY hanya dilempar MySQL; harness SQLite melempar
// ERR_SQLITE_ERROR sehingga kasus ini dijalankan pada MySQL saja.
test(
  'register dengan email terdaftar ditolak 409 EMAIL_TAKEN',
  { skip: !useMysql },
  async () => {
    const res = await api.call(null, '/auth/register', {
      method: 'POST',
      body: { nama: 'Dina', email: 'dina@contoh.test', password: PASSWORD },
    });
    assert.equal(res.status, 409);
    assert.equal(res.body.code, 'EMAIL_TAKEN');
  },
);
