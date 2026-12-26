import bcrypt from 'bcrypt';
import { createHash, randomInt } from 'node:crypto';

// Tanpa huruf/angka yang mirip (0/O, 1/I/L). 31^16 kemungkinan, dan panjangnya
// berbeda dari Kode UKM (8 karakter) sehingga keduanya tidak dapat tertukar.
const CODE_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
const CODE_LENGTH = 16;

export const TEMPORARY_CODE_TTL_MINUTES = 60;

const ACTIVE_CODE = `used_at IS NULL
         AND revoked_at IS NULL
         AND (expires_at IS NULL OR expires_at > NOW())`;

const groupCode = (raw) => raw.match(/.{4}/g).join('-');

const hashCode = (code) => createHash('sha256').update(code).digest('hex');

function generateRecoveryCode() {
  let raw = '';
  for (let i = 0; i < CODE_LENGTH; i += 1) {
    raw += CODE_ALPHABET[randomInt(CODE_ALPHABET.length)];
  }
  return groupCode(raw);
}

// Menyeragamkan ketikan pengguna ke bentuk XXXX-XXXX-XXXX-XXXX.
// `null` jika bentuknya pasti bukan kode pemulihan.
export function normalizeRecoveryCode(value) {
  if (typeof value !== 'string') return null;
  const raw = value.toUpperCase().replace(/[\s-]/g, '');
  if (raw.length !== CODE_LENGTH) return null;
  for (const char of raw) {
    if (!CODE_ALPHABET.includes(char)) return null;
  }
  return groupCode(raw);
}

async function inTransaction(pool, work) {
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    const result = await work(connection);
    await connection.commit();
    return result;
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}

async function writeAudit(db, userId, { actorType, actorIdentifier, action, reason }) {
  await db.execute(
    `INSERT INTO account_recovery_audit
       (user_id, actor_type, actor_identifier, action, reason)
     VALUES (?, ?, ?, ?, ?)`,
    [userId, actorType, actorIdentifier, action, reason ?? null],
  );
}

async function revokeActiveCodes(db, userId) {
  await db.execute(
    `UPDATE account_recovery_codes
     SET revoked_at = NOW()
     WHERE user_id = ?
       AND used_at IS NULL
       AND revoked_at IS NULL`,
    [userId],
  );
}

// Batas waktu dihitung dari jam database, sama dengan pembandingnya (NOW()),
// agar tidak bergeser bila zona waktu server database berbeda.
async function expiryFromDatabaseClock(db, minutes) {
  const [[{ now }]] = await db.execute('SELECT NOW() AS now');
  const base = now instanceof Date ? now : new Date(`${now.replace(' ', 'T')}Z`);
  return new Date(base.getTime() + minutes * 60_000);
}

/**
 * Menerbitkan kode baru dan membatalkan semua kode lama akun itu.
 * Panggil di dalam transaksi. Kode mentah hanya ada pada nilai kembalian.
 */
export async function issueRecoveryCode(
  db,
  userId,
  {
    codeType = 'personal',
    expiresInMinutes = null,
    actorType,
    actorIdentifier,
    action = 'issued',
    reason = null,
  },
) {
  if (codeType === 'temporary' && !expiresInMinutes) {
    throw new Error('Kode pemulihan sementara wajib memiliki masa berlaku.');
  }

  const code = generateRecoveryCode();
  const expiresAt = expiresInMinutes
    ? await expiryFromDatabaseClock(db, expiresInMinutes)
    : null;

  await revokeActiveCodes(db, userId);
  await db.execute(
    `INSERT INTO account_recovery_codes
       (user_id, code_hash, code_type, expires_at)
     VALUES (?, ?, ?, ?)`,
    [userId, hashCode(code), codeType, expiresAt],
  );
  await writeAudit(db, userId, { actorType, actorIdentifier, action, reason });

  return code;
}

// Akun lama dan akun yang baru reset belum punya kode pribadi aktif.
export async function hasPersonalRecoveryCode(db, userId) {
  const [rows] = await db.execute(
    `SELECT id
     FROM account_recovery_codes
     WHERE user_id = ?
       AND code_type = 'personal'
       AND ${ACTIVE_CODE}
     LIMIT 1`,
    [userId],
  );
  return rows.length > 0;
}

/**
 * Mengganti kata sandi dengan kode pemulihan sekali pakai lalu mencabut semua
 * sesi. Mengembalikan `false` untuk semua sebab gagal (akun tidak ada/tidak
 * aktif, kode salah/terpakai/kedaluwarsa) agar pemanggil tidak membocorkannya.
 */
export async function resetPasswordWithRecoveryCode(
  pool,
  { username, code, newPassword },
) {
  // Hash dibuat lebih dulu supaya waktu respons tidak menandakan akun ada.
  const passwordHash = await bcrypt.hash(newPassword, 12);
  const cleanCode = normalizeRecoveryCode(code);
  if (!cleanCode) return false;

  return inTransaction(pool, async (db) => {
    // Kunci baris akun: reset dan rotasi serentak diproses bergantian.
    const [[user]] = await db.execute(
      `SELECT id, username
       FROM users
       WHERE username = ? AND status = 'active'
       LIMIT 1
       FOR UPDATE`,
      [username],
    );
    if (!user) return false;

    const [consumed] = await db.execute(
      `UPDATE account_recovery_codes
       SET used_at = NOW()
       WHERE user_id = ?
         AND code_hash = ?
         AND ${ACTIVE_CODE}`,
      [user.id, hashCode(cleanCode)],
    );
    if (consumed.affectedRows !== 1) return false;

    await db.execute(
      `UPDATE users
       SET password_hash = ?, password_changed_at = NOW()
       WHERE id = ?`,
      [passwordHash, user.id],
    );
    await db.execute(
      `UPDATE sessions
       SET revoked_at = NOW()
       WHERE user_id = ? AND revoked_at IS NULL`,
      [user.id],
    );
    await writeAudit(db, user.id, {
      actorType: 'user',
      actorIdentifier: user.username,
      action: 'consumed',
      reason: 'Reset kata sandi dengan kode pemulihan',
    });
    return true;
  });
}

/**
 * Menerbitkan kode pribadi pengganti dari sesi aktif. Mengembalikan `null`
 * jika kata sandi salah; kode lama tetap berlaku pada kasus itu.
 */
export async function rotateRecoveryCode(pool, userId, password) {
  return inTransaction(pool, async (db) => {
    const [[user]] = await db.execute(
      `SELECT username, password_hash
       FROM users
       WHERE id = ?
       LIMIT 1
       FOR UPDATE`,
      [userId],
    );
    if (!user || !(await bcrypt.compare(password, user.password_hash))) {
      return null;
    }

    return issueRecoveryCode(db, userId, {
      actorType: 'user',
      actorIdentifier: user.username,
      action: 'rotated',
      reason: 'Penggantian kode oleh pemilik akun',
    });
  });
}

/**
 * Bantuan Admin: kode sementara untuk akun aktif yang identitasnya sudah
 * diperiksa di luar aplikasi. Admin tidak pernah menetapkan kata sandi.
 */
export async function issueTemporaryRecoveryCode(
  pool,
  { userId, operator, reason },
) {
  return inTransaction(pool, async (db) => {
    const [[user]] = await db.execute(
      "SELECT id FROM users WHERE id = ? AND status = 'active' LIMIT 1 FOR UPDATE",
      [userId],
    );
    if (!user) throw new Error('Akun tidak ditemukan atau tidak aktif.');

    return issueRecoveryCode(db, user.id, {
      codeType: 'temporary',
      expiresInMinutes: TEMPORARY_CODE_TTL_MINUTES,
      actorType: 'admin',
      actorIdentifier: operator,
      reason,
    });
  });
}

// Hash kode dari ketikan pengguna, untuk verifikasi pemilik akun di modul lain.
export function hashRecoveryCode(value) {
  return hashCode(normalizeRecoveryCode(value) ?? value);
}
