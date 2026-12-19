import express from 'express';
import bcrypt from 'bcrypt';
import jwt from 'jsonwebtoken';
import { createHash } from 'node:crypto';
import { authenticate } from './auth.middleware.mjs';


const router = express.Router();

const SESSION_DURATION_DAYS = 7;

// Membuat hash SHA-256 dari JWT untuk disimpan di database.
function hashToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

// POST /auth/register
router.post('/register', async (req, res) => {
  try {
    const { nama, email, password } = req.body;

    // Validasi input.
    if (
      typeof nama !== 'string' ||
      typeof email !== 'string' ||
      typeof password !== 'string'
    ) {
      return res.status(400).json({
        status: 'error',
        message: 'Nama, email, dan password wajib diisi.',
      });
    }

    const cleanName = nama.trim();
    const cleanEmail = email.trim().toLowerCase();

    if (!cleanName) {
      return res.status(400).json({
        status: 'error',
        message: 'Nama lengkap wajib diisi.',
      });
    }

    if (
      cleanName.length > 100 ||
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)
    ) {
      return res.status(400).json({
        status: 'error',
        message: 'Nama atau format email tidak valid.',
      });
    }

    if (password.length < 6) {
      return res.status(400).json({
        status: 'error',
        message: 'Password minimal 6 karakter.',
      });
    }

    // Hash password sebelum disimpan.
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
      return res.status(409).json({
        status: 'error',
        message: 'Email sudah terdaftar.',
      });
    }

    console.error('Register error:', error.message);

    return res.status(500).json({
      status: 'error',
      message: 'Terjadi kesalahan pada server.',
    });
  }
});

// POST /auth/login
router.post('/login', async (req, res) => {
  try {
    const { email, password } = req.body;

    if (
      typeof email !== 'string' ||
      typeof password !== 'string' ||
      !email.trim() ||
      !password
    ) {
      return res.status(400).json({
        status: 'error',
        message: 'Email dan password wajib diisi.',
      });
    }

    const cleanEmail = email.trim().toLowerCase();

    const [users] = await req.app.locals.pool.execute(
      `SELECT id, name, email, password_hash, status
       FROM users
       WHERE email = ?
       LIMIT 1`,
      [cleanEmail]
    );

    const user = users[0];

    if (
      !user ||
      user.status !== 'active' ||
      !(await bcrypt.compare(password, user.password_hash))
    ) {
      return res.status(401).json({
        status: 'error',
        message: 'Email atau password salah.',
      });
    }

    const jwtSecret = process.env.JWT_SECRET;

    if (!jwtSecret) {
      throw new Error('JWT_SECRET belum dikonfigurasi.');
    }

    // Membuat JWT yang berlaku selama 7 hari.
    const token = jwt.sign(
      { sub: String(user.id) },
      jwtSecret,
      { expiresIn: `${SESSION_DURATION_DAYS}d` }
    );

    const tokenHash = hashToken(token);

    const expiresAt = new Date(
      Date.now() + SESSION_DURATION_DAYS * 24 * 60 * 60 * 1000
    );

    // Simpan hash token, bukan token aslinya.
    await req.app.locals.pool.execute(
      `INSERT INTO sessions (user_id, token_hash, expires_at)
       VALUES (?, ?, ?)`,
      [user.id, tokenHash, expiresAt]
    );

    return res.status(200).json({
      status: 'success',
      message: 'Login berhasil.',
      data: {
        token,
        user: {
          id: user.id,
          nama: user.name,
          email: user.email,
        },
      },
    });
  } catch (error) {
    console.error('Login error:', error.message);

    return res.status(500).json({
      status: 'error',
      message: 'Terjadi kesalahan pada server.',
    });
  }
});


// GET /auth/me
router.get('/me', authenticate, (req, res) => {
  return res.status(200).json({
    status: 'success',
    message: 'Profil pengguna berhasil diambil.',
    data: {
      user: req.user,
    },
  });
});

router.post('/logout', authenticate, async (req, res) => {
  try {
    const authorization = req.headers.authorization;
    const token = authorization.slice(7);

    const tokenHash = createHash('sha256')
      .update(token)
      .digest('hex');

    await req.app.locals.pool.execute(
      `UPDATE sessions
       SET revoked_at = NOW()
       WHERE user_id = ?
         AND token_hash = ?
         AND revoked_at IS NULL`,
      [req.user.id, tokenHash]
    );

    return res.status(200).json({
      status: 'success',
      message: 'Logout berhasil.',
    });
  } catch (error) {
    console.error('Logout error:', error.message);

    return res.status(500).json({
      status: 'error',
      message: 'Gagal melakukan logout.',
    });
  }
});

export default router;
