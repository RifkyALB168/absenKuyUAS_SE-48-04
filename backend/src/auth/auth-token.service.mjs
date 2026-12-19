import pool from '../../config/database.mjs';
import {
  generateToken,
  hashToken,
  getTokenExpiry,
} from './auth-token.utils.mjs';

const TOKEN_TYPES = [
  'email_verification',
  'password_reset',
];

// Parameter `db` opsional: default memakai pool bersama, tetapi route
// dapat meneruskan req.app.locals.pool agar mudah diuji.
export async function createAuthToken(
  userId,
  tokenType,
  expiryMinutes,
  db = pool,
) {
  if (!TOKEN_TYPES.includes(tokenType)) {
    throw new Error('Jenis token tidak valid.');
  }

  const token = generateToken();
  const tokenHash = hashToken(token);
  const expiresAt = getTokenExpiry(expiryMinutes);

  // Token lama yang belum digunakan tidak boleh tetap aktif.
  await db.execute(
    `UPDATE auth_tokens
     SET revoked_at = NOW()
     WHERE user_id = ?
       AND token_type = ?
       AND used_at IS NULL
       AND revoked_at IS NULL`,
    [userId, tokenType],
  );

  await db.execute(
    `INSERT INTO auth_tokens
      (user_id, token_type, token_hash, expires_at)
     VALUES (?, ?, ?, ?)`,
    [userId, tokenType, tokenHash, expiresAt],
  );

  // Token asli hanya dikembalikan untuk dikirim melalui email.
  return token;
}

export async function consumeAuthToken(token, tokenType, db = pool) {
  if (!TOKEN_TYPES.includes(tokenType) || !token) {
    return null;
  }

  const tokenHash = hashToken(token);

  const [result] = await db.execute(
    `UPDATE auth_tokens
     SET used_at = NOW()
     WHERE token_hash = ?
       AND token_type = ?
       AND expires_at > NOW()
       AND used_at IS NULL
       AND revoked_at IS NULL`,
    [tokenHash, tokenType],
  );

  if (result.affectedRows !== 1) {
    return null;
  }

  const [rows] = await db.execute(
    `SELECT user_id
     FROM auth_tokens
     WHERE token_hash = ?
       AND token_type = ?
     LIMIT 1`,
    [tokenHash, tokenType],
  );

  return rows[0]?.user_id ?? null;
}
