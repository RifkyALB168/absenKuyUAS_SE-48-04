import jwt from 'jsonwebtoken';
import { hashToken, sendError } from './auth.access.mjs';

export { hashToken };

// Middleware untuk memeriksa autentikasi pengguna.
// Mengisi req.user = { id, nama, email, status, emailVerified, emailVerifiedAt }.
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
    // Sesi dan status akun diperiksa di database pada setiap permintaan,
    // sehingga pencabutan sesi atau penangguhan akun langsung berlaku.
    const [rows] = await req.app.locals.pool.execute(
      `SELECT u.id, u.name, u.email, u.status, u.email_verified_at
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
        'Akun tidak aktif. Hubungi pengelola UKM atau dukungan absenKuy.'
      );
    }

    req.user = {
      id: row.id,
      nama: row.name,
      email: row.email,
      status: row.status,
      emailVerified: row.email_verified_at != null,
      emailVerifiedAt: row.email_verified_at ?? null,
    };
  } catch (error) {
    console.error('Authentication database error:', error.message);
    return sendError(
      res, 500, 'SERVER_ERROR', 'Gagal memeriksa sesi pengguna.'
    );
  }

  return next();
}

// Hanya akun dengan email terverifikasi. Pasang setelah authenticate.
export function requireVerified(req, res, next) {
  if (!req.user?.emailVerified) {
    return sendError(
      res, 403, 'EMAIL_NOT_VERIFIED',
      'Verifikasi email diperlukan sebelum menggunakan fitur ini.'
    );
  }

  return next();
}

function parseId(value) {
  return /^\d+$/.test(String(value)) ? Number(value) : null;
}

// Memeriksa keanggotaan aktif user pada UKM aktif. Hasilnya {role} atau null.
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

// Pemeriksaan umum: terverifikasi, anggota aktif UKM, dan (opsional) Pengurus.
async function checkGroupAccess(req, res, groupId, pengurusOnly) {
  if (!req.user?.emailVerified) {
    sendError(
      res, 403, 'EMAIL_NOT_VERIFIED',
      'Verifikasi email diperlukan sebelum menggunakan fitur ini.'
    );
    return false;
  }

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

// Anggota atau Pengurus aktif pada UKM di parameter rute (default :groupId).
export function requireGroupMember(param = 'groupId') {
  return groupGuard({ param, pengurusOnly: false });
}

// Pengurus aktif pada UKM di parameter rute (default :groupId).
export function requireGroupPengurus(param = 'groupId') {
  return groupGuard({ param, pengurusOnly: true });
}

// Objek yang boleh diperiksa. Nama tabel dan kolom tidak berasal dari input.
// Tambahkan resource lain di sini saat tabelnya sudah punya group_id.
const GROUP_SCOPED_RESOURCES = {
  event: { sql: 'SELECT group_id FROM events WHERE id = ? LIMIT 1' },
};

// Menemukan UKM pemilik objek (mis. kegiatan), lalu memeriksa akses user
// ke UKM tersebut. 404 jika objek tidak ada, 403 jika bukan hak user.
// Mengisi req.membership dan req.objectGroupId.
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
