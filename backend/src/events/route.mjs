const positiveIdPattern = /^[1-9]\d{0,19}$/;

const minRadiusMeters = 30;

const allowedEventStatuses = new Set(['published', 'cancelled']);

// Access join diduplikasi inline per query (lihat backend/src/attendance/route.mjs):
// hanya member aktif dari UKM yang memiliki grup event boleh membaca event.
const accessJoinSql = `
   JOIN user_groups g ON g.id = e.group_id AND g.status = 'active'
   JOIN memberships m ON m.group_id = g.id AND m.user_id = ? AND m.status = 'active'
   JOIN users u ON u.id = m.user_id AND u.status = 'active' AND u.email_verified_at IS NOT NULL
`;

const eventColumnsSql = `
  e.id,
  e.group_id,
  e.title,
  e.description,
  DATE_FORMAT(e.schedule, '%Y-%m-%dT%H:%i:%s.%fZ') AS schedule,
  DATE_FORMAT(e.window_open, '%Y-%m-%dT%H:%i:%s.%fZ') AS window_open,
  DATE_FORMAT(e.window_close, '%Y-%m-%dT%H:%i:%s.%fZ') AS window_close,
  e.lat,
  e.lng,
  e.address,
  e.radius_m,
  e.status,
  e.creator_id,
  DATE_FORMAT(e.created_at, '%Y-%m-%dT%H:%i:%s.%fZ') AS created_at,
  DATE_FORMAT(e.updated_at, '%Y-%m-%dT%H:%i:%s.%fZ') AS updated_at
`;

export function registerEventsRoutes(router, { authenticate, pool }) {
  router.get('/groups/:id/events', authenticate, createListEventsHandler({ pool }));
  router.post('/groups/:id/events', authenticate, createCreateEventHandler({ pool }));
  router.get('/events/:id', authenticate, createGetEventHandler({ pool }));
  router.patch('/events/:id', authenticate, createPatchEventHandler({ pool }));
}

export function createListEventsHandler({ pool }) {
  return async (req, res, next) => {
    const gate = gateRequest(req, res);
    if (!gate) return;
    const { userId, groupId } = gate;

    try {
      const membership = await findMembership({ pool, userId, groupId });
      if (!membership) {
        return res.status(403).json({
          code: 'FORBIDDEN',
          message: 'Anda bukan anggota aktif untuk UKM ini.',
        });
      }

      const [rows] = await pool.execute(
        `SELECT ${eventColumnsSql}
           FROM events e
           ${accessJoinSql}
          WHERE e.group_id = ? AND e.status <> 'cancelled'
          ORDER BY e.window_open ASC, e.id ASC`,
        [userId, groupId],
      );

      return res.status(200).json({ data: rows.map(serializeEvent) });
    } catch (error) {
      return next(error);
    }
  };
}

export function createCreateEventHandler({ pool }) {
  return async (req, res, next) => {
    const gate = gateRequest(req, res);
    if (!gate) return;
    const { userId, groupId } = gate;

    try {
      const membership = await findMembership({ pool, userId, groupId });
      if (!membership || membership.role !== 'pengurus_ukm') {
        return res.status(403).json({
          code: 'FORBIDDEN',
          message: 'Hanya pengurus UKM yang dapat membuat event.',
        });
      }

      const input = validateEventInput(req.body);
      if (input.code) return res.status(400).json(input);

      const [insert] = await pool.execute(
        `INSERT INTO events
          (group_id, title, description, schedule, window_open, window_close,
           lat, lng, address, radius_m, status, creator_id)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'published', ?)`,
        [
          groupId,
          input.title,
          input.description,
          toSqlUtc(input.schedule),
          toSqlUtc(input.window_open),
          toSqlUtc(input.window_close),
          input.lat,
          input.lng,
          input.address,
          input.radius_m,
          userId,
        ],
      );

      const [[created]] = await pool.execute(
        `SELECT ${eventColumnsSql}
           FROM events e
          WHERE e.id = ? LIMIT 1`,
        [insert.insertId],
      );

      return res.status(201).json({ data: serializeEvent(created) });
    } catch (error) {
      return next(error);
    }
  };
}

export function createGetEventHandler({ pool }) {
  return async (req, res, next) => {
    const gate = gateRequest(req, res);
    if (!gate) return;
    const { userId, eventId } = gate;

    try {
      if (!(await eventExists({ pool, eventId }))) {
        return notFound(res);
      }

      const [[row]] = await pool.execute(
        `SELECT ${eventColumnsSql}
           FROM events e
           ${accessJoinSql}
          WHERE e.id = ? LIMIT 1`,
        [userId, eventId],
      );
      if (!row) {
        return res.status(403).json({
          code: 'FORBIDDEN',
          message: 'Anda bukan anggota aktif untuk UKM pemilik event ini.',
        });
      }

      return res.status(200).json({ data: serializeEvent(row) });
    } catch (error) {
      return next(error);
    }
  };
}

export function createPatchEventHandler({ pool }) {
  return async (req, res, next) => {
    const gate = gateRequest(req, res);
    if (!gate) return;
    const { userId, eventId } = gate;

    try {
      if (!(await eventExists({ pool, eventId }))) {
        return notFound(res);
      }

      const [[current]] = await pool.execute(
        `SELECT ${eventColumnsSql}, m.role
           FROM events e
           ${accessJoinSql}
          WHERE e.id = ? LIMIT 1`,
        [userId, eventId],
      );
      if (!current || current.role !== 'pengurus_ukm') {
        return res.status(403).json({
          code: 'FORBIDDEN',
          message: 'Hanya pengurus UKM yang dapat mengubah event.',
        });
      }

      // Last-write-wins: tidak ada lock dan tidak ada kolom versi.
      const merged = mergeEventInput(current, req.body);
      if (merged.code) return res.status(400).json(merged);

      await pool.execute(
        `UPDATE events
            SET title = ?, description = ?, schedule = ?, window_open = ?,
                window_close = ?, lat = ?, lng = ?, address = ?, radius_m = ?,
                status = ?, updated_at = UTC_TIMESTAMP()
          WHERE id = ?`,
        [
          merged.title,
          merged.description,
          toSqlUtc(merged.schedule),
          toSqlUtc(merged.window_open),
          toSqlUtc(merged.window_close),
          merged.lat,
          merged.lng,
          merged.address,
          merged.radius_m,
          merged.status,
          eventId,
        ],
      );

      const [[updated]] = await pool.execute(
        `SELECT ${eventColumnsSql}
           FROM events e
          WHERE e.id = ? LIMIT 1`,
        [eventId],
      );

      return res.status(200).json({ data: serializeEvent(updated) });
    } catch (error) {
      return next(error);
    }
  };
}

function gateRequest(req, res) {
  const userId = req.user?.id;
  const pathId = req.params?.id;
  if (!userId) {
    res.status(401).json({ code: 'UNAUTHENTICATED' });
    return null;
  }
  if (!positiveIdPattern.test(String(pathId ?? ''))) {
    res.status(400).json({ code: 'INVALID_REQUEST' });
    return null;
  }
  return { userId, groupId: pathId, eventId: pathId };
}

async function findMembership({ pool, userId, groupId }) {
  const [[membership]] = await pool.execute(
    `SELECT m.role
       FROM user_groups g
       JOIN memberships m ON m.group_id = g.id AND m.user_id = ? AND m.status = 'active'
       JOIN users u ON u.id = m.user_id AND u.status = 'active' AND u.email_verified_at IS NOT NULL
      WHERE g.id = ? LIMIT 1`,
    [userId, groupId],
  );
  return membership ?? null;
}

async function eventExists({ pool, eventId }) {
  const [[row]] = await pool.execute(
    'SELECT 1 AS event_exists FROM events WHERE id = ? LIMIT 1',
    [eventId],
  );
  return Boolean(row);
}

function notFound(res) {
  return res.status(404).json({
    code: 'NOT_FOUND',
    message: 'Event tidak ditemukan.',
  });
}

// Validasi penuh untuk POST: seluruh field wajib ada kecuali address.
function validateEventInput(body) {
  const title = textValue(body?.title);
  const description = textValue(body?.description);
  const schedule = body?.schedule;
  const windowOpen = body?.window_open;
  const windowClose = body?.window_close;
  const lat = numberValue(body?.lat);
  const lng = numberValue(body?.lng);
  const radius = numberValue(body?.radius_m);

  if (!title || !isIsoDate(schedule) || !isIsoDate(windowOpen) || !isIsoDate(windowClose)) {
    return { code: 'INVALID_REQUEST' };
  }
  if (!validCoordinates(lat, lng)) return { code: 'INVALID_LOCATION' };
  if (!Number.isFinite(radius) || radius < minRadiusMeters) {
    return { code: 'RADIUS_TOO_SMALL' };
  }
  if (Date.parse(windowClose) <= Date.parse(windowOpen)) {
    return { code: 'INVALID_SCHEDULE' };
  }

  return {
    title,
    description,
    schedule,
    window_open: windowOpen,
    window_close: windowClose,
    lat,
    lng,
    // address nullable: nilai apa pun diterima, tidak pernah ditolak.
    address: body?.address === undefined || body?.address === null ? null : String(body.address),
    radius_m: radius,
  };
}

// Validasi parsial untuk PATCH: field yang tidak dikirim memakai nilai lama.
function mergeEventInput(current, body) {
  const candidate = {
    title: body?.title === undefined ? current.title : textValue(body.title),
    description:
      body?.description === undefined ? current.description : textValue(body.description),
    schedule: body?.schedule === undefined ? current.schedule : body.schedule,
    window_open: body?.window_open === undefined ? current.window_open : body.window_open,
    window_close: body?.window_close === undefined ? current.window_close : body.window_close,
    lat: body?.lat === undefined ? numberValue(current.lat) : numberValue(body.lat),
    lng: body?.lng === undefined ? numberValue(current.lng) : numberValue(body.lng),
    radius_m:
      body?.radius_m === undefined ? numberValue(current.radius_m) : numberValue(body.radius_m),
    status: body?.status === undefined ? current.status : body.status,
  };
  if (body?.address !== undefined) {
    candidate.address = body.address === null ? null : String(body.address);
  } else {
    candidate.address = current.address ?? null;
  }

  if (!candidate.title) return { code: 'INVALID_REQUEST' };
  if (!isIsoDate(candidate.schedule)) return { code: 'INVALID_REQUEST' };
  if (!validCoordinates(candidate.lat, candidate.lng)) return { code: 'INVALID_LOCATION' };
  if (!Number.isFinite(candidate.radius_m) || candidate.radius_m < minRadiusMeters) {
    return { code: 'RADIUS_TOO_SMALL' };
  }
  if (!isIsoDate(candidate.window_open) || !isIsoDate(candidate.window_close)) {
    return { code: 'INVALID_SCHEDULE' };
  }
  if (Date.parse(candidate.window_close) <= Date.parse(candidate.window_open)) {
    return { code: 'INVALID_SCHEDULE' };
  }
  if (!allowedEventStatuses.has(candidate.status)) return { code: 'INVALID_REQUEST' };

  return candidate;
}

function textValue(value) {
  if (value === undefined || value === null) return '';
  return String(value).trim();
}

function toSqlUtc(value) {
  const parsed = new Date(value);
  if (!Number.isFinite(+parsed)) {
    throw new Error(`Invalid ISO date: ${value}`);
  }
  return parsed.toISOString().slice(0, 19).replace('T', ' ');
}

function numberValue(value) {
  if (typeof value === 'number') return value;
  return typeof value === 'string' && value.trim() ? Number(value) : NaN;
}

function isIsoDate(value) {
  return typeof value === 'string' && value.trim() !== '' && Number.isFinite(Date.parse(value));
}

function validCoordinates(lat, lng) {
  return lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
}

function serializeEvent(row) {
  return {
    id: row.id,
    group_id: row.group_id,
    title: row.title,
    description: row.description,
    schedule: row.schedule,
    window_open: row.window_open,
    window_close: row.window_close,
    lat: Number(row.lat),
    lng: Number(row.lng),
    address: row.address ?? null,
    radius_m: row.radius_m,
    status: row.status,
    creator_id: row.creator_id,
    created_at: row.created_at,
    updated_at: row.updated_at,
  };
}
