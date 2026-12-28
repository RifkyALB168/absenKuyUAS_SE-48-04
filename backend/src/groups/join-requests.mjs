import express from 'express';
import { rateLimit } from 'express-rate-limit';
import { requireAnggotaAccount } from '../auth/auth.middleware.mjs';
import { loadAccountRole } from '../auth/auth.access.mjs';

import { jsonErrorHandler } from '../common/error-handler.mjs';
import { createRequirePengurus, isValidId } from './access.mjs';
import { ensureJoinCode, formatJoinCode, normalizeJoinCode } from './join-code.mjs';

/** Batas pencarian kode dan pengajuan per akun, untuk mencegah tebak kode. */
export const joinAttemptsPerWindow = 20;
export const joinWindowMs = 15 * 60 * 1000;

const requestStatuses = ['pending', 'approved', 'rejected'];

/**
 * Kode UKM permanen dan permintaan bergabung (KHA-02).
 *
 * Dipasang pada root karena memuat `/groups/...`, `/group-join-requests`, dan
 * `/me/group-join-requests`.
 */
export function createJoinRequestsRouter({
  authenticate,
  pool,
  limit = joinAttemptsPerWindow,
}) {
  const router = express.Router();
  const requirePengurus = createRequirePengurus({ pool });
  const joinLimiter = rateLimit({
    windowMs: joinWindowMs,
    limit,
    standardHeaders: 'draft-8',
    legacyHeaders: false,
    // Dipasang setelah authenticate, jadi batas berlaku per akun.
    keyGenerator: (req) => `user:${req.user.id}`,
    message: {
      code: 'RATE_LIMIT_EXCEEDED',
      message: 'Terlalu banyak percobaan kode UKM. Coba lagi dalam 15 menit.',
    },
  });

  router.get(
    '/groups/:groupId/join-code',
    authenticate,
    requirePengurus,
    getJoinCode({ pool }),
  );
  // Kode dikirim lewat body supaya tidak tercatat di log URL.
  router.post('/groups/lookup-code', authenticate, requireAnggotaAccount(), joinLimiter, lookupCode({ pool }));
  router.post('/group-join-requests', authenticate, requireAnggotaAccount(), joinLimiter, submitRequest({ pool }));
  router.get('/me/group-join-requests', authenticate, listMyRequests({ pool }));
  router.get(
    '/groups/:groupId/join-requests',
    authenticate,
    requirePengurus,
    listGroupRequests({ pool }),
  );
  router.patch(
    '/groups/:groupId/join-requests/:requestId',
    authenticate,
    requirePengurus,
    decideRequest({ pool }),
  );
  router.use(jsonErrorHandler);

  return router;
}

function getJoinCode({ pool }) {
  return async (req, res) => {
    // Kode dibuat sekali saja; membuka halaman atau menyalin tidak menggantinya.
    const code = await ensureJoinCode(pool, req.params.groupId);
    return res.status(200).json({
      data: {
        group_id: Number(req.params.groupId),
        join_code: code,
        display_code: formatJoinCode(code),
      },
    });
  };
}

/**
 * Pratinjau sebelum pengguna mengonfirmasi. Hanya nama UKM dan status milik
 * pengguna sendiri yang dikirim, tanpa daftar anggota atau Pengurus.
 */
function lookupCode({ pool }) {
  return async (req, res) => {
    const { problem, group } = await findGroupByCode(pool, req.body?.code);
    if (problem) return sendProblem(res, problem);

    const [[membership]] = await pool.execute(
      'SELECT status FROM memberships WHERE group_id = ? AND user_id = ?',
      [group.id, req.user.id],
    );
    const [[request]] = await pool.execute(
      'SELECT status FROM group_join_requests WHERE group_id = ? AND user_id = ?',
      [group.id, req.user.id],
    );

    return res.status(200).json({
      data: {
        group_id: group.id,
        group_name: group.name,
        description: group.description ?? null,
        is_member: membership?.status === 'active',
        request_status: request?.status ?? null,
      },
    });
  };
}

function submitRequest({ pool }) {
  return async (req, res) => {
    const connection = await pool.getConnection();
    try {
      await connection.beginTransaction();

      const { problem, group } = await findGroupByCode(connection, req.body?.code);
      if (problem) return sendProblem(res, problem);

      const ids = [group.id, req.user.id];
      if (await isActiveMember(connection, ids)) {
        return sendAlreadyMember(res, group);
      }

      const now = toUtcSql(new Date());
      let status = 200;
      let inserted = false;
      try {
        // INSERT lebih dulu: batas unik (group_id, user_id) yang memastikan
        // satu baris per pasangan, termasuk saat dua pengajuan serentak.
        // Mengunci baris yang belum ada dengan FOR UPDATE rawan deadlock.
        await connection.execute(
          `INSERT INTO group_join_requests (group_id, user_id, status, requested_at)
           VALUES (?, ?, 'pending', ?)`,
          [...ids, now],
        );
        inserted = true;
        status = 201;
      } catch (error) {
        if (!isDuplicate(error)) throw error;
        // INSERT yang gagal menyisakan kunci baca dan snapshot lama. Mulai
        // transaksi baru supaya pengajuan serentak tidak deadlock dan membaca
        // baris terbaru.
        await connection.rollback();
        await connection.beginTransaction();
      }

      const [[existing]] = inserted
        ? [[]]
        : await connection.execute(
            `SELECT id, status FROM group_join_requests
              WHERE group_id = ? AND user_id = ? FOR UPDATE`,
            ids,
          );
      // Bisa saja disetujui Pengurus sesaat sebelum baris ini terkunci.
      if (existing && (await isActiveMember(connection, ids))) {
        return sendAlreadyMember(res, group);
      }
      if (existing && existing.status !== 'pending') {
        // Ditolak, atau pernah disetujui lalu aksesnya dicabut: kembali menunggu
        // persetujuan Pengurus. Mengetahui kode saja tidak memulihkan akses.
        await connection.execute(
          `UPDATE group_join_requests
              SET status = 'pending', requested_at = ?,
                  decided_at = NULL, decided_by = NULL
            WHERE id = ?`,
          [now, existing.id],
        );
        status = 201;
      }

      const request = await readRequest(connection, ids);
      await connection.commit();
      return res.status(status).json({ data: request });
    } finally {
      await closeConnection(connection);
    }
  };
}

async function isActiveMember(db, ids) {
  const [[membership]] = await db.execute(
    'SELECT status FROM memberships WHERE group_id = ? AND user_id = ?',
    ids,
  );
  return membership?.status === 'active';
}

function sendAlreadyMember(res, group) {
  return res.status(409).json({
    code: 'ALREADY_MEMBER',
    message: `Anda sudah menjadi anggota ${group.name}.`,
    data: { group_id: group.id, group_name: group.name },
  });
}

function listMyRequests({ pool }) {
  return async (req, res) => {
    const [rows] = await pool.execute(
      `${requestSelect}
        WHERE r.user_id = ?
        ORDER BY r.requested_at DESC, r.id DESC`,
      [req.user.id],
    );
    return res.status(200).json({ data: rows.map(serializeRequest) });
  };
}

function listGroupRequests({ pool }) {
  return async (req, res) => {
    const status = req.query.status ?? 'pending';
    if (!requestStatuses.includes(status)) {
      return res.status(400).json({
        code: 'INVALID_STATUS',
        message: 'Status permintaan harus pending, approved, atau rejected.',
      });
    }

    const [rows] = await pool.execute(
      `SELECT r.id, r.user_id, u.name, u.username, u.nim, r.status,
              DATE_FORMAT(r.requested_at, '%Y-%m-%dT%H:%i:%sZ') AS requested_at,
              DATE_FORMAT(r.decided_at, '%Y-%m-%dT%H:%i:%sZ') AS decided_at
         FROM group_join_requests r
         JOIN users u ON u.id = r.user_id AND u.status = 'active'
        WHERE r.group_id = ? AND r.status = ?
        ORDER BY r.requested_at, r.id
        LIMIT 200`,
      [req.params.groupId, status],
    );
    return res.status(200).json({
      data: rows.map((row) => ({
        id: row.id,
        user_id: row.user_id,
        name: row.name,
        username: row.username,
        nim: row.nim ?? null,
        status: row.status,
        requested_at: row.requested_at,
        decided_at: row.decided_at ?? null,
      })),
    });
  };
}

function decideRequest({ pool }) {
  return async (req, res) => {
    const { groupId, requestId } = req.params;
    const decision = req.body?.status;
    if (!isValidId(requestId)) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }
    if (decision !== 'approved' && decision !== 'rejected') {
      return res.status(400).json({
        code: 'INVALID_STATUS',
        message: 'Keputusan harus approved atau rejected.',
      });
    }

    const connection = await pool.getConnection();
    try {
      await connection.beginTransaction();

      // Baris permintaan dikunci, jadi dua keputusan serentak diproses
      // bergantian dan hanya menghasilkan satu keanggotaan.
      const [[request]] = await connection.execute(
        `SELECT r.id, r.user_id, r.status, u.status AS user_status
           FROM group_join_requests r
           JOIN users u ON u.id = r.user_id
          WHERE r.id = ? AND r.group_id = ?
          FOR UPDATE`,
        [requestId, groupId],
      );
      if (!request) {
        return res.status(404).json({
          code: 'NOT_FOUND',
          message: 'Permintaan tidak ditemukan di UKM ini.',
        });
      }

      const result = {
        id: request.id,
        group_id: Number(groupId),
        user_id: request.user_id,
        status: decision,
      };
      if (request.status !== 'pending') {
        // Permintaan ulang setelah timeout tetap dianggap berhasil.
        if (request.status === decision) {
          return res.status(200).json({ data: result });
        }
        return res.status(409).json({
          code: 'REQUEST_ALREADY_DECIDED',
          message: 'Permintaan ini sudah diputuskan Pengurus lain. Muat ulang daftar.',
        });
      }

      const now = new Date();
      if (decision === 'approved') {
        if (await loadAccountRole(connection, request.user_id) === 'pengurus') {
          return res.status(409).json({
            code: 'ANGGOTA_REQUIRED',
            message: 'Akun Pengurus tidak dapat disetujui sebagai peserta. Gunakan akun Anggota yang terpisah.',
          });
        }
        if (request.user_status !== 'active') {
          return res.status(409).json({
            code: 'ACCOUNT_INACTIVE',
            message: 'Akun pemohon sedang tidak aktif sehingga tidak dapat disetujui.',
          });
        }
        await activateMembership(connection, Number(groupId), request.user_id, now);
      }

      await connection.execute(
        `UPDATE group_join_requests
            SET status = ?, decided_at = ?, decided_by = ?
          WHERE id = ?`,
        [decision, toUtcSql(now), req.user.id, request.id],
      );
      await connection.commit();
      return res.status(200).json({ data: result });
    } finally {
      await closeConnection(connection);
    }
  };
}

/**
 * Persetujuan hanya memberi akses Anggota, termasuk untuk mantan Pengurus.
 * Keanggotaan yang sudah aktif (mis. Pengurus) tidak diturunkan.
 */
async function activateMembership(db, groupId, userId, now) {
  const ids = [groupId, userId];
  const [[membership]] = await db.execute(
    `SELECT status FROM memberships
      WHERE group_id = ? AND user_id = ? FOR UPDATE`,
    ids,
  );
  if (!membership) {
    await db.execute(
      `INSERT INTO memberships (group_id, user_id, role, status, joined_at)
       VALUES (?, ?, 'user', 'active', ?)`,
      [...ids, now],
    );
  } else if (membership.status !== 'active') {
    await db.execute(
      `UPDATE memberships
          SET role = 'user', status = 'active', joined_at = ?, left_at = NULL
        WHERE group_id = ? AND user_id = ?`,
      [now, ...ids],
    );
  }
}

/** Kode salah dan kode yang bentuknya rusak dijawab sama. */
async function findGroupByCode(db, rawCode) {
  const code = normalizeJoinCode(rawCode);
  if (!code) return { problem: 'INVALID_JOIN_CODE' };

  const [[group]] = await db.execute(
    'SELECT id, name, description, status FROM user_groups WHERE join_code = ?',
    [code],
  );
  if (!group) return { problem: 'INVALID_JOIN_CODE' };
  if (group.status !== 'active') return { problem: 'GROUP_INACTIVE' };
  return { group };
}

const requestSelect = `
  SELECT r.id, r.group_id, g.name AS group_name, r.status,
         DATE_FORMAT(r.requested_at, '%Y-%m-%dT%H:%i:%sZ') AS requested_at,
         DATE_FORMAT(r.decided_at, '%Y-%m-%dT%H:%i:%sZ') AS decided_at
    FROM group_join_requests r
    JOIN user_groups g ON g.id = r.group_id`;

async function readRequest(db, [groupId, userId]) {
  const [[row]] = await db.execute(
    `${requestSelect} WHERE r.group_id = ? AND r.user_id = ?`,
    [groupId, userId],
  );
  return serializeRequest(row);
}

function serializeRequest(row) {
  return {
    id: row.id,
    group_id: row.group_id,
    group_name: row.group_name,
    status: row.status,
    requested_at: row.requested_at,
    decided_at: row.decided_at ?? null,
  };
}

const problems = {
  INVALID_JOIN_CODE: [
    404,
    'Kode UKM tidak ditemukan. Periksa kembali kode dari Pengurus UKM.',
  ],
  GROUP_INACTIVE: [
    403,
    'UKM ini sedang tidak aktif sehingga belum menerima permintaan bergabung.',
  ],
};

function sendProblem(res, code) {
  const [status, message] = problems[code];
  return res
    .status(status)
    .json({ code, message, errors: { code: message } });
}

function isDuplicate(error) {
  return (
    error?.code === 'ER_DUP_ENTRY' ||
    /UNIQUE constraint failed/i.test(error?.message ?? '')
  );
}

async function closeConnection(connection) {
  // Setelah commit, rollback tidak berpengaruh.
  try {
    await connection.rollback();
    connection.release();
  } catch {
    connection.destroy();
  }
}

function toUtcSql(date) {
  return date.toISOString().slice(0, 19).replace('T', ' ');
}
