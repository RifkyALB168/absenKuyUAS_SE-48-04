import express from 'express';

import { jsonErrorHandler } from '../common/error-handler.mjs';
import { isValidId } from '../groups/access.mjs';
import { loadRecap, recapFileName, recapToCsv } from './recap.mjs';

const photoTypes = new Set(['image/jpeg', 'image/png', 'image/webp']);

/**
 * Rekap kegiatan untuk Pengurus UKM pemilik kegiatan.
 *
 * `photoStore.get(key)` sama dengan yang dipakai riwayat dan mengembalikan
 * `{ buffer, mimeType }`. Tanpa photoStore, endpoint foto menjawab 503.
 */
export function createRecapRouter({ authenticate, pool, photoStore }) {
  const router = express.Router();
  const requireEventPengurus = createRequireEventPengurus({ pool });

  router.get(
    '/events/:id/attendances',
    authenticate,
    requireEventPengurus,
    async (req, res) => {
      const data = await loadRecap({ pool, event: req.event });
      return res.set('Cache-Control', 'no-store').status(200).json({ data });
    },
  );

  router.get(
    '/events/:id/attendances.csv',
    authenticate,
    requireEventPengurus,
    async (req, res) => {
      const recap = await loadRecap({ pool, event: req.event });
      return res
        .set({
          'Cache-Control': 'no-store',
          'Content-Type': 'text/csv; charset=utf-8',
          'Content-Disposition': `attachment; filename="${recapFileName(recap)}"`,
        })
        .status(200)
        .send(recapToCsv(recap));
    },
  );

  router.get(
    '/events/:id/attendances/:attendanceId/photo',
    authenticate,
    requireEventPengurus,
    async (req, res) => {
      const { attendanceId } = req.params;
      if (!isValidId(attendanceId)) {
        return res.status(400).json({ code: 'INVALID_REQUEST' });
      }
      const [[row]] = await pool.execute(
        `SELECT photo_path FROM attendances
          WHERE id = ? AND event_id = ? AND status IN ('hadir', 'ditolak')`,
        [attendanceId, req.event.id],
      );
      if (!row) return photoNotFound(res);
      if (!photoStore) {
        return res.status(503).json({
          code: 'PHOTO_UNAVAILABLE',
          message: 'Penyimpanan foto belum tersedia.',
        });
      }
      const file = await photoStore.get(row.photo_path);
      if (!Buffer.isBuffer(file?.buffer) || !photoTypes.has(file.mimeType)) {
        return photoNotFound(res);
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

  router.use(jsonErrorHandler);

  return router;
}

/**
 * Mengisi `req.event` jika pemilik sesi adalah Pengurus aktif UKM-nya.
 * Kegiatan yang tidak ada dan kegiatan UKM lain sama-sama dijawab 403.
 */
function createRequireEventPengurus({ pool }) {
  return async (req, res, next) => {
    const { id } = req.params;
    if (!isValidId(id)) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }
    const [[event]] = await pool.execute(
      `SELECT e.id, e.group_id, e.title, e.address, e.lat, e.lng, e.radius_m,
              e.status,
              DATE_FORMAT(e.window_open, '%Y-%m-%dT%H:%i:%sZ') AS window_open,
              DATE_FORMAT(e.window_close, '%Y-%m-%dT%H:%i:%sZ') AS window_close
         FROM events e
         JOIN user_groups g ON g.id = e.group_id AND g.status = 'active'
         JOIN memberships m ON m.group_id = g.id AND m.user_id = ?
              AND m.role = 'pengurus_ukm' AND m.status = 'active'
        WHERE e.id = ?`,
      [req.user.id, id],
    );
    if (!event) {
      return res.status(403).json({
        code: 'FORBIDDEN',
        message: 'Anda bukan Pengurus aktif di UKM kegiatan ini.',
      });
    }
    req.event = { ...event, lat: Number(event.lat), lng: Number(event.lng) };
    return next();
  };
}

function photoNotFound(res) {
  return res.status(404).json({
    code: 'PHOTO_NOT_FOUND',
    message: 'Foto bukti tidak ditemukan.',
  });
}
