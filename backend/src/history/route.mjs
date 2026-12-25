import { isParticipant } from '../recap/recap.mjs';

const positiveIdPattern = /^[1-9]\d{0,19}$/;

const allowedPhotoMimeTypes = new Set([
  'image/jpeg',
  'image/png',
  'image/webp',
]);

const statusFilterMap = {
  hadir: ['hadir'],
  izin: ['izin_pending', 'izin_disetujui'],
  izin_pending: ['izin_pending'],
  izin_disetujui: ['izin_disetujui'],
  izin_ditolak: ['izin_ditolak'],
  ditolak: ['ditolak', 'izin_ditolak'],
};

const historySelectSql = `
  SELECT a.id,
         a.event_id,
         a.user_id,
         a.lat,
         a.lng,
         a.jarak_m AS distance_m,
         a.accuracy_m,
         a.photo_path,
         a.status,
         DATE_FORMAT(a.created_at, '%Y-%m-%dT%H:%i:%s.%fZ') AS recorded_at,
         e.title AS event_title,
         e.lat AS event_lat,
         e.lng AS event_lng,
         e.radius_m,
         e.address,
         g.name AS group_name,
         l.type AS leave_type,
         l.reason AS leave_reason
    FROM attendances a
    JOIN events e ON e.id = a.event_id
    JOIN user_groups g ON g.id = e.group_id
    LEFT JOIN leave_requests l ON l.attendance_id = a.id
`;

export function registerHistoryRoutes(
  router,
  { authenticate, pool, photoStore, publicBaseUrl },
) {
  router.get(
    '/attendances/me/score',
    authenticate,
    createMyScoreHandler({ pool }),
  );
  router.get(
    '/attendances/me',
    authenticate,
    createListMyHistoryHandler({ pool, publicBaseUrl }),
  );
  router.get(
    '/attendances/:id/photo',
    authenticate,
    createHistoryPhotoHandler({ pool, photoStore }),
  );
  router.get(
    '/attendances/:id',
    authenticate,
    createHistoryDetailHandler({ pool, publicBaseUrl }),
  );
}

export function createMyScoreHandler({ pool, now = () => new Date() } = {}) {
  return async (req, res, next) => {
    const userId = req.user?.id;
    if (!userId) return res.status(401).json({ code: 'UNAUTHENTICATED' });

    const rawGroupId = req.query?.group_id?.toString().trim();
    let groupId = null;
    if (rawGroupId) {
      if (!positiveIdPattern.test(rawGroupId)) {
        return res.status(400).json({ code: 'INVALID_REQUEST' });
      }
      groupId = Number(rawGroupId);
    }

    try {
      if (groupId !== null) {
        const [accessRows] = await pool.execute(
          `SELECT 1 AS allowed
             FROM memberships
            WHERE user_id = ? AND group_id = ? AND status IN ('active', 'inactive')
            UNION
           SELECT 1 AS allowed
             FROM attendances a
             JOIN events e ON e.id = a.event_id
            WHERE a.user_id = ? AND e.group_id = ?
            LIMIT 1`,
          [userId, groupId, userId, groupId],
        );
        if (accessRows.length === 0) {
          return res.status(403).json({
            code: 'FORBIDDEN',
            message: 'Anda tidak memiliki akses untuk melihat skor UKM ini.',
          });
        }
      }

      const params = [userId];
      let groupClause = '';
      if (groupId !== null) {
        groupClause = 'AND e.group_id = ?';
        params.push(groupId);
      }

      const [rows] = await pool.execute(
        `SELECT e.id AS event_id,
                e.group_id,
                e.status AS event_status,
                DATE_FORMAT(e.window_open, '%Y-%m-%dT%H:%i:%sZ') AS window_open,
                DATE_FORMAT(e.window_close, '%Y-%m-%dT%H:%i:%sZ') AS window_close,
                u.status AS user_status,
                m.status AS member_status,
                m.joined_at,
                m.left_at,
                m.created_at AS member_since,
                a.id AS attendance_id,
                a.status AS attendance_status
           FROM events e
           JOIN users u ON u.id = ?
           LEFT JOIN memberships m ON m.user_id = u.id AND m.group_id = e.group_id
           LEFT JOIN attendances a ON a.user_id = u.id AND a.event_id = e.id
          WHERE e.status IN ('published', 'completed')
            AND (m.user_id IS NOT NULL OR a.id IS NOT NULL)
            ${groupClause}`,
        params,
      );

      const currentTime = now();
      const counts = {
        hadir: 0,
        izin_disetujui: 0,
        izin_pending: 0,
        izin_ditolak: 0,
        ditolak: 0,
        tidak_hadir: 0,
      };

      for (const row of rows) {
        const event = {
          status: row.event_status,
          window_open: row.window_open,
          window_close: row.window_close,
        };
        const normalizedRow = {
          ...row,
          joined_at: toDate(row.joined_at),
          left_at: toDate(row.left_at),
          member_since: toDate(row.member_since),
        };
        if (!isParticipant(normalizedRow, event)) continue;
        const closed = new Date(event.window_close) <= currentTime;
        if (!closed && !row.attendance_id) continue;

        const status = row.attendance_status ?? 'tidak_hadir';
        if (status in counts) counts[status] += 1;
      }

      const eligibleEvents = Object.values(counts).reduce((a, b) => a + b, 0);
      const countedEvents = eligibleEvents - counts.izin_disetujui;
      const scorePercent =
        countedEvents > 0
          ? Number(((counts.hadir / countedEvents) * 100).toFixed(1))
          : null;

      res.setHeader('Cache-Control', 'no-store');
      return res.status(200).json({
        data: {
          group_id: groupId,
          eligible_events: eligibleEvents,
          counted_events: countedEvents,
          ...counts,
          score_percent: scorePercent,
        },
      });
    } catch (error) {
      return next(error);
    }
  };
}

export function createListMyHistoryHandler({ pool, publicBaseUrl } = {}) {
  return async (req, res, next) => {
    const userId = req.user?.id;
    if (!userId) return res.status(401).json({ code: 'UNAUTHENTICATED' });

    const rawStatus = req.query?.status?.toString().trim().toLowerCase();
    let statuses = null;
    if (rawStatus && rawStatus !== 'semua') {
      statuses = statusFilterMap[rawStatus];
      if (!statuses) {
        return res.status(400).json({ code: 'INVALID_STATUS' });
      }
    }

    try {
      const params = [userId];
      let whereClause = 'WHERE a.user_id = ?';
      if (statuses) {
        whereClause += ` AND a.status IN (${statuses.map(() => '?').join(', ')})`;
        params.push(...statuses);
      }

      const [rows] = await pool.execute(
        `${historySelectSql}
         ${whereClause}
         ORDER BY a.created_at DESC, a.id DESC`,
        params,
      );

      return res.status(200).json({
        data: rows.map((row) => serializeHistoryRow(row, req, publicBaseUrl)),
      });
    } catch (error) {
      return next(error);
    }
  };
}

export function createHistoryDetailHandler({ pool, publicBaseUrl } = {}) {
  return async (req, res, next) => {
    try {
      const row = await findOwnedRow({
        pool,
        sql: `${historySelectSql} WHERE a.id = ? LIMIT 1`,
        req,
        res,
        forbiddenMessage: 'Anda tidak memiliki akses untuk melihat riwayat ini.',
      });
      if (!row) return;

      return res.status(200).json({
        data: serializeHistoryRow(row, req, publicBaseUrl),
      });
    } catch (error) {
      return next(error);
    }
  };
}

export function createHistoryPhotoHandler({ pool, photoStore } = {}) {
  return async (req, res, next) => {
    try {
      const row = await findOwnedRow({
        pool,
        sql: 'SELECT user_id, photo_path FROM attendances WHERE id = ? LIMIT 1',
        req,
        res,
        forbiddenMessage: 'Anda tidak memiliki akses ke foto bukti ini.',
      });
      if (!row) return;
      const photoKey = row.photo_path?.trim();
      if (!photoKey) {
        return res.status(404).json({ code: 'PHOTO_NOT_FOUND' });
      }

      const file = await photoStore.get(photoKey);
      if (
        !file ||
        !Buffer.isBuffer(file.buffer) ||
        !allowedPhotoMimeTypes.has(file.mimeType)
      ) {
        return res.status(404).json({ code: 'PHOTO_NOT_FOUND' });
      }

      res.setHeader('Content-Type', file.mimeType);
      res.setHeader('Cache-Control', 'private, no-store');
      res.setHeader('X-Content-Type-Options', 'nosniff');
      return res.status(200).send(file.buffer);
    } catch (error) {
      return next(error);
    }
  };
}

async function findOwnedRow({ pool, sql, req, res, forbiddenMessage }) {
  const userId = req.user?.id;
  const attendanceId = req.params?.id;
  if (!userId) {
    res.status(401).json({ code: 'UNAUTHENTICATED' });
    return null;
  }
  if (!positiveIdPattern.test(attendanceId ?? '')) {
    res.status(400).json({ code: 'INVALID_REQUEST' });
    return null;
  }

  const [[row]] = await pool.execute(sql, [attendanceId]);
  if (!row) {
    res.status(404).json({
      code: 'NOT_FOUND',
      message: 'Data riwayat kehadiran tidak ditemukan.',
    });
    return null;
  }
  if (String(row.user_id) !== String(userId)) {
    res.status(403).json({ code: 'FORBIDDEN', message: forbiddenMessage });
    return null;
  }
  return row;
}

const toNum = (value) => (value == null ? null : Number(value));
const toDate = (value) =>
  value == null ? null : value instanceof Date ? value : new Date(value);

function serializeHistoryRow(row, req, publicBaseUrl) {
  const isLeave =
    typeof row.status === 'string' && row.status.startsWith('izin_');
  const hasPhoto =
    typeof row.photo_path === 'string' && row.photo_path.trim().length > 0;
  return {
    id: row.id,
    event_id: row.event_id,
    event_title: row.event_title,
    group_name: row.group_name,
    status: row.status,
    recorded_at: row.recorded_at,
    distance_m: toNum(row.distance_m),
    accuracy_m: toNum(row.accuracy_m),
    radius_m: toNum(row.radius_m),
    lat: toNum(row.lat),
    lng: toNum(row.lng),
    event_lat: toNum(row.event_lat),
    event_lng: toNum(row.event_lng),
    address: row.address,
    leave_type: isLeave ? (row.leave_type ?? null) : null,
    reason: isLeave ? (row.leave_reason ?? null) : null,
    photo_url: hasPhoto ? buildPhotoUrl(row.id, req, publicBaseUrl) : null,
  };
}

function buildPhotoUrl(attendanceId, req, publicBaseUrl) {
  const path = `/attendances/${attendanceId}/photo`;
  const configured = publicBaseUrl?.replace(/\/+$/, '');
  if (configured) return `${configured}${path}`;

  const host = typeof req.get === 'function' ? req.get('host') : null;
  if (!host) return path;
  const protocol = req.protocol || 'https';
  const basePath = (req.baseUrl || '').replace(/\/+$/, '');
  return `${protocol}://${host}${basePath}${path}`;
}
