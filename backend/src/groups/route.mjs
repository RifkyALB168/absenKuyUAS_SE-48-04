import express from 'express';

import { createRequirePengurus, isValidId } from './access.mjs';

/** Dipasang pada `/groups`. */
export function createGroupsRouter({ authenticate, pool }) {
  const router = express.Router();
  const requirePengurus = createRequirePengurus({ pool });

  router.get('/', authenticate, createListGroupsHandler({ pool }));
  router.get(
    '/:groupId/members',
    authenticate,
    requirePengurus,
    createListMembersHandler({ pool }),
  );
  router.patch(
    '/:groupId/members/:userId',
    authenticate,
    requirePengurus,
    createRevokeMemberHandler({ pool }),
  );

  router.use((error, req, res, next) => {
    if (res.headersSent) return next(error);
    console.error('Groups error:', error.message);
    return res.status(500).json({
      code: 'SERVER_ERROR',
      message: 'Terjadi kesalahan pada server.',
    });
  });

  return router;
}

/** UKM aktif yang diikuti atau dikelola pemilik sesi. */
export function createListGroupsHandler({ pool }) {
  return async (req, res, next) => {
    try {
      const [rows] = await pool.execute(
        `SELECT g.id, g.name, g.description, m.role, m.joined_at,
                (SELECT COUNT(*)
                   FROM memberships c
                   JOIN users u ON u.id = c.user_id AND u.status = 'active'
                  WHERE c.group_id = g.id AND c.status = 'active') AS member_count
           FROM memberships m
           JOIN user_groups g ON g.id = m.group_id AND g.status = 'active'
          WHERE m.user_id = ? AND m.status = 'active'
          ORDER BY g.name, g.id`,
        [req.user.id],
      );
      return res.status(200).json({ data: rows });
    } catch (error) {
      return next(error);
    }
  };
}

export function createListMembersHandler({ pool }) {
  return async (req, res, next) => {
    try {
      const [rows] = await pool.execute(
        `SELECT u.id AS user_id, u.name, u.email, m.role, m.joined_at
           FROM memberships m
           JOIN users u ON u.id = m.user_id AND u.status = 'active'
          WHERE m.group_id = ? AND m.status = 'active'
          ORDER BY m.role = 'pengurus_ukm' DESC, u.name, u.id`,
        [req.params.groupId],
      );
      return res.status(200).json({ data: rows });
    } catch (error) {
      return next(error);
    }
  };
}

/**
 * Pengurus hanya boleh mencabut akses Anggota. Bergabung kembali lewat undangan
 * dan hak Pengurus diubah Admin di server, jadi status lain ditolak.
 */
export function createRevokeMemberHandler({ pool }) {
  return async (req, res, next) => {
    const { groupId, userId } = req.params;
    if (!isValidId(userId)) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }
    if (req.body?.status !== 'inactive') {
      return res.status(400).json({
        code: 'INVALID_STATUS',
        message: 'Status keanggotaan hanya dapat diubah menjadi inactive.',
      });
    }

    try {
      const [result] = await pool.execute(
        `UPDATE memberships
            SET status = 'inactive'
          WHERE group_id = ? AND user_id = ?
            AND role = 'user' AND status = 'active'`,
        [groupId, userId],
      );

      if (result.affectedRows === 0) {
        const [[member]] = await pool.execute(
          'SELECT role, status FROM memberships WHERE group_id = ? AND user_id = ?',
          [groupId, userId],
        );
        if (member?.role === 'pengurus_ukm') {
          return res.status(403).json({
            code: 'FORBIDDEN',
            message: 'Akses Pengurus hanya dapat diubah oleh Admin.',
          });
        }
        // Permintaan ulang setelah timeout tetap dianggap berhasil.
        if (member?.status !== 'inactive') {
          return res.status(404).json({
            code: 'NOT_FOUND',
            message: 'Anggota tidak ditemukan di UKM ini.',
          });
        }
      }

      return res.status(200).json({
        data: { user_id: Number(userId), status: 'inactive' },
      });
    } catch (error) {
      return next(error);
    }
  };
}
