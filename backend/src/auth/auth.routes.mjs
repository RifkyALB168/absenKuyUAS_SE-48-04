
import express from 'express';
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { randomUUID } from 'node:crypto';

import { authenticate } from './auth.middleware.mjs';
import {
  hashToken,
  sendError,
  loadActiveMemberships,
  hasPengurusAccess,
} from './auth.access.mjs';
import {
  registerIpLimit,
  loginIpLimit,
  loginUsernameLimit,
} from './auth.rate-limit.mjs';
import recoveryRouter from './auth.recovery.routes.mjs';
import {
  issueRecoveryCode,
  hasPersonalRecoveryCode,
} from './auth.recovery.service.mjs';

const router = express.Router();

// Reset kata sandi dan penggantian kode pemulihan.
router.use(recoveryRouter);

const SESSION_DURATION_DAYS = 7;
const MIN_PASSWORD_LENGTH = 6;
const LOGIN_MODES = ['anggota', 'ukm'];

const DUMMY_PASSWORD_HASH = bcrypt.hashSync(
  'absenkuy-dummy-password',
  12,
);

function userPayload(user) {
  return {
    id: user.id,
    nama: user.nama,
    username: user.username,
    nim: user.nim,
    status: user.status,
  };
}

function validUsername(value) {
  return typeof value === 'string'
    && /^[a-zA-Z0-9._-]{3,50}$/.test(value.trim());
}

async function issueSession(db, userId) {
  const jwtSecret = process.env.JWT_SECRET;

  if (!jwtSecret) {
    throw new Error('JWT_SECRET belum dikonfigurasi.');
  }

  const token = jwt.sign(
    { sub: String(userId), jti: randomUUID() },
    jwtSecret,
    { expiresIn: `${SESSION_DURATION_DAYS}d` },
  );

  const expiresAt = new Date(
    Date.now() + SESSION_DURATION_DAYS * 24 * 60 * 60 * 1000,
  );

  await db.execute(
    `INSERT INTO sessions (user_id, token_hash, expires_at)
     VALUES (?, ?, ?)`,
    [userId, hashToken(token), expiresAt],
  );

  return { token, expiresAt };
}

// Menerbitkan sesi sambil mengunci baris akun. Reset kata sandi mengunci baris
// yang sama, jadi sesi baru tidak dapat lolos dari pencabutan semua sesi.
// `isAllowed` diperiksa di dalam kunci; `null` jika ditolak.
async function issueSessionLocked(pool, userId, isAllowed) {
  const connection = await pool.getConnection();

  try {
    await connection.beginTransaction();

    const [[user]] = await connection.execute(
      'SELECT password_hash, status FROM users WHERE id = ? LIMIT 1 FOR UPDATE',
      [userId],
    );
    const allowed = user?.status === 'active'
      && await isAllowed(user, connection);
    const session = allowed ? await issueSession(connection, userId) : null;

    await connection.commit();
    return session;
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}

// POST /auth/register
// Membuat akun Anggota dan kode pemulihan pribadinya dalam satu transaksi.
router.post('/register', registerIpLimit, async (req, res) => {
  let connection;
  let transactionStarted = false;

  try {
    const { nama, username, nim, password } = req.body ?? {};

    if (
      typeof nama !== 'string'
      || !validUsername(username)
      || typeof nim !== 'string'
      || typeof password !== 'string'
    ) {
      return sendError(
        res,
        400,
        'VALIDATION_ERROR',
        'Nama, username, NIM, dan password wajib diisi.',
      );
    }

    const cleanName = nama.trim();
    const cleanUsername = username.trim().toLowerCase();
    const cleanNim = nim.trim();

    if (!cleanName || cleanName.length > 100) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Nama tidak valid.',
      );
    }

    if (!cleanNim || cleanNim.length > 30) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'NIM tidak valid.',
      );
    }

    if (password.length < MIN_PASSWORD_LENGTH) {
      return sendError(
        res,
        400,
        'VALIDATION_ERROR',
        `Password minimal ${MIN_PASSWORD_LENGTH} karakter.`,
      );
    }

    const passwordHash = await bcrypt.hash(password, 12);
    connection = await req.app.locals.pool.getConnection();

    await connection.beginTransaction();
    transactionStarted = true;

    const [result] = await connection.execute(
      `INSERT INTO users
         (name, username, nim, email, password_hash, status)
       VALUES (?, ?, ?, NULL, ?, 'active')`,
      [cleanName, cleanUsername, cleanNim, passwordHash],
    );

    const recoveryCode = await issueRecoveryCode(connection, result.insertId, {
      actorType: 'user',
      actorIdentifier: cleanUsername,
      reason: 'Registrasi akun',
    });

    await connection.commit();
    transactionStarted = false;

    // Kode mentah hanya dikirim pada respons ini.
    res.set('Cache-Control', 'no-store');
    return res.status(201).json({
      status: 'success',
      message: 'Registrasi berhasil.',
      data: {
        user: {
          id: result.insertId,
          nama: cleanName,
          username: cleanUsername,
          nim: cleanNim,
          status: 'active',
        },
        recoveryCode,
      },
    });
  } catch (error) {
    if (transactionStarted) {
      await connection.rollback();
    }

    const duplicate = error.code === 'ER_DUP_ENTRY'
      || /UNIQUE constraint failed/i.test(error.message ?? '');

    if (duplicate && /users\.nim|uq_users_nim/i.test(error.message)) {
      return sendError(
        res, 409, 'NIM_TAKEN', 'NIM sudah digunakan akun lain.',
      );
    }

    if (duplicate) {
      return sendError(
        res,
        409,
        'USERNAME_TAKEN',
        'Username sudah digunakan.',
      );
    }

    console.error('Register error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Terjadi kesalahan pada server.',
    );
  } finally {
    connection?.release();
  }
});

// POST /auth/login
// Body: { username, password, loginAs: 'anggota' | 'ukm' }.
router.post(
  '/login',
  loginIpLimit,
  loginUsernameLimit,
  async (req, res) => {
    try {
      const { username, password } = req.body ?? {};
      const loginAs = req.body?.loginAs ?? 'anggota';

      if (
        !validUsername(username)
        || typeof password !== 'string'
        || !password
      ) {
        return sendError(
          res,
          400,
          'VALIDATION_ERROR',
          'Username dan password wajib diisi.',
        );
      }

      if (!LOGIN_MODES.includes(loginAs)) {
        return sendError(
          res,
          400,
          'VALIDATION_ERROR',
          "Pilihan masuk harus 'anggota' atau 'ukm'.",
        );
      }

      const cleanUsername = username.trim().toLowerCase();
      const pool = req.app.locals.pool;

      const [users] = await pool.execute(
        `SELECT id, name, username, nim, password_hash, status
         FROM users
         WHERE username = ?
         LIMIT 1`,
        [cleanUsername],
      );

      const user = users[0];

      const passwordOk = await bcrypt.compare(
        password,
        user ? user.password_hash : DUMMY_PASSWORD_HASH,
      );

      if (!user || !passwordOk) {
        return sendError(
          res, 401, 'INVALID_CREDENTIALS', 'Username atau password salah.',
        );
      }

      if (user.status !== 'active') {
        return sendError(
          res,
          403,
          'ACCOUNT_INACTIVE',
          'Akun tidak aktif. Hubungi pengelola absenKuy.',
        );
      }

      const memberships = await loadActiveMemberships(pool, user.id);

      if (loginAs === 'ukm' && !hasPengurusAccess(memberships)) {
        return sendError(
          res,
          403,
          'NOT_PENGURUS',
          'Akun ini tidak memiliki akses Pengurus UKM.',
        );
      }

      // Kata sandi bisa saja direset setelah diperiksa di atas.
      const session = await issueSessionLocked(
        pool,
        user.id,
        (current) => current.password_hash === user.password_hash,
      );

      if (!session) {
        return sendError(
          res, 401, 'INVALID_CREDENTIALS', 'Username atau password salah.',
        );
      }

      const { token, expiresAt } = session;

      return res.status(200).json({
        status: 'success',
        message: 'Login berhasil.',
        data: {
          token,
          expiresAt: expiresAt.toISOString(),
          loginAs,
          user: userPayload({
            id: user.id,
            nama: user.name,
            username: user.username,
            nim: user.nim,
            status: user.status,
          }),
          memberships,
          needsRecoveryCode: !(await hasPersonalRecoveryCode(pool, user.id)),
        },
      });
    } catch (error) {
      console.error('Login error:', error.message);

      return sendError(
        res, 500, 'SERVER_ERROR', 'Terjadi kesalahan pada server.',
      );
    }
  },
);

// PATCH /auth/me - melengkapi NIM akun lama.
router.patch('/me', authenticate, async (req, res) => {
  const nim = typeof req.body?.nim === 'string' ? req.body.nim.trim() : '';

  if (!/^[A-Za-z0-9./-]{3,30}$/.test(nim)) {
    return sendError(
      res, 400, 'INVALID_NIM', 'NIM wajib 3-30 karakter dan hanya boleh berisi huruf, angka, titik, garis miring, atau tanda hubung.',
    );
  }

  try {
    const pool = req.app.locals.pool;
    const [rows] = await pool.execute(
      'SELECT nim FROM users WHERE id = ? LIMIT 1',
      [req.user.id],
    );

    if (!rows.length) {
      return sendError(res, 404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
    }

    if (rows[0].nim) {
      return sendError(
        res, 409, 'NIM_ALREADY_SET', 'NIM akun ini sudah terdaftar dan tidak dapat diubah melalui proses pelengkapan profil.',
      );
    }

    try {
      await pool.execute(
        'UPDATE users SET nim = ? WHERE id = ? AND nim IS NULL',
        [nim, req.user.id],
      );
    } catch (error) {
      const duplicateNim =
        error.code === 'ER_DUP_ENTRY'
        || error.code === 'SQLITE_CONSTRAINT_UNIQUE'
        || /users\.nim|uq_users_nim/i.test(error.message ?? '');

      if (duplicateNim) {
        return sendError(res, 409, 'NIM_TAKEN', 'NIM sudah digunakan akun lain.');
      }
      throw error;
    }

    const [updated] = await pool.execute(
      'SELECT id, name, username, nim, status FROM users WHERE id = ? LIMIT 1',
      [req.user.id],
    );

    req.user.nim = updated[0].nim;

    return res.status(200).json({
      status: 'success',
      message: 'NIM berhasil dilengkapi.',
      data: { user: userPayload(req.user) },
    });
  } catch (error) {
    console.error('Complete profile error:', error.message);
    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal melengkapi profil pengguna.',
    );
  }
});

// GET /auth/me
router.get('/me', authenticate, async (req, res) => {
  try {
    const memberships = await loadActiveMemberships(
      req.app.locals.pool,
      req.user.id,
    );

    return res.status(200).json({
      status: 'success',
      message: 'Profil pengguna berhasil diambil.',
      data: {
        user: userPayload(req.user),
        memberships,
        canManage: hasPengurusAccess(memberships),
        needsRecoveryCode: !(await hasPersonalRecoveryCode(
          req.app.locals.pool,
          req.user.id,
        )),
      },
    });
  } catch (error) {
    console.error('Me error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal mengambil profil pengguna.',
    );
  }
});

// POST /auth/logout
router.post('/logout', authenticate, async (req, res) => {
  try {
    const token = req.headers.authorization.slice(7);

    await req.app.locals.pool.execute(
      `UPDATE sessions
       SET revoked_at = NOW()
       WHERE user_id = ?
         AND token_hash = ?
         AND revoked_at IS NULL`,
      [req.user.id, hashToken(token)],
    );

    return res.status(200).json({
      status: 'success',
      message: 'Logout berhasil.',
    });
  } catch (error) {
    console.error('Logout error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal melakukan logout.',
    );
  }
});

// POST /auth/refresh
router.post('/refresh', authenticate, async (req, res) => {
  try {
    const pool = req.app.locals.pool;
    const oldToken = req.headers.authorization.slice(7);

    // Token lama ditukar tepat sekali: hanya sesi yang masih aktif yang diganti.
    const session = await issueSessionLocked(
      pool,
      req.user.id,
      async (_user, db) => {
        const [revoked] = await db.execute(
          `UPDATE sessions
           SET revoked_at = NOW()
           WHERE user_id = ?
             AND token_hash = ?
             AND revoked_at IS NULL`,
          [req.user.id, hashToken(oldToken)],
        );
        return revoked.affectedRows === 1;
      },
    );

    if (!session) {
      return sendError(
        res, 401, 'SESSION_INVALID', 'Sesi tidak valid atau sudah dicabut.',
      );
    }

    const { token, expiresAt } = session;

    return res.status(200).json({
      status: 'success',
      message: 'Sesi diperbarui.',
      data: {
        token,
        expiresAt: expiresAt.toISOString(),
      },
    });
  } catch (error) {
    console.error('Refresh error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal memperbarui sesi.',
    );
  }
});

export default router;
