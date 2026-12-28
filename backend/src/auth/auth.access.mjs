import { createHash } from 'node:crypto';

// Peran di database -> peran yang dipakai API dan Flutter.
const ROLE_MAP = {
  user: 'anggota',
  pengurus_ukm: 'pengurus',
};

// Membuat hash SHA-256 dari JWT untuk disimpan di database.
export function hashToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

// Format error seragam. `code` stabil dan dipakai Flutter untuk memilih pesan/aksi.
export function sendError(res, httpStatus, code, message) {
  return res.status(httpStatus).json({
    status: 'error',
    code,
    message,
  });
}

// Keanggotaan aktif pada UKM yang aktif, beserta hak per UKM.
export async function loadActiveMemberships(pool, userId) {
  const [rows] = await pool.execute(
    `SELECT m.group_id, g.name AS group_name, m.role, m.joined_at
     FROM memberships m
     JOIN user_groups g ON g.id = m.group_id
     WHERE m.user_id = ?
       AND m.status = 'active'
       AND g.status = 'active'
     ORDER BY g.name ASC`,
    [userId]
  );

  return rows.map((row) => ({
    groupId: Number(row.group_id),
    groupName: row.group_name,
    role: ROLE_MAP[row.role] ?? 'anggota',
    joinedAt: row.joined_at ?? null,
  }));
}

export function hasPengurusAccess(memberships) {
  return memberships.some((m) => m.role === 'pengurus');
}

// Akun Pengurus tetap terpisah walaupun UKM atau akses kelolanya dinonaktifkan.
export async function loadAccountRole(pool, userId) {
  const [rows] = await pool.execute(
    "SELECT 1 FROM memberships WHERE user_id = ? AND role = 'pengurus_ukm' LIMIT 1",
    [userId],
  );
  return rows.length ? 'pengurus' : 'anggota';
}
