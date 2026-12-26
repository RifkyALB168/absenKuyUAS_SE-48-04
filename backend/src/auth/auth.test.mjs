
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { after, before, beforeEach, test } from 'node:test';
import { resetRateLimits } from './auth.rate-limit.mjs';
import bcrypt from 'bcrypt';

import { startApi, useMysql } from '../testing/api-harness.mjs';
import authRouter from './auth.routes.mjs';

const PASSWORD = 'rahasia123';
const NEW_PASSWORD = 'passwordBaru123';
const ids = { arif: 1 };

let api;
let passwordHash;

before(async () => {
  passwordHash = bcrypt.hashSync(PASSWORD, 4);

  api = await startApi({
    users: ids,
    mount: (app) => app.use('/auth', authRouter),
  });
});

after(async () => {
  await api?.stop();
});

beforeEach(async () => {
  resetRateLimits();
  // Hapus data turunan terlebih dahulu agar aman terhadap foreign key MySQL.
  await api.pool.query(
    'DELETE FROM account_recovery_audit WHERE user_id > 1',
  );
  await api.pool.query(
    'DELETE FROM account_recovery_codes WHERE user_id > 1',
  );
  await api.pool.query('DELETE FROM sessions WHERE user_id > 1');
  await api.pool.query('DELETE FROM memberships WHERE user_id > 1');
  await api.pool.query('DELETE FROM users WHERE id > 1');

  await api.pool.query(
    'UPDATE sessions SET revoked_at = NULL WHERE user_id = 1',
  );

  await api.pool.execute(
    'UPDATE users SET password_hash = ? WHERE id = 1',
    [passwordHash],
  );

  await api.pool.execute(
    `INSERT INTO users
       (id, name, username, nim, email, password_hash, status)
     VALUES (?, ?, ?, ?, NULL, ?, 'active')`,
    [10, 'Dina', 'dina', 'NIM010', passwordHash],
  );

  await api.pool.execute(
    `INSERT INTO users
       (id, name, username, nim, email, password_hash, status)
     VALUES (?, ?, ?, ?, NULL, ?, 'active')`,
    [11, 'Eko', 'eko', 'NIM011', passwordHash],
  );
});

const login = (username, password, extra = {}) =>
  api.call(null, '/auth/login', {
    method: 'POST',
    body: { username, password, ...extra },
  });

const register = (data = {}) =>
  api.call(null, '/auth/register', {
    method: 'POST',
    body: {
      nama: 'Fajar',
      username: 'fajar',
      nim: 'NIM012',
      password: PASSWORD,
      ...data,
    },
  });

const hashCode = (code) =>
  createHash('sha256').update(code).digest('hex');

test('GET /auth/me mengembalikan profil tanpa ketergantungan email', async () => {
  const me = await api.call('arif', '/auth/me');

  assert.equal(me.status, 200);
  assert.deepEqual(me.body.data.user, {
    id: ids.arif,
    nama: 'arif',
    username: 'arif',
    nim: 'NIM1',
    status: 'active',
  });
  assert.deepEqual(me.body.data.memberships, []);
  assert.equal(me.body.data.canManage, false);

  const anonymous = await api.call(null, '/auth/me');

  assert.equal(anonymous.status, 401);
  assert.equal(anonymous.body.code, 'AUTH_REQUIRED');
});

test('akun lama dapat login dan melengkapi NIM setelah login', async () => {
  await api.pool.execute(
    `INSERT INTO users
       (id, name, username, nim, email, password_hash, status)
     VALUES (?, ?, ?, NULL, ?, ?, 'active')`,
    [12, 'Pengguna Lama', 'legacy_12', 'lama@example.test', passwordHash],
  );

  const loggedIn = await login('legacy_12', PASSWORD);
  assert.equal(loggedIn.status, 200);
  assert.equal(loggedIn.body.data.user.nim, null);

  const response = await api.call(null, '/auth/me', {
    method: 'PATCH',
    headers: { Authorization: `Bearer ${loggedIn.body.data.token}` },
    body: { nim: 'NIM012' },
  });

  assert.equal(response.status, 200);
  assert.equal(response.body.data.user.nim, 'NIM012');
});

test('pelengkapan profil menolak NIM yang sudah digunakan', async () => {
  await api.pool.execute(
    `INSERT INTO users
       (id, name, username, nim, email, password_hash, status)
     VALUES (?, ?, ?, NULL, ?, ?, 'active')`,
    [12, 'Pengguna Lama', 'legacy_12', 'lama@example.test', passwordHash],
  );

  const loggedIn = await login('legacy_12', PASSWORD);
  assert.equal(loggedIn.status, 200);

  const response = await api.call(null, '/auth/me', {
    method: 'PATCH',
    headers: { Authorization: `Bearer ${loggedIn.body.data.token}` },
    body: { nim: 'NIM011' },
  });

  assert.equal(response.status, 409);
  assert.equal(response.body.code, 'NIM_TAKEN');
});

test('pelengkapan profil tidak mengizinkan NIM yang sudah terisi ditimpa', async () => {
  const loggedIn = await login('dina', PASSWORD);
  assert.equal(loggedIn.status, 200);

  const response = await api.call(null, '/auth/me', {
    method: 'PATCH',
    headers: { Authorization: `Bearer ${loggedIn.body.data.token}` },
    body: { nim: 'NIM999' },
  });

  assert.equal(response.status, 409);
  assert.equal(response.body.code, 'NIM_ALREADY_SET');
});

test('GET /auth/me menolak token yang tidak memiliki sesi', async () => {
  const response = await api.call(null, '/auth/me', {
    headers: {
      Authorization: 'Bearer token-tidak-valid',
    },
  });

  assert.equal(response.status, 401);
  assert.equal(response.body.code, 'SESSION_INVALID');
});

test('logout mencabut sesi sehingga token yang sama ditolak', async () => {
  const logout = await api.call('arif', '/auth/logout', {
    method: 'POST',
  });

  assert.equal(logout.status, 200);

  const afterLogout = await api.call('arif', '/auth/me');

  assert.equal(afterLogout.status, 401);
  assert.equal(afterLogout.body.code, 'SESSION_INVALID');
});

test('login menggunakan username dan password yang benar', async () => {
  const wrong = await login('dina', 'password-salah');

  assert.equal(wrong.status, 401);
  assert.equal(wrong.body.code, 'INVALID_CREDENTIALS');

  const response = await login('dina', PASSWORD);

  assert.equal(response.status, 200);
  assert.equal(typeof response.body.data.token, 'string');
  assert.equal(response.body.data.loginAs, 'anggota');

  assert.deepEqual(response.body.data.user, {
    id: 10,
    nama: 'Dina',
    username: 'dina',
    nim: 'NIM010',
    status: 'active',
  });

  assert.ok(response.body.data.expiresAt);
});

test('login menolak username yang tidak terdaftar', async () => {
  const response = await login('tidakada', PASSWORD);

  assert.equal(response.status, 401);
  assert.equal(response.body.code, 'INVALID_CREDENTIALS');
});

test('login menolak akun yang tidak aktif', async () => {
  await api.pool.execute(
    "UPDATE users SET status = 'suspended' WHERE id = 10",
  );

  const response = await login('dina', PASSWORD);

  assert.equal(response.status, 403);
  assert.equal(response.body.code, 'ACCOUNT_INACTIVE');
});

test('login mode UKM menolak akun yang bukan Pengurus', async () => {
  const response = await login('dina', PASSWORD, {
    loginAs: 'ukm',
  });

  assert.equal(response.status, 403);
  assert.equal(response.body.code, 'NOT_PENGURUS');
});

test('login mode UKM menerima akun dengan keanggotaan Pengurus aktif', async () => {
  await api.pool.execute(
    `INSERT INTO memberships
       (user_id, group_id, role, status, joined_at)
     VALUES (?, ?, ?, ?, NOW())`,
    [10, 1, 'pengurus_ukm', 'active'],
  );

  const response = await login('dina', PASSWORD, {
    loginAs: 'ukm',
  });

  assert.equal(response.status, 200);
  assert.equal(response.body.data.loginAs, 'ukm');
  assert.equal(response.body.data.memberships.length, 1);
  assert.equal(response.body.data.memberships[0].role, 'pengurus');
});

test('login menolak pilihan mode yang tidak dikenal', async () => {
  const response = await login('dina', PASSWORD, {
    loginAs: 'admin',
  });

  assert.equal(response.status, 400);
  assert.equal(response.body.code, 'VALIDATION_ERROR');
});

test('register membuat akun Anggota dengan username dan NIM', async () => {
  const response = await register();

  assert.equal(response.status, 201);
  assert.equal(response.body.data.user.nama, 'Fajar');
  assert.equal(response.body.data.user.username, 'fajar');
  assert.equal(response.body.data.user.nim, 'NIM012');
  assert.equal(response.body.data.user.status, 'active');

  const [users] = await api.pool.execute(
    `SELECT id, username, nim, email, password_hash
     FROM users
     WHERE username = ?`,
    ['fajar'],
  );

  assert.equal(users.length, 1);
  assert.equal(users[0].username, 'fajar');
  assert.equal(users[0].nim, 'NIM012');
  assert.equal(users[0].email, null);
  assert.notEqual(users[0].password_hash, PASSWORD);
});

test('register menolak data wajib yang tidak lengkap', async () => {
  const response = await register({
    username: '',
  });

  assert.equal(response.status, 400);
  assert.equal(response.body.code, 'VALIDATION_ERROR');
});

test('register menolak username dengan format tidak valid', async () => {
  const response = await register({
    username: 'fa',
  });

  assert.equal(response.status, 400);
  assert.equal(response.body.code, 'VALIDATION_ERROR');
});

test('register menolak password yang terlalu pendek', async () => {
  const response = await register({
    password: '123',
  });

  assert.equal(response.status, 400);
  assert.equal(response.body.code, 'VALIDATION_ERROR');
});

test(
  'register menolak username yang sudah digunakan',
  { skip: !useMysql },
  async () => {
    const response = await register({
      username: 'dina',
    });

    assert.equal(response.status, 409);
    assert.equal(response.body.code, 'USERNAME_TAKEN');
  },
);

test.skip('reset password memakai kode recovery dan mencabut seluruh sesi', async () => {
  const registration = await register();

  assert.equal(registration.status, 201);

  const recoveryCode = registration.body.data.recoveryCode;

  const loginBeforeReset = await login('fajar', PASSWORD);

  assert.equal(loginBeforeReset.status, 200);

  const oldToken = loginBeforeReset.body.data.token;

  const reset = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: recoveryCode,
      password: NEW_PASSWORD,
    },
  });

  assert.equal(reset.status, 200);

  const oldSession = await api.call(null, '/auth/me', {
    headers: {
      Authorization: `Bearer ${oldToken}`,
    },
  });

  assert.equal(oldSession.status, 401);
  assert.equal(oldSession.body.code, 'SESSION_INVALID');

  const oldPasswordLogin = await login('fajar', PASSWORD);

  assert.equal(oldPasswordLogin.status, 401);

  const newPasswordLogin = await login('fajar', NEW_PASSWORD);

  assert.equal(newPasswordLogin.status, 200);

  const [codes] = await api.pool.execute(
    `SELECT used_at
     FROM account_recovery_codes
     WHERE code_hash = ?`,
    [hashCode(recoveryCode)],
  );

  assert.equal(codes.length, 1);
  assert.ok(codes[0].used_at);

  const [audit] = await api.pool.execute(
    `SELECT action
     FROM account_recovery_audit
     WHERE user_id = (
       SELECT id FROM users WHERE username = ?
     )
     ORDER BY id DESC
     LIMIT 1`,
    ['fajar'],
  );

  assert.equal(audit[0].action, 'consumed');
});

test.skip('kode recovery yang sudah digunakan tidak bisa dipakai ulang', async () => {
  const registration = await register();
  const recoveryCode = registration.body.data.recoveryCode;

  const firstReset = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: recoveryCode,
      password: NEW_PASSWORD,
    },
  });

  assert.equal(firstReset.status, 200);

  const secondReset = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: recoveryCode,
      password: 'passwordLain123',
    },
  });

  assert.equal(secondReset.status, 400);
  assert.equal(secondReset.body.code, 'RECOVERY_INVALID');
});

test.skip('reset password menolak kode recovery yang salah', async () => {
  await register();

  const response = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: 'kode-salah',
      password: NEW_PASSWORD,
    },
  });

  assert.equal(response.status, 400);
  assert.equal(response.body.code, 'RECOVERY_INVALID');
});

test.skip('reset password menolak password baru yang terlalu pendek', async () => {
  const response = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: 'kode-contoh',
      password: '123',
    },
  });

  assert.equal(response.status, 400);
  assert.equal(response.body.code, 'VALIDATION_ERROR');
});

test.skip('pengguna dapat menerbitkan ulang kode recovery dengan password saat ini', async () => {
  const registration = await register();
  const oldCode = registration.body.data.recoveryCode;

  const loginResponse = await login('fajar', PASSWORD);
  const token = loginResponse.body.data.token;

  const rotation = await api.call(null, '/auth/recovery-code/rotate', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${token}`,
    },
    body: {
      password: PASSWORD,
    },
  });

  assert.equal(rotation.status, 200);

  const newCode = rotation.body.data.recoveryCode;

  assert.equal(typeof newCode, 'string');
  assert.notEqual(newCode, oldCode);

  const [oldCodes] = await api.pool.execute(
    `SELECT revoked_at
     FROM account_recovery_codes
     WHERE code_hash = ?`,
    [hashCode(oldCode)],
  );

  assert.ok(oldCodes[0].revoked_at);

  const resetWithOldCode = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: oldCode,
      password: NEW_PASSWORD,
    },
  });

  assert.equal(resetWithOldCode.status, 400);
  assert.equal(resetWithOldCode.body.code, 'RECOVERY_INVALID');

  const resetWithNewCode = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: newCode,
      password: NEW_PASSWORD,
    },
  });

  assert.equal(resetWithNewCode.status, 200);
});

test.skip('rotasi kode recovery menolak password saat ini yang salah', async () => {
  const registration = await register();
  const loginResponse = await login('fajar', PASSWORD);

  const response = await api.call(null, '/auth/recovery-code/rotate', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${loginResponse.body.data.token}`,
    },
    body: {
      password: 'password-salah',
    },
  });

  assert.equal(response.status, 401);
  assert.equal(response.body.code, 'INVALID_CREDENTIALS');

  const [codes] = await api.pool.execute(
    `SELECT id
     FROM account_recovery_codes
     WHERE code_hash = ?`,
    [hashCode(registration.body.data.recoveryCode)],
  );

  assert.equal(codes.length, 1);
});

test('refresh menerbitkan token baru dan mencabut token lama', async () => {
  const loginResponse = await login('dina', PASSWORD);
  const oldToken = loginResponse.body.data.token;

  const refresh = await api.call(null, '/auth/refresh', {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${oldToken}`,
    },
  });

  assert.equal(refresh.status, 200);

  const newToken = refresh.body.data.token;

  assert.equal(typeof newToken, 'string');
  assert.notEqual(newToken, oldToken);

  const oldSession = await api.call(null, '/auth/me', {
    headers: {
      Authorization: `Bearer ${oldToken}`,
    },
  });

  assert.equal(oldSession.status, 401);

  const newSession = await api.call(null, '/auth/me', {
    headers: {
      Authorization: `Bearer ${newToken}`,
    },
  });

  assert.equal(newSession.status, 200);
});

test('endpoint verifikasi email lama sudah tidak tersedia', async () => {
  const response = await api.fetch(null, '/auth/verify-email', {
    method: 'POST',
    body: {
      token: 'token-lama',
    },
    headers: {
      'Content-Type': 'application/json',
    },
  });

  assert.equal(response.status, 404);
});

test.skip('reset password membatasi percobaan recovery per username', async () => {
  for (let attempt = 1; attempt <= 5; attempt += 1) {
    const response = await api.call(null, '/auth/reset-password', {
      method: 'POST',
      body: {
        username: 'fajar',
        code: 'kode-salah',
        password: NEW_PASSWORD,
      },
    });

    assert.equal(response.status, 400);
    assert.equal(response.body.code, 'RECOVERY_INVALID');
  }

  const blocked = await api.call(null, '/auth/reset-password', {
    method: 'POST',
    body: {
      username: 'fajar',
      code: 'kode-salah',
      password: NEW_PASSWORD,
    },
  });

  assert.equal(blocked.status, 429);
  assert.equal(blocked.body.code, 'RATE_LIMITED');
});