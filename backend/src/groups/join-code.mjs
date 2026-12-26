import { randomInt } from 'node:crypto';

/**
 * Kode UKM permanen (KHA-02).
 *
 * Delapan karakter dari alfabet tanpa huruf/angka yang mirip (0/O, 1/I/L),
 * jadi mudah dibacakan dan diketik ulang. 31^8 ≈ 8,5 × 10^11 kemungkinan.
 */
export const joinCodeAlphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
export const joinCodeLength = 8;

const maxAttempts = 5;

export function generateJoinCode() {
  let code = '';
  for (let i = 0; i < joinCodeLength; i += 1) {
    code += joinCodeAlphabet[randomInt(joinCodeAlphabet.length)];
  }
  return code;
}

/**
 * Menyeragamkan masukan pengguna: huruf besar, tanpa spasi atau tanda hubung.
 * Mengembalikan `null` jika bentuknya pasti bukan kode UKM.
 */
export function normalizeJoinCode(value) {
  if (typeof value !== 'string') return null;
  const code = value.toUpperCase().replace(/[\s-]/g, '');
  if (code.length !== joinCodeLength) return null;
  for (const char of code) {
    if (!joinCodeAlphabet.includes(char)) return null;
  }
  return code;
}

/** Tampilan `ABCD-EFGH` supaya mudah dibaca. Server tetap menyimpan tanpa `-`. */
export function formatJoinCode(code) {
  return code ? `${code.slice(0, 4)}-${code.slice(4)}` : null;
}

function isDuplicate(error) {
  return (
    error?.code === 'ER_DUP_ENTRY' ||
    /UNIQUE constraint failed/i.test(error?.message ?? '')
  );
}

/**
 * Mengembalikan kode UKM, dan membuatnya satu kali jika belum ada.
 *
 * Kode hanya diisi pada baris yang masih NULL, jadi pemanggilan berulang atau
 * serentak tidak pernah mengganti kode yang sudah tersimpan. Tabrakan dengan
 * UKM lain dicegah batas unik database dan dicoba ulang dengan kode baru.
 * Mengembalikan `null` jika UKM tidak ada.
 */
export async function ensureJoinCode(db, groupId, { generate = generateJoinCode } = {}) {
  for (let attempt = 0; attempt < maxAttempts; attempt += 1) {
    const [[group]] = await db.execute(
      'SELECT join_code FROM user_groups WHERE id = ?',
      [groupId],
    );
    if (!group) return null;
    if (group.join_code) return group.join_code;

    try {
      await db.execute(
        'UPDATE user_groups SET join_code = ? WHERE id = ? AND join_code IS NULL',
        [generate(), groupId],
      );
    } catch (error) {
      if (!isDuplicate(error)) throw error;
    }
  }
  throw new Error(`Gagal membuat kode unik untuk UKM ${groupId}.`);
}

/** Mengisi kode untuk semua UKM yang belum punya. Mengembalikan jumlahnya. */
export async function backfillJoinCodes(db, options) {
  const [rows] = await db.execute(
    'SELECT id FROM user_groups WHERE join_code IS NULL ORDER BY id',
  );
  for (const { id } of rows) {
    await ensureJoinCode(db, id, options);
  }
  return rows.length;
}
