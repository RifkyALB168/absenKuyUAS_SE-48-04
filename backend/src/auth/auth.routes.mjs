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
  mailerFor,
  isEmailConfigured,
  sendVerificationEmail,
  sendPasswordResetEmail,
  verifyEmailWithToken,
  resetPasswordWithToken,
  MIN_PASSWORD_LENGTH,
} from './auth.account.mjs';
import {
  registerIpLimit,
  loginIpLimit,
  loginEmailLimit,
  resendIpLimit,
  resendEmailBurstLimit,
  resendEmailHourLimit,
  forgotIpLimit,
  forgotEmailLimit,
  tokenIpLimit,
} from './auth.rate-limit.mjs';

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

const EMAIL_UNAVAILABLE = [
  503,
  'EMAIL_SERVICE_UNAVAILABLE',
  'Layanan email belum tersedia.',
];

const EMAIL_FORMAT = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// POST /auth/verify-email (AFF-04)
router.post('/verify-email', tokenIpLimit, async (req, res) => {
  try {
    const { token } = req.body ?? {};

    if (typeof token !== 'string' || !token.trim()) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Token verifikasi wajib diisi.'
      );
    }

    if (!(await verifyEmailWithToken(req.app.locals.pool, token.trim()))) {
      return sendError(
        res, 400, 'TOKEN_INVALID',
        'Token tidak valid, sudah digunakan, atau kedaluwarsa.'
      );
    }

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
router.post(
  '/resend-verification',
  resendIpLimit,
  resendEmailBurstLimit,
  resendEmailHourLimit,
  async (req, res) => {
    try {
      const { email } = req.body ?? {};

      if (typeof email !== 'string' || !EMAIL_FORMAT.test(email.trim())) {
        return sendError(
          res, 400, 'VALIDATION_ERROR', 'Format email tidak valid.'
        );
      }

      if (!isEmailConfigured()) {
        return sendError(res, ...EMAIL_UNAVAILABLE);
      }

      const pool = req.app.locals.pool;

      const [users] = await pool.execute(
        `SELECT id, name, email, status, email_verified_at
         FROM users
         WHERE email = ?
         LIMIT 1`,
        [email.trim().toLowerCase()]
      );

      const user = users[0];

      // Respons sama untuk semua kasus agar keberadaan akun tidak bocor.
      if (user && user.status === 'active' && !user.email_verified_at) {
        await sendVerificationEmail(pool, mailerFor(req.app), user);
      }

      return res.status(200).json({
        status: 'success',
        message: 'Jika akun memerlukan verifikasi, instruksi akan dikirim.',
      });
    } catch (error) {
      console.error('Resend verification error:', error.message);

      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal memproses permintaan verifikasi.'
      );
    }
  }
);

// POST /auth/forgot-password (AFF-04)
router.post(
  '/forgot-password',
  forgotIpLimit,
  forgotEmailLimit,
  async (req, res) => {
    try {
      const { email } = req.body ?? {};

      if (typeof email !== 'string' || !EMAIL_FORMAT.test(email.trim())) {
        return sendError(
          res, 400, 'VALIDATION_ERROR', 'Format email tidak valid.'
        );
      }

      if (!isEmailConfigured()) {
        return sendError(res, ...EMAIL_UNAVAILABLE);
      }

      const pool = req.app.locals.pool;

      const [users] = await pool.execute(
        `SELECT id, name, email, status, email_verified_at
         FROM users
         WHERE email = ?
         LIMIT 1`,
        [email.trim().toLowerCase()]
      );

      const user = users[0];

      if (user && user.status === 'active') {
        await sendPasswordResetEmail(pool, mailerFor(req.app), user);
      }

      return res.status(200).json({
        status: 'success',
        message: 'Jika email terdaftar, tautan atur ulang kata sandi akan dikirim.',
      });
    } catch (error) {
      console.error('Forgot password error:', error.message);

      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal memproses permintaan.'
      );
    }
  }
);

// POST /auth/reset-password (AFF-04)
router.post('/reset-password', tokenIpLimit, async (req, res) => {
  try {
    const { token, password } = req.body ?? {};

    if (
      typeof token !== 'string' ||
      !token.trim() ||
      typeof password !== 'string'
    ) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', 'Token dan kata sandi baru wajib diisi.'
      );
    }

    // Validasi sebelum token dipakai agar tautan tidak hangus.
    if (password.length < MIN_PASSWORD_LENGTH) {
      return sendError(
        res, 400, 'VALIDATION_ERROR',
        `Password minimal ${MIN_PASSWORD_LENGTH} karakter.`
      );
    }

    if (
      !(await resetPasswordWithToken(
        req.app.locals.pool, token.trim(), password
      ))
    ) {
      return sendError(
        res, 400, 'TOKEN_INVALID',
        'Token tidak valid, sudah digunakan, atau kedaluwarsa.'
      );
    }

    return res.status(200).json({
      status: 'success',
      message: 'Kata sandi berhasil diubah. Silakan masuk kembali.',
    });
  } catch (error) {
    console.error('Reset password error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal mengatur ulang kata sandi.'
    );
  }
});

// Membuat token baru dan menyimpan hash-nya sebagai sesi aktif.
async function issueSession(pool, userId) {
  const jwtSecret = process.env.JWT_SECRET;

  if (!jwtSecret) {
    throw new Error('JWT_SECRET belum dikonfigurasi.');
  }

  // jti membuat setiap token unik, termasuk dua login dalam detik yang sama.
  const token = jwt.sign(
    { sub: String(userId), jti: randomUUID() },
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
    [userId, hashToken(token), expiresAt]
  );

  return { token, expiresAt };
}

// POST /auth/register
// Registrasi publik hanya membuat akun Anggota. Hak Pengurus tidak pernah
// ditentukan dari input klien; hak itu hanya ada di tabel memberships.
router.post('/register', registerIpLimit, async (req, res) => {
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

    if (password.length < MIN_PASSWORD_LENGTH) {
      return sendError(
        res, 400, 'VALIDATION_ERROR', `Password minimal ${MIN_PASSWORD_LENGTH} karakter.`
      );
    }

    const passwordHash = await bcrypt.hash(password, 12);

    const [result] = await req.app.locals.pool.execute(
      `INSERT INTO users (name, email, password_hash)
       VALUES (?, ?, ?)`,
      [cleanName, cleanEmail, passwordHash]
    );

    // Email verifikasi dikirim di latar belakang. Kegagalan kirim tidak
    // membatalkan registrasi; pengguna dapat meminta kirim ulang.
    if (isEmailConfigured()) {
      sendVerificationEmail(
        req.app.locals.pool,
        mailerFor(req.app),
        { id: result.insertId, name: cleanName, email: cleanEmail }
      ).catch((error) => {
        console.error('Send verification email error:', error.message);
      });
    }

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
router.post('/login', loginIpLimit, loginEmailLimit, async (req, res) => {
  try {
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

    const { token, expiresAt } = await issueSession(pool, user.id);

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

// POST /auth/refresh
// Menukar token yang masih sah dengan token baru. Token lama dicabut,
// sehingga hanya satu token aktif yang tersisa untuk perangkat itu.
router.post('/refresh', authenticate, async (req, res) => {
  try {
    const pool = req.app.locals.pool;
    const oldToken = req.headers.authorization.slice(7);
    const { token, expiresAt } = await issueSession(pool, req.user.id);

    await pool.execute(
      `UPDATE sessions
       SET revoked_at = NOW()
       WHERE user_id = ?
         AND token_hash = ?
         AND revoked_at IS NULL`,
      [req.user.id, hashToken(oldToken)]
    );

    return res.status(200).json({
      status: 'success',
      message: 'Sesi diperbarui.',
      data: { token, expiresAt: expiresAt.toISOString() },
    });
  } catch (error) {
    console.error('Refresh error:', error.message);

    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal memperbarui sesi.'
    );
  }
});

export default router;
