import jwt from 'jsonwebtoken';
import { createHash } from 'node:crypto';

// Membuat hash SHA-256 dari token JWT.
function hashToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

// Middleware untuk memeriksa autentikasi pengguna.
export function authenticate(req, res, next) {
  const authorization = req.headers.authorization;

  // Pastikan header Authorization menggunakan Bearer token.
  if (!authorization || !authorization.startsWith('Bearer ')) {
    return res.status(401).json({
      status: 'error',
      message: 'Token autentikasi diperlukan.',
    });
  }

  const token = authorization.slice(7);
  const jwtSecret = process.env.JWT_SECRET;

  if (!jwtSecret) {
    console.error('JWT_SECRET belum dikonfigurasi.');

    return res.status(500).json({
      status: 'error',
      message: 'Konfigurasi autentikasi server bermasalah.',
    });
  }

  try {
    // Verifikasi tanda tangan dan masa berlaku JWT.
    const payload = jwt.verify(token, jwtSecret);

    // Pastikan token memiliki identitas pengguna.
    if (!payload.sub) {
      return res.status(401).json({
        status: 'error',
        message: 'Token tidak valid.',
      });
    }

    // Periksa apakah sesi masih aktif di database.
    const tokenHash = hashToken(token);

    req.app.locals.pool.execute(
      `SELECT u.id, u.name, u.email
       FROM sessions s
       JOIN users u ON u.id = s.user_id
       WHERE s.user_id = ?
         AND s.token_hash = ?
         AND s.revoked_at IS NULL
         AND s.expires_at > NOW()
         AND u.status = 'active'
       LIMIT 1`,
      [Number(payload.sub), tokenHash]
    )
      .then(([rows]) => {
        if (rows.length === 0) {
          return res.status(401).json({
            status: 'error',
            message: 'Sesi tidak valid atau sudah dicabut.',
          });
        }

        // Simpan identitas pengguna untuk digunakan route berikutnya.
        req.user = {
          id: rows[0].id,
          nama: rows[0].name,
          email: rows[0].email,
        };

        next();
      })
      .catch((error) => {
        console.error('Authentication database error:', error.message);

        res.status(500).json({
          status: 'error',
          message: 'Gagal memeriksa sesi pengguna.',
        });
      });
  } catch (error) {
    return res.status(401).json({
      status: 'error',
      message: 'Token tidak valid atau sudah kedaluwarsa.',
    });
  }
}
