import express from 'express';
import { requireAnggotaAccount } from '../auth/auth.middleware.mjs';
import { imageType, maxPhotoBytes } from '../attendance/route.mjs';
import { jsonErrorHandler } from '../common/error-handler.mjs';
import { createRequirePengurus, isValidId } from '../groups/access.mjs';

const maxReasonLength = 200;
const decisions = new Set(['izin_disetujui', 'izin_ditolak']);

/**
 * Pengajuan izin/sakit dan keputusan Pengurus (S1).
 *
 * Status hanya disimpan di `attendances.status`, yang juga dibaca riwayat dan
 * rekap. Tabel `leave_requests` menyimpan jenis, alasan, bukti, dan pemutusnya.
 */
export function createLeavesRouter({ authenticate, multer, pool, photoStore }) {
  const router = express.Router();
  const requireLeavePengurus = createRequireLeavePengurus({ pool });
  const upload = multer({
    storage: multer.memoryStorage(),
    // Alasan sampai 200 karakter bisa memakai 4 byte per karakter.
    limits: { fileSize: maxPhotoBytes, files: 1, fields: 2, fieldSize: 1024 },
  }).single('evidence');

  router.post(
    '/events/:id/leaves',
    authenticate,
    requireAnggotaAccount({ code: 'FORBIDDEN' }),
    (req, res, next) => {
      upload(req, res, (error) => (error ? invalidEvidence(res) : next()));
    },
    createSubmitHandler({ pool, photoStore }),
  );

  router.get(
    '/groups/:groupId/leaves',
    authenticate,
    createRequirePengurus({ pool }),
    async (req, res) => {
      const [rows] = await pool.execute(
        `SELECT l.id, l.type, l.reason, a.status, u.name, u.username, u.nim,
                e.title AS event_title,
                DATE_FORMAT(e.window_open, '%Y-%m-%dT%H:%i:%sZ') AS window_open,
                DATE_FORMAT(l.created_at, '%Y-%m-%dT%H:%i:%sZ') AS submitted_at
           FROM leave_requests l
           JOIN attendances a ON a.id = l.attendance_id
                AND a.status IN ('izin_pending', 'izin_disetujui', 'izin_ditolak')
           JOIN events e ON e.id = a.event_id AND e.status <> 'cancelled'
           JOIN users u ON u.id = a.user_id
          WHERE e.group_id = ?
          ORDER BY CASE WHEN a.status = 'izin_pending' THEN 0 ELSE 1 END,
                   l.created_at DESC, l.id DESC
          LIMIT 200`,
        [req.params.groupId],
      );
      return res
        .set('Cache-Control', 'no-store')
        .status(200)
        .json({ data: rows });
    },
  );

  router.get(
    '/leaves/:id/evidence',
    authenticate,
    requireLeavePengurus,
    async (req, res) => {
      // Kosong setelah bukti dihapus oleh retensi atau penghapusan akun.
      const file = req.leave.evidence_path
        ? await photoStore.get(req.leave.evidence_path)
        : null;
      if (!file) {
        return res.status(404).json({
          code: 'PHOTO_NOT_FOUND',
          message: 'Foto bukti tidak ditemukan.',
        });
      }
      return res
        .set({
          'Content-Type': file.mimeType,
          'Cache-Control': 'private, no-store',
          'X-Content-Type-Options': 'nosniff',
        })
        .status(200)
        .send(file.buffer);
    },
  );

  router.patch(
    '/leaves/:id',
    authenticate,
    requireLeavePengurus,
    async (req, res) => {
      const status = req.body?.status;
      if (!decisions.has(status)) {
        return res.status(400).json({ code: 'INVALID_REQUEST' });
      }
      const decided = await inTransaction(pool, async (connection) => {
        // Syarat status mencegah dua Pengurus saling menimpa keputusan.
        const [update] = await connection.execute(
          `UPDATE attendances SET status = ?
            WHERE id = ? AND status = 'izin_pending'`,
          [status, req.leave.attendance_id],
        );
        if (update.affectedRows === 0) return false;
        await connection.execute(
          'UPDATE leave_requests SET decided_by = ?, decided_at = ? WHERE id = ?',
          [req.user.id, toSqlUtc(new Date()), req.leave.id],
        );
        return true;
      });
      if (!decided) {
        return res.status(409).json({
          code: 'LEAVE_ALREADY_DECIDED',
          message:
            'Pengajuan ini sudah diputuskan atau anggota sudah presensi.',
        });
      }
      return res.status(200).json({ data: { id: req.leave.id, status } });
    },
  );

  router.use(jsonErrorHandler);

  return router;
}

export function createSubmitHandler({ pool, photoStore }) {
    return async (req, res) => {
    const { id: eventId } = req.params;
    const requestId = req.get('Idempotency-Key');
    if (!isValidId(eventId) || !/^[a-f0-9]{32}$/.test(requestId ?? '')) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }
    const type = req.body?.type;
    const reason = req.body?.reason?.toString().trim() ?? '';
    if (!['sakit', 'izin'].includes(type)) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }
    if (!reason || [...reason].length > maxReasonLength) {
      return res.status(422).json({
        code: 'INVALID_REASON',
        message: `Isi alasan, paling banyak ${maxReasonLength} karakter.`,
      });
    }
    const evidenceType = imageType(req.file?.buffer);
    if (!evidenceType) return invalidEvidence(res);

    const now = new Date();
    let evidenceKey;
    let committing = false;
    try {
      const { status, body } = await inTransaction(
        pool,
        async (connection) => {
          // Kunci kegiatan yang sama dengan presensi, jadi keduanya berurutan.
          const [[event]] = await connection.execute(
            `SELECT DATE_FORMAT(e.window_close, '%Y-%m-%dT%H:%i:%sZ') AS window_close
               FROM events e
               JOIN user_groups g ON g.id = e.group_id AND g.status = 'active'
               JOIN memberships m ON m.group_id = g.id AND m.user_id = ?
                    AND m.status = 'active' AND m.role = 'user'
               JOIN users u ON u.id = m.user_id AND u.status = 'active'
              WHERE e.id = ? AND e.status = 'published'
                FOR UPDATE`,
            [req.user.id, eventId],
          );
          if (!event) {
            return reply(403, 'FORBIDDEN', 'Anda tidak bisa mengajukan izin untuk kegiatan ini.');
          }

          const [[previous]] = await connection.execute(
            `SELECT l.id, a.request_id, a.status
               FROM attendances a
               LEFT JOIN leave_requests l ON l.attendance_id = a.id
              WHERE a.event_id = ? AND a.user_id = ?`,
            [eventId, req.user.id],
          );
          if (previous?.id && previous.request_id === requestId) {
            const { id, status } = previous;
            return { status: 200, body: { data: { id, status } } };
          }
          if (previous) {
            return previous.status.startsWith('izin_')
              ? reply(409, 'LEAVE_EXISTS', 'Anda sudah mengajukan izin untuk kegiatan ini.')
              : reply(409, 'ALREADY_ATTENDED', 'Presensi untuk kegiatan ini sudah tercatat.');
          }
          if (now >= new Date(event.window_close)) {
            return reply(422, 'LEAVE_CLOSED', 'Pengajuan izin ditutup karena jendela presensi sudah berakhir.');
          }

          evidenceKey = await photoStore.put(req.file.buffer, evidenceType);
          const createdAt = toSqlUtc(now);
          const [attendance] = await connection.execute(
            `INSERT INTO attendances
               (event_id, user_id, photo_path, status, request_id, created_at)
             VALUES (?, ?, ?, 'izin_pending', ?, ?)`,
            [eventId, req.user.id, evidenceKey, requestId, createdAt],
          );
          const [leave] = await connection.execute(
            `INSERT INTO leave_requests
               (attendance_id, type, reason, evidence_path, created_at)
             VALUES (?, ?, ?, ?, ?)`,
            [attendance.insertId, type, reason, evidenceKey, createdAt],
          );
          return {
            status: 201,
            body: { data: { id: leave.insertId, status: 'izin_pending' } },
          };
        },
        () => {
          committing = true;
        },
      );
      return res.status(status).json(body);
    } catch (error) {
      // Saat hasil commit tidak pasti, file dipertahankan.
      if (evidenceKey && !committing) {
        await photoStore.remove(evidenceKey).catch(() => {});
      }
      throw error;
    }
  };
}

/** Mengisi `req.leave` jika pemilik sesi Pengurus aktif UKM kegiatannya. */
function createRequireLeavePengurus({ pool }) {
  return async (req, res, next) => {
    const { id } = req.params;
    if (!isValidId(id)) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }
    const [[leave]] = await pool.execute(
      `SELECT l.id, l.attendance_id, l.evidence_path
         FROM leave_requests l
         JOIN attendances a ON a.id = l.attendance_id
         JOIN events e ON e.id = a.event_id
         JOIN user_groups g ON g.id = e.group_id AND g.status = 'active'
         JOIN memberships m ON m.group_id = g.id AND m.user_id = ?
              AND m.role = 'pengurus_ukm' AND m.status = 'active'
        WHERE l.id = ?`,
      [req.user.id, id],
    );
    if (!leave) {
      return res.status(403).json({
        code: 'FORBIDDEN',
        message: 'Anda bukan Pengurus aktif di UKM pengajuan ini.',
      });
    }
    req.leave = leave;
    return next();
  };
}

async function inTransaction(pool, action, beforeCommit) {
  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();
    const result = await action(connection);
    beforeCommit?.();
    await connection.commit();
    connection.release();
    return result;
  } catch (error) {
    try {
      await connection.rollback();
      connection.release();
    } catch {
      connection.destroy();
    }
    throw error;
  }
}

function reply(status, code, message) {
  return { status, body: { code, message } };
}

function invalidEvidence(res) {
  return res.status(400).json({
    code: 'INVALID_EVIDENCE',
    message: 'Lampirkan foto bukti JPEG, PNG, atau WebP sampai 2 MB.',
  });
}

function toSqlUtc(date) {
  return date.toISOString().slice(0, 19).replace('T', ' ');
}
