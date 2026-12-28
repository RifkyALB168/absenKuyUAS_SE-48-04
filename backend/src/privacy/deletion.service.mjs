import { hashRecoveryCode } from '../auth/auth.recovery.service.mjs';

// Kebijakan: masa tunggu 7 hari setelah verifikasi kode pemulihan,
// riwayat presensi dianonimkan, dan bukti (foto + koordinat) dihapus
// otomatis 180 hari setelah presensi.
export const DELETION_GRACE_DAYS = 7;
export const EVIDENCE_RETENTION_DAYS = 180;

const DAY_MS = 24 * 60 * 60 * 1000;
const OPEN_STATUSES = "('pending_confirmation','scheduled')";

export function formatDate(value) {
  const date = value instanceof Date ? value : new Date(value);

  return new Intl.DateTimeFormat('id-ID', {
    dateStyle: 'long',
    timeZone: 'Asia/Jakarta',
  }).format(date);
}

// Memverifikasi pemilik akun dengan kode pemulihan dan langsung
// menjadwalkan penghapusan dalam satu transaksi.
export async function scheduleDeletionWithRecoveryCode(
  pool,
  { username, code },
  now = new Date(),
) {
  if (
    typeof username !== 'string' || !username.trim()
    || typeof code !== 'string' || !code
  ) {
    return null;
  }

  const connection = await pool.getConnection();
  let transactionStarted = false;

  try {
    await connection.beginTransaction();
    transactionStarted = true;

    // Kunci baris akun lebih dulu, urutan yang sama dengan reset kata sandi,
    // agar dua proses yang memakai kode yang sama tidak saling menunggu.
    const [users] = await connection.execute(
      `SELECT id, username
       FROM users
       WHERE username = ? AND status = 'active'
       LIMIT 1
       FOR UPDATE`,
      [username.trim()],
    );

    const user = users[0];

    // Masa berlaku kode dibandingkan dengan jam database, sama seperti saat
    // kode sementara diterbitkan.
    const consumed = user && (await connection.execute(
      `UPDATE account_recovery_codes
       SET used_at = NOW()
       WHERE user_id = ?
         AND code_hash = ?
         AND used_at IS NULL
         AND revoked_at IS NULL
         AND (expires_at IS NULL OR expires_at > NOW())`,
      [user.id, hashRecoveryCode(code)],
    ))[0].affectedRows === 1;

    if (!consumed) {
      await connection.rollback();
      transactionStarted = false;
      return null;
    }

    const [openRows] = await connection.execute(
      `SELECT id, status, execute_after
       FROM account_deletion_requests
       WHERE user_id = ?
         AND status IN ${OPEN_STATUSES}
       ORDER BY id DESC
       LIMIT 1
       FOR UPDATE`,
      [user.id],
    );

    const open = openRows[0];
    let executeAfter;

    if (open?.status === 'scheduled') {
      executeAfter = new Date(open.execute_after);
    } else {
      executeAfter = new Date(
        now.getTime() + DELETION_GRACE_DAYS * DAY_MS,
      );

      if (open) {
        await connection.execute(
          `UPDATE account_deletion_requests
           SET status = 'scheduled',
               confirmed_at = ?,
               execute_after = ?
           WHERE id = ?
             AND status = 'pending_confirmation'`,
          [now, executeAfter, open.id],
        );
      } else {
        await connection.execute(
          `INSERT INTO account_deletion_requests
             (user_id, status, requested_at, confirmed_at, execute_after)
           VALUES (?, 'scheduled', ?, ?, ?)`,
          [user.id, now, now, executeAfter],
        );
      }
    }

    await connection.execute(
      `INSERT INTO account_recovery_audit
         (user_id, actor_type, actor_identifier, action, reason)
       VALUES (?, 'user', ?, 'consumed', 'account_deletion')`,
      [user.id, user.username],
    );

    await connection.commit();
    transactionStarted = false;

    return { executeAfter: executeAfter.toISOString() };
  } catch (error) {
    if (transactionStarted) {
      await connection.rollback();
    }
    throw error;
  } finally {
    connection.release();
  }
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

// Membatalkan permintaan terbuka milik pengguna. true jika ada yang dibatalkan.
export async function cancelDeletion(pool, userId, now = new Date()) {
  const [result] = await pool.execute(
    `UPDATE account_deletion_requests
     SET status = 'cancelled', cancelled_at = ?
     WHERE user_id = ?
       AND status IN ${OPEN_STATUSES}`,
    [now, userId]
  );

  return result.affectedRows > 0;
}

// ---- Pelaksanaan penghapusan ----

function isInvalidFileKey(error) {
  return error?.message === 'ID file tidak valid';
}

// Anggota yang mengajukan izin lalu tetap hadir punya dua file: selfie di
// attendances dan bukti izin di leave_requests.
async function removeFiles(photoStore, keys) {
  for (const key of new Set(keys.filter(Boolean))) {
    try {
      await photoStore.remove(key);
    } catch (error) {
      // Kunci yang bukan file sah tidak pernah ada di penyimpanan.
      if (!isInvalidFileKey(error)) throw error;
    }
  }
}

async function removePhotos(pool, photoStore, userId) {
  const [rows] = await pool.execute(
    `SELECT a.photo_path, l.evidence_path
     FROM attendances a
     LEFT JOIN leave_requests l ON l.attendance_id = a.id
     WHERE a.user_id = ?`,
    [userId]
  );

  await removeFiles(
    photoStore,
    rows.flatMap((row) => [row.photo_path, row.evidence_path]),
  );
}

// Menghapus data pribadi dan menganonimkan akun. Setiap langkah aman
// diulang, sehingga proses yang terputus dapat dijalankan lagi.
export async function anonymizeUser(pool, photoStore, userId, now) {
  const [users] = await pool.execute(
    `SELECT id, email, username, nim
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

  // Alasan izin/sakit dapat memuat data kesehatan. Barisnya tetap ada untuk rekap.
  await pool.execute(
    `UPDATE leave_requests
     SET reason = '', evidence_path = ''
     WHERE attendance_id IN (SELECT id FROM attendances WHERE user_id = ?)`,
    [userId]
  );

  await pool.execute(
    'UPDATE leave_requests SET decided_by = NULL WHERE decided_by = ?',
    [userId]
  );

  await pool.execute('DELETE FROM sessions WHERE user_id = ?', [userId]);
  await pool.execute('DELETE FROM auth_tokens WHERE user_id = ?', [userId]);
  await pool.execute(
    'DELETE FROM account_recovery_codes WHERE user_id = ?',
    [userId],
  );

  // Pertahankan audit, tetapi hilangkan identitas yang dapat dikenali.
  await pool.execute(
    `UPDATE account_recovery_audit
     SET actor_identifier = 'account_deleted',
         reason = 'account_deleted'
     WHERE user_id = ?`,
    [userId],
  );

  await pool.execute(
    `UPDATE memberships
     SET status = 'inactive'
     WHERE user_id = ?
       AND status IN ('active','pending')`,
    [userId]
  );

  if (user.email) {
    await pool.execute(
      'DELETE FROM group_invitations WHERE email = ?',
      [user.email]
    );
  }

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
         username = NULL,
         nim = NULL,
         email = NULL,
         password_hash = '!',
         status = 'deleted',
         email_verified_at = NULL,
         password_changed_at = NULL
     WHERE id = ?`,
    [userId]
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

// Menghapus foto selfie, bukti izin, dan koordinat presensi yang lebih tua
// dari `days`.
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
      `SELECT a.id, a.photo_path, l.evidence_path
       FROM attendances a
       LEFT JOIN leave_requests l ON l.attendance_id = a.id
       WHERE a.created_at < ?
         AND (a.photo_path IS NOT NULL OR a.lat IS NOT NULL
              OR l.evidence_path <> '')
       ORDER BY a.id
       LIMIT ${Math.max(1, Math.floor(Number(batchSize)))}`,
      [cutoff]
    );

    const fresh = rows.filter((row) => !skipped.has(row.id));

    if (fresh.length === 0) break;

    for (const row of fresh) {
      try {
        await removeFiles(photoStore, [row.photo_path, row.evidence_path]);

        await pool.execute(
          "UPDATE leave_requests SET evidence_path = '' WHERE attendance_id = ?",
          [row.id]
        );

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
