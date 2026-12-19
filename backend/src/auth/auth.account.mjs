import bcrypt from 'bcrypt';
import { createAuthToken, consumeAuthToken } from './auth-token.service.mjs';
import {
  sendEmail,
  isEmailConfigured,
  createVerificationEmailHtml,
  createPasswordResetEmailHtml,
} from '../email/email.service.mjs';

export const VERIFICATION_TTL_MINUTES = 30;
export const RESET_TTL_MINUTES = 30;
export const MIN_PASSWORD_LENGTH = 6;

// Pengirim email dapat diganti lewat app.locals.sendEmail (untuk pengujian).
export function mailerFor(app) {
  return app.locals.sendEmail ?? sendEmail;
}

export { isEmailConfigured };

export async function sendVerificationEmail(pool, send, user) {
  const token = await createAuthToken(
    user.id, 'email_verification', VERIFICATION_TTL_MINUTES, pool
  );

  await send({
    to: user.email,
    subject: 'Verifikasi Email absenKuy',
    html: createVerificationEmailHtml({ nama: user.name, token }),
  });
}

export async function sendPasswordResetEmail(pool, send, user) {
  const token = await createAuthToken(
    user.id, 'password_reset', RESET_TTL_MINUTES, pool
  );

  await send({
    to: user.email,
    subject: 'Atur Ulang Kata Sandi absenKuy',
    html: createPasswordResetEmailHtml({ nama: user.name, token }),
  });
}

// Memakai token verifikasi sekali pakai. true jika berhasil.
export async function verifyEmailWithToken(pool, token) {
  const userId = await consumeAuthToken(token, 'email_verification', pool);

  if (!userId) return false;

  await pool.execute(
    `UPDATE users
     SET email_verified_at = NOW()
     WHERE id = ?
       AND email_verified_at IS NULL`,
    [userId]
  );

  return true;
}

// Mengganti password dengan token reset sekali pakai, lalu mencabut semua
// sesi aktif akun tersebut. Panjang password harus sudah divalidasi pemanggil
// agar token tidak terpakai sia-sia.
export async function resetPasswordWithToken(pool, token, newPassword) {
  const userId = await consumeAuthToken(token, 'password_reset', pool);

  if (!userId) return false;

  const passwordHash = await bcrypt.hash(newPassword, 12);

  await pool.execute(
    `UPDATE users
     SET password_hash = ?, password_changed_at = NOW()
     WHERE id = ?`,
    [passwordHash, userId]
  );

  await pool.execute(
    `UPDATE sessions
     SET revoked_at = NOW()
     WHERE user_id = ?
       AND revoked_at IS NULL`,
    [userId]
  );

  return true;
}
