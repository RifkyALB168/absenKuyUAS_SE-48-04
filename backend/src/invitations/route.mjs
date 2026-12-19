import { createHash, randomBytes } from 'node:crypto';

import express from 'express';

import { jsonErrorHandler } from '../common/error-handler.mjs';
import { createRequirePengurus, isValidId } from '../groups/access.mjs';

export const invitationDays = 7;
export const maxInvitationsPerHour = 50;

const hourMs = 60 * 60 * 1000;
const dayMs = 24 * hourMs;

/** Dipasang pada root karena memuat `/groups/...` dan `/invitations/...`. */
export function createInvitationsRouter({ authenticate, pool, sendInvitation }) {
  const router = express.Router();
  const requirePengurus = createRequirePengurus({ pool });
  const groupPath = '/groups/:groupId/invitations';

  router.get(groupPath, authenticate, requirePengurus, listInvitations({ pool }));
  router.post(
    groupPath,
    authenticate,
    requirePengurus,
    createInvitation({ pool, sendInvitation }),
  );
  router.delete(
    `${groupPath}/:invitationId`,
    authenticate,
    requirePengurus,
    revokeInvitation({ pool }),
  );
  // Token dikirim lewat body supaya tidak tercatat di log URL.
  router.post('/invitations/preview', authenticate, previewInvitation({ pool }));
  router.post('/invitations/accept', authenticate, acceptInvitation({ pool }));
  router.use(jsonErrorHandler);

  return router;
}

function listInvitations({ pool }) {
  return async (req, res) => {
    const [rows] = await pool.execute(
      `SELECT id, email, accepted_at, revoked_at,
              DATE_FORMAT(expires_at, '%Y-%m-%dT%H:%i:%sZ') AS expires_at,
              DATE_FORMAT(created_at, '%Y-%m-%dT%H:%i:%sZ') AS created_at
         FROM group_invitations
        WHERE group_id = ?
        ORDER BY id DESC
        LIMIT 100`,
      [req.params.groupId],
    );
    return res.status(200).json({ data: rows.map(serializeInvitation) });
  };
}

function createInvitation({ pool, sendInvitation }) {
  return async (req, res) => {
    const { groupId } = req.params;
    const email = normalizeEmail(req.body?.email);
    if (!email) {
      const message = 'Masukkan alamat email yang valid.';
      return res
        .status(400)
        .json({ code: 'VALIDATION_ERROR', message, errors: { email: message } });
    }

    const now = new Date();
    const [[{ total }]] = await pool.execute(
      `SELECT COUNT(*) AS total
         FROM group_invitations
        WHERE group_id = ? AND created_at > ?`,
      [groupId, toUtcSql(new Date(now - hourMs))],
    );
    if (total >= maxInvitationsPerHour) {
      return res.status(429).json({
        code: 'TOO_MANY_INVITATIONS',
        message: 'Terlalu banyak undangan dikirim. Coba lagi dalam satu jam.',
      });
    }

    const [[member]] = await pool.execute(
      `SELECT 1 AS found
         FROM memberships m
         JOIN users u ON u.id = m.user_id
        WHERE m.group_id = ? AND m.status = 'active' AND u.email = ?`,
      [groupId, email],
    );
    if (member) {
      const message = 'Email ini sudah menjadi anggota.';
      return res
        .status(409)
        .json({ code: 'ALREADY_MEMBER', message, errors: { email: message } });
    }

    const [[group]] = await pool.execute(
      'SELECT name FROM user_groups WHERE id = ?',
      [groupId],
    );
    const token = randomBytes(32).toString('hex');
    const expiresAt = new Date(+now + invitationDays * dayMs);
    const [{ insertId }] = await pool.execute(
      `INSERT INTO group_invitations
         (group_id, email, token_hash, expires_at, invited_by, created_at)
       VALUES (?, ?, ?, ?, ?, ?)`,
      [
        groupId,
        email,
        hashToken(token),
        toUtcSql(expiresAt),
        req.user.id,
        toUtcSql(now),
      ],
    );

    try {
      await sendInvitation({
        to: email,
        groupName: group.name,
        inviterName: req.user.nama,
        token,
        expiresAt,
      });
    } catch (error) {
      console.error('Gagal mengirim undangan:', error.message);
      await pool.execute('DELETE FROM group_invitations WHERE id = ?', [insertId]);
      return res.status(503).json({
        code: 'EMAIL_UNAVAILABLE',
        message: 'Email undangan gagal dikirim. Coba lagi nanti.',
      });
    }

    // Hanya undangan terbaru untuk satu email yang berlaku.
    await pool.execute(
      `UPDATE group_invitations
          SET revoked_at = ?
        WHERE group_id = ? AND email = ? AND id < ?
          AND accepted_at IS NULL AND revoked_at IS NULL`,
      [toUtcSql(now), groupId, email, insertId],
    );

    return res.status(201).json({
      data: serializeInvitation({
        id: insertId,
        email,
        expires_at: toUtcIso(expiresAt),
        created_at: toUtcIso(now),
      }),
    });
  };
}

function revokeInvitation({ pool }) {
  return async (req, res) => {
    const { groupId, invitationId } = req.params;
    if (!isValidId(invitationId)) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }

    const [result] = await pool.execute(
      `UPDATE group_invitations
          SET revoked_at = ?
        WHERE id = ? AND group_id = ?
          AND accepted_at IS NULL AND revoked_at IS NULL`,
      [toUtcSql(new Date()), invitationId, groupId],
    );
    if (result.affectedRows === 0) {
      const [[invitation]] = await pool.execute(
        `SELECT accepted_at
           FROM group_invitations
          WHERE id = ? AND group_id = ?`,
        [invitationId, groupId],
      );
      if (!invitation) {
        return res.status(404).json({
          code: 'NOT_FOUND',
          message: 'Undangan tidak ditemukan di UKM ini.',
        });
      }
      if (invitation.accepted_at) {
        return res.status(409).json({
          code: 'INVITATION_USED',
          message:
            'Undangan sudah diterima. Cabut akses lewat daftar anggota.',
        });
      }
      // Sudah dicabut: permintaan ulang tetap dianggap berhasil.
    }

    return res
      .status(200)
      .json({ data: { id: Number(invitationId), status: 'revoked' } });
  };
}

function previewInvitation({ pool }) {
  return async (req, res) => {
    const { problem, invitation } = await checkInvitation(pool, req);
    if (problem) return sendProblem(res, problem);
    return res.status(200).json({
      data: {
        group_id: invitation.group_id,
        group_name: invitation.group_name,
        invited_by: invitation.inviter_name,
        expires_at: invitation.expires_at_iso,
      },
    });
  };
}

function acceptInvitation({ pool }) {
  return async (req, res) => {
    const connection = await pool.getConnection();
    try {
      await connection.beginTransaction();

      // Baris undangan dikunci, jadi dua penerimaan serentak diproses bergantian.
      const { problem, invitation } = await checkInvitation(connection, req, {
        lock: true,
      });
      if (problem) return sendProblem(res, problem);

      const now = new Date();
      const ids = [invitation.group_id, req.user.id];
      const [[membership]] = await connection.execute(
        `SELECT status FROM memberships
          WHERE group_id = ? AND user_id = ? FOR UPDATE`,
        ids,
      );
      if (!membership) {
        await connection.execute(
          `INSERT INTO memberships (group_id, user_id, role, status, joined_at)
           VALUES (?, ?, 'user', 'active', ?)`,
          [...ids, now],
        );
      } else if (membership.status !== 'active') {
        // Undangan hanya memberi akses Anggota, termasuk untuk mantan Pengurus.
        await connection.execute(
          `UPDATE memberships
              SET role = 'user', status = 'active', joined_at = ?,
                  left_at = NULL
            WHERE group_id = ? AND user_id = ?`,
          [now, ...ids],
        );
      }
      await connection.execute(
        'UPDATE group_invitations SET accepted_at = ? WHERE id = ?',
        [toUtcSql(now), invitation.id],
      );

      await connection.commit();
      return res.status(200).json({
        data: {
          group_id: invitation.group_id,
          group_name: invitation.group_name,
        },
      });
    } finally {
      // Setelah commit, rollback tidak berpengaruh.
      try {
        await connection.rollback();
        connection.release();
      } catch {
        connection.destroy();
      }
    }
  };
}

/**
 * Memeriksa token terhadap akun pemilik sesi. Akun lain hanya diberi tahu bahwa
 * akunnya salah, tanpa nama UKM atau status undangan.
 */
async function checkInvitation(db, req, { lock = false } = {}) {
  const token = req.body?.token;
  if (typeof token !== 'string' || !/^[a-f0-9]{64}$/.test(token)) {
    return { problem: 'INVITATION_NOT_FOUND' };
  }

  const [[invitation]] = await db.execute(
    `SELECT i.id, i.group_id, i.email, i.accepted_at, i.revoked_at,
            DATE_FORMAT(i.expires_at, '%Y-%m-%dT%H:%i:%sZ') AS expires_at_iso,
            g.name AS group_name, g.status AS group_status,
            inviter.name AS inviter_name
       FROM group_invitations i
       JOIN user_groups g ON g.id = i.group_id
       LEFT JOIN users inviter ON inviter.id = i.invited_by
      WHERE i.token_hash = ?
      ${lock ? 'FOR UPDATE' : ''}`,
    [hashToken(token)],
  );
  if (!invitation) return { problem: 'INVITATION_NOT_FOUND' };

  const [[user]] = await db.execute(
    'SELECT email, email_verified_at FROM users WHERE id = ?',
    [req.user.id],
  );
  if (normalizeEmail(user.email) !== invitation.email) {
    return { problem: 'INVITATION_WRONG_ACCOUNT' };
  }
  if (!user.email_verified_at) return { problem: 'EMAIL_NOT_VERIFIED' };
  if (invitation.accepted_at) return { problem: 'INVITATION_USED' };
  if (invitation.revoked_at) return { problem: 'INVITATION_REVOKED' };
  if (Date.parse(invitation.expires_at_iso) <= Date.now()) {
    return { problem: 'INVITATION_EXPIRED' };
  }
  if (invitation.group_status !== 'active') return { problem: 'GROUP_INACTIVE' };
  return { invitation };
}

const problems = {
  INVITATION_NOT_FOUND: [404, 'Undangan tidak ditemukan. Minta undangan baru ke Pengurus UKM.'],
  INVITATION_WRONG_ACCOUNT: [403, 'Undangan ini dikirim ke email lain. Masuk dengan email yang menerima undangan.'],
  EMAIL_NOT_VERIFIED: [403, 'Verifikasi email Anda sebelum menerima undangan.'],
  INVITATION_USED: [410, 'Undangan ini sudah dipakai. Minta undangan baru jika Anda belum bergabung.'],
  INVITATION_REVOKED: [410, 'Undangan ini sudah dicabut. Hubungi Pengurus UKM untuk meminta undangan baru.'],
  INVITATION_EXPIRED: [410, 'Undangan ini sudah kedaluwarsa. Minta Pengurus UKM mengirim undangan baru.'],
  GROUP_INACTIVE: [403, 'UKM ini sedang tidak aktif. Hubungi Pengurus UKM.'],
};

function sendProblem(res, code) {
  const [status, message] = problems[code];
  return res.status(status).json({ code, message });
}

function serializeInvitation(row) {
  const status = row.accepted_at
    ? 'accepted'
    : row.revoked_at
      ? 'revoked'
      : Date.parse(row.expires_at) <= Date.now()
        ? 'expired'
        : 'pending';
  return {
    id: row.id,
    email: row.email,
    status,
    expires_at: row.expires_at,
    created_at: row.created_at,
  };
}

function normalizeEmail(value) {
  if (typeof value !== 'string') return null;
  const email = value.trim().toLowerCase();
  return email.length <= 191 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)
    ? email
    : null;
}

function hashToken(token) {
  return createHash('sha256').update(token).digest('hex');
}

function toUtcIso(date) {
  return `${date.toISOString().slice(0, 19)}Z`;
}

function toUtcSql(date) {
  return date.toISOString().slice(0, 19).replace('T', ' ');
}
