/**
 * Perubahan akses oleh Admin lewat server (AFF-02, M10). Tidak ada rute HTTP
 * untuk modul ini; pemakainya hanya skrip di `scripts/`.
 */
export const accessActions = {
  grant_pengurus: { label: 'Jadikan Pengurus UKM', needs: ['username', 'groupId'] },
  revoke_pengurus: {
    label: 'Cabut hak Pengurus (tetap menjadi Anggota)',
    needs: ['username', 'groupId'],
  },
  remove_member: { label: 'Keluarkan dari UKM', needs: ['username', 'groupId'] },
  suspend_account: { label: 'Tangguhkan akun', needs: ['username'] },
  restore_account: { label: 'Aktifkan kembali akun', needs: ['username'] },
  suspend_group: { label: 'Nonaktifkan UKM', needs: ['groupId'] },
  restore_group: { label: 'Aktifkan kembali UKM', needs: ['groupId'] },
};

/** Mengubah akses dan mencatat pelakunya dalam satu transaksi. */
export async function changeAccess(
  pool,
  { action, username, groupId, operator, reason },
) {
  const definition = accessActions[action];
  if (!definition) throw new Error('Tindakan tidak dikenal.');
  if (!operator?.trim() || !reason?.trim()) {
    throw new Error('Operator dan alasan wajib diisi.');
  }

  const connection = await pool.getConnection();
  try {
    await connection.beginTransaction();

    const group = definition.needs.includes('groupId')
      ? await findGroup(connection, groupId)
      : null;
    const user = definition.needs.includes('username')
      ? await findUser(connection, username)
      : null;

    await handlers[action](connection, { user, group });
    await recordAccessChange(connection, {
      userId: user?.id,
      groupId: group?.id,
      operator,
      action,
      reason,
    });

    await connection.commit();
    return { user, group };
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    connection.release();
  }
}

export async function recordAccessChange(
  db,
  { userId = null, groupId = null, operator, action, reason },
) {
  await db.execute(
    `INSERT INTO access_audit
       (user_id, group_id, actor_identifier, action, reason)
     VALUES (?, ?, ?, ?, ?)`,
    [userId, groupId, operator.trim(), action, reason.trim()],
  );
}

const handlers = {
  async grant_pengurus(db, { user, group }) {
    requireActive(user, 'Akun');
    requireActive(group, 'UKM');
    const membership = await findMembership(db, user, group);
    if (isPengurus(membership)) throw new Error('Akun ini sudah menjadi Pengurus.');

    if (!membership) {
      await db.execute(
        `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
         VALUES (?, ?, 'pengurus_ukm', 'active', ?)`,
        [user.id, group.id, new Date()],
      );
    } else if (membership.status === 'active') {
      // Waktu bergabung dipertahankan supaya rekap lama tidak berubah.
      await setMembership(db, user, group, "role = 'pengurus_ukm'");
    } else {
      await setMembership(
        db, user, group,
        "role = 'pengurus_ukm', status = 'active', left_at = NULL, joined_at = ?",
        [new Date()],
      );
    }
  },

  async revoke_pengurus(db, { user, group }) {
    if (!isPengurus(await findMembership(db, user, group))) {
      throw new Error('Akun ini bukan Pengurus aktif di UKM tersebut.');
    }
    await requireOtherPengurus(db, user, group);
    await setMembership(db, user, group, "role = 'user'");
  },

  async remove_member(db, { user, group }) {
    const membership = await findMembership(db, user, group);
    if (membership?.status !== 'active') {
      throw new Error('Akun ini bukan anggota aktif di UKM tersebut.');
    }
    if (isPengurus(membership)) await requireOtherPengurus(db, user, group);
    await setMembership(
      db, user, group,
      "role = 'user', status = 'inactive', left_at = ?",
      [new Date()],
    );
  },

  async suspend_account(db, { user }) {
    requireActive(user, 'Akun');
    await db.execute("UPDATE users SET status = 'suspended' WHERE id = ?", [user.id]);
    await db.execute(
      'UPDATE sessions SET revoked_at = NOW() WHERE user_id = ? AND revoked_at IS NULL',
      [user.id],
    );
  },

  async restore_account(db, { user }) {
    // Akun yang sudah dihapus tidak punya username, jadi tidak pernah sampai sini.
    if (user.status === 'active') throw new Error('Akun ini sudah aktif.');
    await db.execute("UPDATE users SET status = 'active' WHERE id = ?", [user.id]);
  },

  async suspend_group(db, { group }) {
    requireActive(group, 'UKM');
    await db.execute("UPDATE user_groups SET status = 'inactive' WHERE id = ?", [group.id]);
  },

  async restore_group(db, { group }) {
    if (group.status === 'active') throw new Error('UKM ini sudah aktif.');
    await db.execute("UPDATE user_groups SET status = 'active' WHERE id = ?", [group.id]);
  },
};

// Baris UKM dikunci lebih dulu, jadi dua pencabutan Pengurus tidak bisa
// berjalan bersamaan dan menyisakan UKM tanpa Pengurus.
async function findGroup(db, groupId) {
  const [[group]] = await db.execute(
    'SELECT id, name, status FROM user_groups WHERE id = ? FOR UPDATE',
    [Number(groupId) || 0],
  );
  if (!group) throw new Error('UKM tidak ditemukan.');
  return group;
}

async function findUser(db, username) {
  const [[user]] = await db.execute(
    `SELECT id, name, username, nim, status FROM users
      WHERE username = ? AND status <> 'deleted' FOR UPDATE`,
    [(username ?? '').trim().toLowerCase()],
  );
  if (!user) throw new Error('Akun tidak ditemukan.');
  return user;
}

async function findMembership(db, user, group) {
  const [[membership]] = await db.execute(
    'SELECT role, status FROM memberships WHERE user_id = ? AND group_id = ? FOR UPDATE',
    [user.id, group.id],
  );
  return membership;
}

function setMembership(db, user, group, changes, values = []) {
  return db.execute(
    `UPDATE memberships SET ${changes} WHERE user_id = ? AND group_id = ?`,
    [...values, user.id, group.id],
  );
}

async function requireOtherPengurus(db, user, group) {
  const [[{ total }]] = await db.execute(
    `SELECT COUNT(*) AS total
       FROM memberships m
       JOIN users u ON u.id = m.user_id AND u.status = 'active'
      WHERE m.group_id = ? AND m.user_id <> ?
        AND m.role = 'pengurus_ukm' AND m.status = 'active'`,
    [group.id, user.id],
  );
  if (Number(total) === 0) {
    throw new Error('Ini Pengurus aktif terakhir. Jadikan akun lain Pengurus lebih dulu.');
  }
}

const isPengurus = (membership) =>
  membership?.role === 'pengurus_ukm' && membership.status === 'active';

function requireActive(row, label) {
  if (row.status !== 'active') throw new Error(`${label} ini tidak aktif.`);
}
