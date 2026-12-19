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
  createAuthToken,
  consumeAuthToken,
} from './auth-token.service.mjs';
import {
  sendEmail,
  createVerificationEmailHtml,
  createPasswordResetEmailHtml,
} from '../email/email.service.mjs';

import {
  loginLimiter,
  resendVerificationLimiter,
  passwordResetLimiter,
} from '../middleware/rate-limit.mjs';

const router = express.Router();

const SESSION_DURATION_DAYS = 7;
const LOGIN_MODES = ['anggota', 'ukm'];

// Hash palsu agar waktu respons sama saat email tidak terdaftar.
const DUMMY_PASSWORD_HASH = bcrypt.hashSync('absenkuy-dummy-password', 12);

function userPayload(user) {
  return {
    id: user.id,
    nama: user.nama,
    email: user.email,
    status: user.status,
    emailVerified: user.emailVerified,
    emailVerifiedAt: user.emailVerifiedAt,
  };
}

// POST /auth/verify-email (AFF-04)
router.post('/verify-email', async (req, res) => {
  try {
    const { token } = req.body ?? {};

    if (typeof token !== 'string' || !token.trim()) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Token verifikasi wajib diisi.'
      );
    }

    const userId = await consumeAuthToken(token.trim(), 'email_verification');

    if (!userId) {
      return sendError(
        res, 400, 'TOKEN_INVALID',
        'Token tidak valid, sudah digunakan, atau kedaluwarsa.'
      );
    }

    await req.app.locals.pool.execute(
      `UPDATE users
       SET email_verified_at = NOW()
       WHERE id = ?
         AND email_verified_at IS NULL`,
      [userId]
    );

    return res.status(200).json({
      status: 'success',
      message: 'Email berhasil diverifikasi.',
    });
  } catch (error) {
    console.error('Verify email error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal memverifikasi email.'
    );
  }
});

// POST /auth/resend-verification (AFF-04)
router.post('/resend-verification', resendVerificationLimiter, async (req, res) => {  try {
    const { email } = req.body ?? {};

    if (
      typeof email !== 'string' ||
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())
    ) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Format email tidak valid.'
      );
    }

    // Pastikan layanan email siap sebelum memproses akun.
    if (
      !process.env.SMTP_HOST ||
      !process.env.SMTP_PORT ||
      !process.env.SMTP_USER ||
      !process.env.SMTP_PASS ||
      !process.env.APP_URL
    ) {
      return sendError(
        res, 503, 'EMAIL_SERVICE_UNAVAILABLE',
        'Layanan email belum tersedia.'
      );
    }

    const cleanEmail = email.trim().toLowerCase();

    const [users] = await req.app.locals.pool.execute(
      `SELECT id, name, email, email_verified_at
       FROM users
       WHERE email = ?
       LIMIT 1`,
      [cleanEmail]
    );

    const user = users[0];

    // Jangan membocorkan keberadaan akun.
    if (!user || user.email_verified_at) {
      return res.status(200).json({
        status: 'success',
        message: 'Jika akun memerlukan verifikasi, instruksi akan dikirim.',
      });
    }

    const token = await createAuthToken(user.id, 'email_verification', 30);

    await sendEmail({
      to: user.email,
      subject: 'Verifikasi Email absenKuy',
      html: createVerificationEmailHtml({ nama: user.name, token }),
    });

    return res.status(200).json({
      status: 'success',
      message: 'Instruksi verifikasi berhasil dikirim.',
    });
  } catch (error) {
    console.error('Resend verification error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal memproses permintaan verifikasi.'
    );
  }
});


// POST /auth/forgot-password
router.post('/forgot-password', passwordResetLimiter, async (req, res) => {
  try {
const { email } = req.body ?? {};

if (
  typeof email !== 'string' ||
  !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim())
) {
  return sendError(
    res, 400, 'VALIDATION_ERROR',
    'Format email tidak valid.'
  );
}

    // Pastikan layanan email tersedia.
    if (
      !process.env.SMTP_HOST ||
      !process.env.SMTP_PORT ||
      !process.env.SMTP_USER ||
      !process.env.SMTP_PASS ||
      !process.env.APP_URL
    ) {
      return sendError(
  res, 503, 'EMAIL_SERVICE_UNAVAILABLE',
  'Layanan email belum tersedia.'
);
    }

    const cleanEmail = email.trim().toLowerCase();

    const [users] = await req.app.locals.pool.execute(
      `SELECT id, name, email
       FROM users
       WHERE email = ?
         AND status = 'active'
       LIMIT 1`,
      [cleanEmail],
    );

    const user = users[0];

    // Respons tetap sama jika akun tidak ditemukan.
    if (!user) {
      return res.status(200).json({
        status: 'success',
        message: 'Jika akun tersedia, instruksi reset password akan dikirim.',
      });
    }

    const token = await createAuthToken(
      user.id,
      'password_reset',
      30,
    );

    const html = createPasswordResetEmailHtml({
      nama: user.name,
      token,
    });

    await sendEmail({
      to: user.email,
      subject: 'Reset Password absenKuy',
      html,
    });

    return res.status(200).json({
      status: 'success',
      message: 'Jika akun tersedia, instruksi reset password akan dikirim.',
    });
  } catch (error) {
    console.error('Forgot password error:', error.message);

    return sendError(
  res, 500, 'SERVER_ERROR',
  'Gagal memproses permintaan reset password.'
);
  }
});


// POST /auth/reset-password
router.post('/reset-password', passwordResetLimiter, async (req, res) => {
  let connection;

  try {
    const { token, password } = req.body ?? {};

    if (
      typeof token !== 'string' ||
      !token.trim() ||
      typeof password !== 'string'
    ) {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        'Token dan password baru wajib diisi.'
      );
    }

    if (password.length < 6) {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        'Password minimal 6 karakter.'
      );
    }

    const passwordHash = await bcrypt.hash(password, 12);

    connection = await req.app.locals.pool.getConnection();
    await connection.beginTransaction();

    // Token dikonsumsi di dalam transaksi.
    const userId = await consumeAuthToken(
      token.trim(),
      'password_reset',
      connection
    );

    if (!userId) {
      await connection.rollback();

      return sendError(
        res, 400, 'TOKEN_INVALID',
        'Token tidak valid, sudah digunakan, atau kedaluwarsa.'
      );
    }

    await connection.execute(
      `UPDATE users
       SET password_hash = ?,
           password_changed_at = NOW()
       WHERE id = ?`,
      [passwordHash, userId]
    );

    // Cabut seluruh sesi login pengguna.
    await connection.execute(
      `UPDATE sessions
       SET revoked_at = NOW()
       WHERE user_id = ?
         AND revoked_at IS NULL`,
      [userId]
    );

    // Cabut token reset lain yang masih aktif.
    await connection.execute(
      `UPDATE auth_tokens
       SET revoked_at = NOW()
       WHERE user_id = ?
         AND token_type = 'password_reset'
         AND used_at IS NULL
         AND revoked_at IS NULL`,
      [userId]
    );

    await connection.commit();

    return res.status(200).json({
      status: 'success',
      message: 'Password berhasil diubah. Silakan login kembali.',
    });
  } catch (error) {
  if (connection) {
    try {
      await connection.rollback();
    } catch (rollbackError) {
      console.error('Rollback reset password error:', rollbackError.message);
    }
  }

  console.error('Reset password error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR',
      'Gagal mengatur ulang password.'
    );
  } finally {
    if (connection) {
      connection.release();
    }
  }
});


// POST /auth/register
// Registrasi publik hanya membuat akun Anggota. Hak Pengurus tidak pernah
// ditentukan dari input klien; hak itu hanya ada di tabel memberships.
router.post('/register', async (req, res) => {
  try {
    const { nama, email, password } = req.body ?? {};

    if (
      typeof nama !== 'string' ||
      typeof email !== 'string' ||
      typeof password !== 'string'
    ) {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        'Nama, email, dan password wajib diisi.'
      );
    }

    const cleanName = nama.trim();
    const cleanEmail = email.trim().toLowerCase();

    if (!cleanName) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Nama lengkap wajib diisi.'
      );
    }

    if (
      cleanName.length > 100 ||
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)
    ) {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        'Nama atau format email tidak valid.'
      );
    }

    if (password.length < 6) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Password minimal 6 karakter.'
      );
    }

    const passwordHash = await bcrypt.hash(password, 12);

    const [result] = await req.app.locals.pool.execute(
      `INSERT INTO users (name, email, password_hash)
       VALUES (?, ?, ?)`,
      [cleanName, cleanEmail, passwordHash]
    );

    return res.status(201).json({
      status: 'success',
      message: 'Registrasi berhasil.',
      data: {
        id: result.insertId,
        nama: cleanName,
        email: cleanEmail,
      },
    });
  } catch (error) {
    if (error.code === 'ER_DUP_ENTRY') {
      return sendError(
        res, 409, 'EMAIL_TAKEN', 'Email sudah terdaftar.'
      );
    }

    console.error('Register error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Terjadi kesalahan pada server.'
    );
  }
});

// POST /auth/login
// Body: { email, password, loginAs: 'anggota' | 'ukm' } (default 'anggota').
// loginAs 'ukm' hanya berhasil untuk akun dengan hak Pengurus aktif.
router.post('/login', loginLimiter, async (req, res) => {  try {
    const { email, password } = req.body ?? {};
    const loginAs = req.body?.loginAs ?? 'anggota';

    if (
      typeof email !== 'string' ||
      typeof password !== 'string' ||
      !email.trim() ||
      !password
    ) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Email dan password wajib diisi.'
      );
    }

    if (!LOGIN_MODES.includes(loginAs)) {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        "Pilihan masuk harus 'anggota' atau 'ukm'."
      );
    }

    const cleanEmail = email.trim().toLowerCase();
    const pool = req.app.locals.pool;

    const [users] = await pool.execute(
      `SELECT id, name, email, password_hash, status, email_verified_at
       FROM users
       WHERE email = ?
       LIMIT 1`,
      [cleanEmail]
    );

    const user = users[0];

    const passwordOk = await bcrypt.compare(
      password,
      user ? user.password_hash : DUMMY_PASSWORD_HASH
    );

    if (!user || !passwordOk) {
      return sendError(
        res, 401, 'INVALID_CREDENTIALS', 'Email atau password salah.'
      );
    }

    // Status dicek setelah password benar agar status akun tidak bisa
    // ditebak oleh orang yang tidak punya password.
    if (user.status !== 'active') {
      return sendError(
        res, 403, 'ACCOUNT_INACTIVE',
        'Akun tidak aktif. Hubungi pengelola UKM atau dukungan absenKuy.'
      );
    }

    const memberships = await loadActiveMemberships(pool, user.id);

    if (loginAs === 'ukm' && !hasPengurusAccess(memberships)) {
      return sendError(
        res, 403, 'NOT_PENGURUS',
        'Akun ini tidak memiliki akses Pengurus UKM. Masuk sebagai Anggota.'
      );
    }

    const jwtSecret = process.env.JWT_SECRET;

    if (!jwtSecret) {
      throw new Error('JWT_SECRET belum dikonfigurasi.');
    }

    // jti membuat setiap token unik, termasuk dua login dalam detik yang sama.
    const token = jwt.sign(
      { sub: String(user.id), jti: randomUUID() },
      jwtSecret,
      { expiresIn: `${SESSION_DURATION_DAYS}d` }
    );

    const expiresAt = new Date(
      Date.now() + SESSION_DURATION_DAYS * 24 * 60 * 60 * 1000
    );

    // Simpan hash token, bukan token aslinya.
    await pool.execute(
      `INSERT INTO sessions (user_id, token_hash, expires_at)
       VALUES (?, ?, ?)`,
      [user.id, hashToken(token), expiresAt]
    );

    return res.status(200).json({
      status: 'success',
      message: 'Login berhasil.',
      data: {
        token,
        loginAs,
        user: userPayload({
          id: user.id,
          nama: user.name,
          email: user.email,
          status: user.status,
          emailVerified: user.email_verified_at != null,
          emailVerifiedAt: user.email_verified_at ?? null,
        }),
        memberships,
      },
    });
  } catch (error) {
    console.error('Login error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Terjadi kesalahan pada server.'
    );
  }
});


// POST /auth/refresh
// Merotasi token sesi yang masih aktif menjadi token baru.
router.post('/refresh', async (req, res) => {
  let connection;

  try {
    const authorization = req.headers.authorization;

    if (!authorization || !authorization.startsWith('Bearer ')) {
      return sendError(
        res, 401, 'AUTH_REQUIRED',
        'Token autentikasi diperlukan.'
      );
    }

    const oldToken = authorization.slice(7).trim();

    if (!oldToken) {
      return sendError(
        res, 401, 'SESSION_INVALID', 'Token tidak valid.'
      );
    }

    const jwtSecret = process.env.JWT_SECRET;

    if (!jwtSecret) {
      return sendError(
        res, 500, 'SERVER_MISCONFIGURED',
        'Konfigurasi autentikasi server bermasalah.'
      );
    }

    let payload;

    try {
      payload = jwt.verify(oldToken, jwtSecret);
    } catch {
      return sendError(
        res, 401, 'SESSION_INVALID',
        'Token tidak valid atau sudah kedaluwarsa.'
      );
    }

    if (!payload.sub || !payload.jti) {
      return sendError(
        res, 401, 'SESSION_INVALID', 'Token tidak valid.'
      );
    }

    const pool = req.app.locals.pool;
    connection = await pool.getConnection();

    await connection.beginTransaction();

    const [rows] = await connection.execute(
      `SELECT s.id AS session_id, s.user_id,
              u.name, u.email, u.status, u.email_verified_at
       FROM sessions s
       JOIN users u ON u.id = s.user_id
       WHERE s.token_hash = ?
         AND s.revoked_at IS NULL
         AND s.expires_at > NOW()
         AND u.status = 'active'
       LIMIT 1
       FOR UPDATE`,
      [hashToken(oldToken)]
    );

    const session = rows[0];

    if (!session || String(session.user_id) !== String(payload.sub)) {
      await connection.rollback();

      return sendError(
        res, 401, 'SESSION_INVALID',
        'Sesi tidak valid atau sudah dicabut.'
      );
    }

    const newToken = jwt.sign(
      { sub: String(session.user_id), jti: randomUUID() },
      jwtSecret,
      { expiresIn: `${SESSION_DURATION_DAYS}d` }
    );

    const expiresAt = new Date(
      Date.now() + SESSION_DURATION_DAYS * 24 * 60 * 60 * 1000
    );

    await connection.execute(
      `UPDATE sessions
       SET revoked_at = NOW()
       WHERE id = ? AND revoked_at IS NULL`,
      [session.session_id]
    );

    await connection.execute(
      `INSERT INTO sessions (user_id, token_hash, expires_at)
       VALUES (?, ?, ?)`,
      [session.user_id, hashToken(newToken), expiresAt]
    );

    await connection.commit();

    const memberships = await loadActiveMemberships(
      pool, session.user_id
    );

    return res.status(200).json({
      status: 'success',
      message: 'Sesi berhasil diperbarui.',
      data: {
        token: newToken,
        user: userPayload({
          id: session.user_id,
          nama: session.name,
          email: session.email,
          status: session.status,
          emailVerified: session.email_verified_at != null,
          emailVerifiedAt: session.email_verified_at ?? null,
        }),
        memberships,
      },
    });
  } catch (error) {
    if (connection) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error('Refresh rollback error:', rollbackError.message);
      }
    }

    console.error('Refresh session error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR',
      'Gagal memperbarui sesi.'
    );
  } finally {
    if (connection) {
      connection.release();
    }
  }
});


// GET /auth/me
// Sumber kebenaran navigasi Flutter: profil, status verifikasi, serta
// keanggotaan aktif dan hak per UKM. Dihitung ulang di setiap panggilan.
router.get('/me', authenticate, async (req, res) => {
  try {
    const memberships = await loadActiveMemberships(
      req.app.locals.pool, req.user.id
    );

    return res.status(200).json({
      status: 'success',
      message: 'Profil pengguna berhasil diambil.',
      data: {
        user: userPayload(req.user),
        memberships,
        canManage: hasPengurusAccess(memberships),
      },
    });
  } catch (error) {
    console.error('Me error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal mengambil profil pengguna.'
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
      [req.user.id, hashToken(token)]
    );

    return res.status(200).json({
      status: 'success',
      message: 'Logout berhasil.',
    });
  } catch (error) {
    console.error('Logout error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal melakukan logout.'
    );
  }
});

export default router;
