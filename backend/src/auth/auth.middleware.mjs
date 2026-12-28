
import jwt from 'jsonwebtoken';
import { hashToken, sendError } from './auth.access.mjs';

export { hashToken };

// Memeriksa sesi dan status akun pada setiap permintaan.
export async function authenticate(req, res, next) {
  const authorization = req.headers.authorization;

  if (!authorization || !authorization.startsWith('Bearer ')) {
    return sendError(
      res, 401, 'AUTH_REQUIRED', 'Token autentikasi diperlukan.'
    );
  }

  const token = authorization.slice(7);
  const jwtSecret = process.env.JWT_SECRET;

  if (!jwtSecret) {
    console.error('JWT_SECRET belum dikonfigurasi.');
    return sendError(
      res, 500, 'SERVER_MISCONFIGURED',
      'Konfigurasi autentikasi server bermasalah.'
    );
  }

  let payload;

  try {
    payload = jwt.verify(token, jwtSecret);
  } catch {
    return sendError(
      res, 401, 'SESSION_INVALID',
      'Token tidak valid atau sudah kedaluwarsa.'
    );
  }

  if (!payload.sub) {
    return sendError(res, 401, 'SESSION_INVALID', 'Token tidak valid.');
  }

  try {
    const [rows] = await req.app.locals.pool.execute(
      `SELECT
         u.id,
         u.name,
         u.username,
         u.nim,
         u.status,
         EXISTS (
           SELECT 1 FROM memberships assigned
           WHERE assigned.user_id = u.id AND assigned.role = 'pengurus_ukm'
         ) AS is_pengurus
       FROM sessions s
       JOIN users u ON u.id = s.user_id
       WHERE s.user_id = ?
         AND s.token_hash = ?
         AND s.revoked_at IS NULL
         AND s.expires_at > NOW()
       LIMIT 1`,
      [Number(payload.sub), hashToken(token)]
    );

    if (rows.length === 0) {
      return sendError(
        res, 401, 'SESSION_INVALID',
        'Sesi tidak valid atau sudah dicabut.'
      );
    }

    const row = rows[0];

    if (row.status !== 'active') {
      return sendError(
        res, 403, 'ACCOUNT_INACTIVE',
        'Akun tidak aktif. Hubungi pengelola absenKuy.'
      );
    }

    req.user = {
      id: row.id,
      nama: row.name,
      username: row.username,
      nim: row.nim,
      status: row.status,
      accountRole: row.is_pengurus ? 'pengurus' : 'anggota',
    };
  } catch (error) {
    console.error('Authentication database error:', error.message);
    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal memeriksa sesi pengguna.'
    );
  }

  return next();
}

export function requireAnggotaAccount({ code = 'ANGGOTA_REQUIRED' } = {}) {
  return (req, res, next) => {
    if (!req.user) {
      return sendError(res, 401, 'AUTH_REQUIRED', 'Silakan masuk terlebih dahulu.');
    }
    if (req.user.accountRole !== 'anggota') {
      return sendError(
        res, 403, code,
        'Fitur peserta hanya untuk akun Anggota. Gunakan akun Anggota yang terpisah.',
      );
    }
    return next();
  };
}

function parseId(value) {
  return /^\d+$/.test(String(value)) ? Number(value) : null;
}

// Memeriksa keanggotaan aktif pengguna pada UKM aktif.
async function findActiveMembership(pool, userId, groupId) {
  const [rows] = await pool.execute(
    `SELECT m.role
     FROM memberships m
     JOIN user_groups g ON g.id = m.group_id
     WHERE m.user_id = ?
       AND m.group_id = ?
       AND m.status = 'active'
       AND g.status = 'active'
     LIMIT 1`,
    [userId, groupId]
  );

  return rows[0] ?? null;
}

async function checkGroupAccess(req, res, groupId, pengurusOnly) {
  const membership = await findActiveMembership(
    req.app.locals.pool, req.user.id, groupId
  );

  if (!membership) {
    sendError(
      res, 403, 'GROUP_ACCESS_DENIED',
      'Anda tidak memiliki akses ke UKM ini.'
    );
    return false;
  }

  if (pengurusOnly && membership.role !== 'pengurus_ukm') {
    sendError(
      res, 403, 'PENGURUS_REQUIRED',
      'Aksi ini hanya untuk Pengurus UKM.'
    );
    return false;
  }

  req.membership = {
    groupId,
    role: membership.role === 'pengurus_ukm' ? 'pengurus' : 'anggota',
  };

  return true;
}

function groupGuard({ param, pengurusOnly }) {
  return async (req, res, next) => {
    const groupId = parseId(req.params[param]);

    if (groupId === null) {
      return sendError(res, 400, 'INVALID_ID', 'ID UKM tidak valid.');
    }

    try {
      if (await checkGroupAccess(req, res, groupId, pengurusOnly)) {
        return next();
      }
    } catch (error) {
      console.error('Group access error:', error.message);
      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal memeriksa akses UKM.'
      );
    }

    return undefined;
  };
}

export function requireGroupMember(param = 'groupId') {
  return groupGuard({ param, pengurusOnly: false });
}

export function requireGroupPengurus(param = 'groupId') {
  return groupGuard({ param, pengurusOnly: true });
}

const GROUP_SCOPED_RESOURCES = {
  event: { sql: 'SELECT group_id FROM events WHERE id = ? LIMIT 1' },
};

export function requireObjectInGroup({
  resource,
  idParam = 'id',
  pengurusOnly = false,
}) {
  const config = GROUP_SCOPED_RESOURCES[resource];

  if (!config) {
    throw new Error(`Resource tidak dikenal: ${resource}`);
  }

  return async (req, res, next) => {
    const objectId = parseId(req.params[idParam]);

    if (objectId === null) {
      return sendError(res, 400, 'INVALID_ID', 'ID tidak valid.');
    }

    try {
      const [rows] = await req.app.locals.pool.execute(config.sql, [objectId]);

      if (rows.length === 0) {
        return sendError(res, 404, 'NOT_FOUND', 'Data tidak ditemukan.');
      }

      const groupId = Number(rows[0].group_id);

      if (await checkGroupAccess(req, res, groupId, pengurusOnly)) {
        req.objectGroupId = groupId;
        return next();
      }
    } catch (error) {
      console.error('Object access error:', error.message);
      return sendError(
        res, 500, 'SERVER_ERROR', 'Gagal memeriksa akses data.'
      );
    }

    return undefined;
  };
}
