import { randomBytes } from 'node:crypto';
import { hashToken } from '../auth/auth.access.mjs';
import { escapeHtml } from '../common/html.mjs';

// Kebijakan yang disepakati: masa tunggu 7 hari setelah konfirmasi email,
// riwayat presensi dianonimkan, dan bukti (foto + koordinat) dihapus
// otomatis 180 hari setelah presensi.
export const DELETION_GRACE_DAYS = 7;
export const CONFIRM_TTL_MINUTES = 60;
export const EVIDENCE_RETENTION_DAYS = 180;

const DAY_MS = 24 * 60 * 60 * 1000;
const OPEN_STATUSES = "('pending_confirmation','scheduled')";

// ---- Token sekali pakai (tabel auth_tokens) ----

async function createToken(pool, userId, type, minutes, now) {
  // Token lama jenis yang sama yang belum dipakai dicabut.
  await pool.execute(
    `UPDATE auth_tokens
     SET revoked_at = ?
     WHERE user_id = ?
       AND token_type = ?
       AND used_at IS NULL
       AND revoked_at IS NULL`,
    [now, userId, type]
  );

  const token = randomBytes(32).toString('hex');

  await pool.execute(
    `INSERT INTO auth_tokens (user_id, token_type, token_hash, expires_at)
     VALUES (?, ?, ?, ?)`,
    [userId, type, hashToken(token), new Date(now.getTime() + minutes * 60_000)]
  );

  return token;
}

async function consumeToken(pool, token, type, now) {
  if (typeof token !== 'string' || !token) return null;

  const tokenHash = hashToken(token);

  const [result] = await pool.execute(
    `UPDATE auth_tokens
     SET used_at = ?
     WHERE token_hash = ?
       AND token_type = ?
       AND expires_at > ?
       AND used_at IS NULL
       AND revoked_at IS NULL`,
    [now, tokenHash, type, now]
  );

  if (result.affectedRows !== 1) return null;

  const [rows] = await pool.execute(
    `SELECT user_id
     FROM auth_tokens
     WHERE token_hash = ?
       AND token_type = ?
     LIMIT 1`,
    [tokenHash, type]
  );

  return rows[0]?.user_id ?? null;
}

// ---- Email ----

function emailHtml({ title, nama, paragraphs, url, label }) {
  return `
    <div>
      <h2>${escapeHtml(title)}</h2>
      <p>Halo ${escapeHtml(nama)},</p>
      ${paragraphs.map((p) => `<p>${escapeHtml(p)}</p>`).join('\n      ')}
      <p><a href="${escapeHtml(url)}">${escapeHtml(label)}</a></p>
      <p>Tim absenKuy</p>
    </div>
  `;
}

function linkFor(path, token) {
  return `${process.env.APP_URL}${path}?token=${encodeURIComponent(token)}`;
}

export function confirmEmailHtml(nama, token) {
  return emailHtml({
    title: 'Konfirmasi penghapusan akun absenKuy',
    nama,
    paragraphs: [
      'Kami menerima permintaan untuk menghapus akun absenKuy Anda. Klik tautan di bawah untuk mengonfirmasi bahwa Anda pemilik akun. Tautan berlaku 60 menit dan hanya dapat dipakai sekali.',
      `Setelah dikonfirmasi, akun akan dihapus ${DELETION_GRACE_DAYS} hari kemudian dan Anda masih bisa membatalkannya sebelum itu.`,
      'Jika Anda tidak meminta ini, abaikan email ini. Akun Anda tidak berubah.',
    ],
    url: linkFor('/hapus-akun/konfirmasi', token),
    label: 'Konfirmasi penghapusan akun',
  });
}

export function scheduledEmailHtml(nama, token, executeAfter) {
  return emailHtml({
    title: 'Penghapusan akun absenKuy dijadwalkan',
    nama,
    paragraphs: [
      `Akun Anda akan dihapus permanen setelah ${formatDate(executeAfter)}. Sebelum itu, Anda dapat membatalkannya dengan tautan di bawah, atau dari menu Profil di aplikasi.`,
      'Jika Anda tidak melakukan apa pun, nama, email, kata sandi, foto selfie, dan koordinat presensi Anda akan dihapus.',
    ],
    url: linkFor('/hapus-akun/batal', token),
    label: 'Batalkan penghapusan akun',
  });
}

export function formatDate(value) {
  const date = value instanceof Date ? value : new Date(value);

  return new Intl.DateTimeFormat('id-ID', {
    dateStyle: 'long',
    timeZone: 'Asia/Jakarta',
  }).format(date);
}

// ---- Permintaan penghapusan ----

async function findOpenRequest(pool, userId) {
  const [rows] = await pool.execute(
    `SELECT id, status, execute_after
     FROM account_deletion_requests
     WHERE user_id = ?
       AND status IN ${OPEN_STATUSES}
     ORDER BY id DESC
     LIMIT 1`,
    [userId]
  );

  return rows[0] ?? null;
}

export async function getDeletionStatus(pool, userId) {
  const open = await findOpenRequest(pool, userId);

  if (!open) return { status: 'none' };

  return {
    status: open.status,
    executeAfter: open.execute_after
      ? new Date(open.execute_after).toISOString()
      : null,
  };
}

// Membuat permintaan dan mengirim email konfirmasi ke pemilik akun.
// `user` = { id, name, email }.
export async function requestDeletion(pool, send, user, now = new Date()) {
  const open = await findOpenRequest(pool, user.id);

  if (open?.status === 'scheduled') {
    return {
      status: 'scheduled',
      executeAfter: new Date(open.execute_after).toISOString(),
    };
  }

  if (!open) {
    await pool.execute(
      `INSERT INTO account_deletion_requests (user_id, status, requested_at)
       VALUES (?, 'pending_confirmation', ?)`,
      [user.id, now]
    );
  }

  const token = await createToken(
    pool, user.id, 'account_deletion', CONFIRM_TTL_MINUTES, now
  );

  await send({
    to: user.email,
    subject: 'Konfirmasi penghapusan akun absenKuy',
    html: confirmEmailHtml(user.name, token),
  });

  return { status: 'pending_confirmation' };
}

// Memakai token konfirmasi. Mengembalikan { executeAfter } atau null.
export async function confirmDeletion(pool, send, token, now = new Date()) {
  const userId = await consumeToken(pool, token, 'account_deletion', now);

  if (!userId) return null;

  const open = await findOpenRequest(pool, userId);

  if (!open || open.status !== 'pending_confirmation') return null;

  const [users] = await pool.execute(
    `SELECT id, name, email, status
     FROM users
     WHERE id = ?
     LIMIT 1`,
    [userId]
  );

  const user = users[0];

  if (!user || user.status !== 'active') return null;

  const executeAfter = new Date(now.getTime() + DELETION_GRACE_DAYS * DAY_MS);

  await pool.execute(
    `UPDATE account_deletion_requests
     SET status = 'scheduled', confirmed_at = ?, execute_after = ?
     WHERE id = ?
       AND status = 'pending_confirmation'`,
    [now, executeAfter, open.id]
  );

  const cancelToken = await createToken(
    pool, userId, 'account_deletion_cancel', DELETION_GRACE_DAYS * 24 * 60, now
  );

  try {
    await send({
      to: user.email,
      subject: 'Penghapusan akun absenKuy dijadwalkan',
      html: scheduledEmailHtml(user.name, cancelToken, executeAfter),
    });
  } catch (error) {
    // Permintaan tetap sah; pembatalan masih bisa lewat aplikasi.
    console.error('Gagal mengirim email penjadwalan:', error.message);
  }

  return { executeAfter: executeAfter.toISOString() };
}

// Membatalkan permintaan terbuka milik pengguna. true jika ada yang dibatalkan.
export async function cancelDeletion(pool, userId, now = new Date()) {
  const [result] = await pool.execute(
    `UPDATE account_deletion_requests
     SET status = 'cancelled', cancelled_at = ?
     WHERE user_id = ?
       AND status IN ${OPEN_STATUSES}`,
    [now, userId]
  );

  await pool.execute(
    `UPDATE auth_tokens
     SET revoked_at = ?
     WHERE user_id = ?
       AND token_type IN ('account_deletion','account_deletion_cancel')
       AND used_at IS NULL
       AND revoked_at IS NULL`,
    [now, userId]
  );

  return result.affectedRows > 0;
}

export async function cancelDeletionWithToken(pool, token, now = new Date()) {
  const userId = await consumeToken(
    pool, token, 'account_deletion_cancel', now
  );

  if (!userId) return false;

  return cancelDeletion(pool, userId, now);
}

// ---- Pelaksanaan penghapusan ----

function isInvalidFileKey(error) {
  return error?.message === 'ID file tidak valid';
}

async function removePhotos(pool, photoStore, userId) {
  const [rows] = await pool.execute(
    `SELECT id, photo_path
     FROM attendances
     WHERE user_id = ?
       AND photo_path IS NOT NULL`,
    [userId]
  );

  for (const row of rows) {
    try {
      await photoStore.remove(row.photo_path);
    } catch (error) {
      // Kunci yang bukan file sah tidak pernah ada di penyimpanan.
      if (!isInvalidFileKey(error)) throw error;
    }
  }
}

// Menghapus data pribadi dan menganonimkan akun. Setiap langkah aman
// diulang, sehingga proses yang terputus dapat dijalankan lagi.
export async function anonymizeUser(pool, photoStore, userId, now) {
  const [users] = await pool.execute(
    `SELECT id, email
     FROM users
     WHERE id = ?
     LIMIT 1`,
    [userId]
  );

  const user = users[0];

  if (!user) return;

  // File lebih dulu: jika gagal, baris database tetap menunjuk ke file itu
  // dan penghapusan dicoba lagi pada putaran berikutnya.
  await removePhotos(pool, photoStore, userId);

  await pool.execute(
    `UPDATE attendances
     SET photo_path = NULL, lat = NULL, lng = NULL,
         jarak_m = NULL, accuracy_m = NULL
     WHERE user_id = ?`,
    [userId]
  );

  await pool.execute('DELETE FROM sessions WHERE user_id = ?', [userId]);
  await pool.execute('DELETE FROM auth_tokens WHERE user_id = ?', [userId]);

  await pool.execute(
    `UPDATE memberships
     SET status = 'inactive'
     WHERE user_id = ?
       AND status IN ('active','pending')`,
    [userId]
  );

  await pool.execute(
    'DELETE FROM group_invitations WHERE email = ?',
    [user.email]
  );

  await pool.execute(
    'UPDATE group_invitations SET invited_by = NULL WHERE invited_by = ?',
    [userId]
  );

  // Permintaan bergabung lewat Kode UKM (KHA-02) ikut dihapus, dan
  // keputusan yang pernah dibuat akun ini tidak lagi menunjuk ke akunnya.
  await pool.execute(
    'DELETE FROM group_join_requests WHERE user_id = ?',
    [userId]
  );

  await pool.execute(
    'UPDATE group_join_requests SET decided_by = NULL WHERE decided_by = ?',
    [userId]
  );

  // Kata sandi '!' bukan hash bcrypt sah, jadi tidak dapat dipakai login.
  await pool.execute(
    `UPDATE users
     SET name = 'Akun dihapus',
         email = ?,
         password_hash = '!',
         status = 'deleted',
         email_verified_at = NULL,
         password_changed_at = NULL
     WHERE id = ?`,
    [`deleted-${userId}@deleted.invalid`, userId]
  );
}

// Menjalankan permintaan yang masa tunggunya sudah habis.
export async function executeDueDeletions({
  pool,
  photoStore,
  now = new Date(),
  limit = 50,
}) {
  const [due] = await pool.execute(
    `SELECT id, user_id
     FROM account_deletion_requests
     WHERE status = 'scheduled'
       AND execute_after <= ?
     ORDER BY execute_after
     LIMIT ${Math.max(1, Math.floor(Number(limit)))}`,
    [now]
  );

  const result = { completed: 0, failed: [] };

  for (const request of due) {
    try {
      await anonymizeUser(pool, photoStore, request.user_id, now);

      await pool.execute(
        `UPDATE account_deletion_requests
         SET status = 'completed', completed_at = ?
         WHERE id = ?`,
        [now, request.id]
      );

      result.completed += 1;
    } catch (error) {
      // Permintaan tetap 'scheduled' dan dicoba lagi pada putaran berikutnya.
      console.error(
        `Penghapusan akun gagal (permintaan ${request.id}):`, error.message
      );
      result.failed.push({ requestId: request.id, error: error.message });
    }
  }

  return result;
}

// ---- Retensi bukti ----

// Menghapus foto selfie dan koordinat presensi yang lebih tua dari `days`.
// Baris presensi (status dan waktu) tetap untuk rekap UKM.
export async function purgeExpiredEvidence({
  pool,
  photoStore,
  now = new Date(),
  days = EVIDENCE_RETENTION_DAYS,
  batchSize = 500,
  maxBatches = 20,
}) {
  const cutoff = new Date(now.getTime() - days * DAY_MS);
  const result = { purged: 0, failed: 0 };
  const skipped = new Set();

  for (let batch = 0; batch < maxBatches; batch += 1) {
    const [rows] = await pool.execute(
      `SELECT id, photo_path
       FROM attendances
       WHERE created_at < ?
         AND (photo_path IS NOT NULL OR lat IS NOT NULL)
       ORDER BY id
       LIMIT ${Math.max(1, Math.floor(Number(batchSize)))}`,
      [cutoff]
    );

    const fresh = rows.filter((row) => !skipped.has(row.id));

    if (fresh.length === 0) break;

    for (const row of fresh) {
      try {
        if (row.photo_path) {
          try {
            await photoStore.remove(row.photo_path);
          } catch (error) {
            if (!isInvalidFileKey(error)) throw error;
          }
        }

        await pool.execute(
          `UPDATE attendances
           SET photo_path = NULL, lat = NULL, lng = NULL,
               jarak_m = NULL, accuracy_m = NULL
           WHERE id = ?`,
          [row.id]
        );

        result.purged += 1;
      } catch (error) {
        console.error(`Pembersihan bukti gagal (presensi ${row.id}):`, error.message);
        skipped.add(row.id);
        result.failed += 1;
      }
    }

    if (rows.length < batchSize) break;
  }

  return result;
}
