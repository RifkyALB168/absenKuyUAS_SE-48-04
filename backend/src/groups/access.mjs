const positiveIdPattern = /^[1-9]\d{0,19}$/;

export function isValidId(value) {
  return positiveIdPattern.test(value ?? '');
}

/**
 * Meloloskan hanya Pengurus aktif dari UKM aktif pada parameter `groupId`.
 *
 * UKM yang tidak ada dan UKM milik orang lain sama-sama dijawab 403 supaya
 * keberadaan UKM lain tidak bocor. Hak dibaca dari database pada setiap
 * permintaan, jadi pencabutan langsung berlaku.
 */
export function createRequirePengurus({ pool }) {
  return async (req, res, next) => {
    const userId = req.user?.id;
    const groupId = req.params.groupId;
    if (!userId) return res.status(401).json({ code: 'UNAUTHENTICATED' });
    if (!isValidId(groupId)) {
      return res.status(400).json({ code: 'INVALID_REQUEST' });
    }

    try {
      const [rows] = await pool.execute(
        `SELECT 1
           FROM memberships m
           JOIN user_groups g ON g.id = m.group_id AND g.status = 'active'
          WHERE m.group_id = ? AND m.user_id = ?
            AND m.role = 'pengurus_ukm' AND m.status = 'active'
          LIMIT 1`,
        [groupId, userId],
      );
      if (rows.length === 0) {
        return res.status(403).json({
          code: 'FORBIDDEN',
          message: 'Anda bukan Pengurus aktif di UKM ini.',
        });
      }
      return next();
    } catch (error) {
      return next(error);
    }
  };
}
