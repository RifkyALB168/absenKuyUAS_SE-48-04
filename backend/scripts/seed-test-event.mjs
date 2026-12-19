import { fileURLToPath } from 'node:url';

export const DEFAULT_OPTIONS = Object.freeze({
  lat: -6.97321,
  lng: 107.6384,
  radius: 50,
  address: 'Titik uji kampus',
  title: 'Kegiatan Uji Lapangan',
});

export const MIN_RADIUS_M = 30;

export const DEFAULT_DESCRIPTION = 'Kegiatan uji untuk verifikasi lapangan.';

export const WINDOW_OPEN_OFFSET_MS = 60 * 60 * 1000;
export const WINDOW_CLOSE_OFFSET_MS = 3 * 60 * 60 * 1000;

const optionFlags = new Set(['--group', '--lat', '--lng', '--radius', '--address', '--title', '--user']);

const insertEventSql = `INSERT INTO events
  (group_id, title, description, schedule, window_open, window_close,
   lat, lng, address, radius_m, status, creator_id)
 VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'published', ?)`;

// Konversi Date ke format DATETIME MySQL dalam UTC (`YYYY-MM-DD HH:MM:SS`).
// MySQL menolak format ISO dengan T/Z.
export function toSqlUtc(date) {
  return date.toISOString().slice(0, 19).replace('T', ' ');
}

function parseNumber(raw, fallback, flag) {
  if (raw === undefined) return fallback;
  const value = Number(raw);
  if (!Number.isFinite(value)) {
    throw new Error(`Nilai ${flag} harus berupa angka.`);
  }
  return value;
}

export function parseArgs(argv = []) {
  const raw = {};
  const args = [...argv];

  while (args.length > 0) {
    const token = args.shift();
    if (!token.startsWith('--')) {
      throw new Error(`Argumen tidak dikenal: ${token}`);
    }

    let flag = token;
    let value;
    const equals = token.indexOf('=');
    if (equals !== -1) {
      flag = token.slice(0, equals);
      value = token.slice(equals + 1);
    } else {
      value = args.shift();
    }

    if (!optionFlags.has(flag)) {
      throw new Error(`Opsi tidak dikenal: ${flag}`);
    }
    if (value === undefined || value === '') {
      throw new Error(`Nilai untuk ${flag} wajib diisi.`);
    }

    raw[flag.slice(2)] = value;
  }

  if (!raw.group) {
    throw new Error('--group wajib diisi.');
  }
  if (!/^[1-9]\d*$/.test(raw.group) || !Number.isSafeInteger(Number(raw.group))) {
    throw new Error('--group harus berupa ID UKM yang valid.');
  }
  const groupId = Number(raw.group);

  const lat = parseNumber(raw.lat, DEFAULT_OPTIONS.lat, '--lat');
  const lng = parseNumber(raw.lng, DEFAULT_OPTIONS.lng, '--lng');
  if (lat < -90 || lat > 90) {
    throw new Error('--lat harus di antara -90 dan 90.');
  }
  if (lng < -180 || lng > 180) {
    throw new Error('--lng harus di antara -180 dan 180.');
  }

  const radius = parseNumber(raw.radius, DEFAULT_OPTIONS.radius, '--radius');
  if (!Number.isInteger(radius)) {
    throw new Error('--radius harus berupa bilangan bulat meter.');
  }
  if (radius < MIN_RADIUS_M) {
    throw new Error(`--radius minimal ${MIN_RADIUS_M} meter.`);
  }

  const address = raw.address === undefined ? DEFAULT_OPTIONS.address : raw.address.trim();
  const title = raw.title === undefined ? DEFAULT_OPTIONS.title : raw.title.trim();
  if (!address) {
    throw new Error('--address tidak boleh kosong.');
  }
  if (!title) {
    throw new Error('--title tidak boleh kosong.');
  }

  return {
    groupId,
    lat,
    lng,
    radius,
    address,
    title,
    userEmail: raw.user ? raw.user.trim().toLowerCase() : null,
  };
}

// Parameter INSERT events, berurutan sesuai insertEventSql.
// Jendela presensi: buka 1 jam sebelum sekarang, tutup 3 jam setelah sekarang.
export function buildEventParams({
  groupId,
  title,
  address,
  lat,
  lng,
  radius,
  creatorId,
  now = new Date(),
  description = DEFAULT_DESCRIPTION,
}) {
  const windowOpen = new Date(now.getTime() - WINDOW_OPEN_OFFSET_MS);
  const windowClose = new Date(now.getTime() + WINDOW_CLOSE_OFFSET_MS);

  return [
    groupId,
    title,
    description,
    toSqlUtc(now),
    toSqlUtc(windowOpen),
    toSqlUtc(windowClose),
    lat,
    lng,
    address,
    radius,
    creatorId,
  ];
}

async function seedTestEvent() {
  let config;
  try {
    config = parseArgs(process.argv.slice(2));
  } catch (error) {
    console.error('Seed kegiatan uji gagal:', error.message);
    process.exitCode = 1;
    return;
  }

  // Impor pool secara lazy agar fungsi murni bisa diuji tanpa koneksi database.
  const { default: pool } = await import('../config/database.mjs');
  let connection;

  try {
    connection = await pool.getConnection();
    await connection.beginTransaction();

    const [groups] = await connection.execute(
      `SELECT id, name FROM user_groups WHERE id = ? AND status = 'active' LIMIT 1`,
      [config.groupId],
    );
    if (groups.length === 0) {
      throw new Error(`UKM dengan id ${config.groupId} tidak ditemukan atau tidak aktif.`);
    }
    const group = groups[0];

    if (config.userEmail) {
      const [users] = await connection.execute(
        `SELECT id, email FROM users WHERE email = ? LIMIT 1`,
        [config.userEmail],
      );
      if (users.length === 0) {
        throw new Error(`Pengguna dengan email ${config.userEmail} tidak ditemukan.`);
      }
      const member = users[0];

      await connection.execute(`UPDATE users SET email_verified_at = NOW() WHERE id = ?`, [
        member.id,
      ]);

      const [memberships] = await connection.execute(
        `SELECT id, status FROM memberships WHERE user_id = ? AND group_id = ? LIMIT 1`,
        [member.id, group.id],
      );

      if (memberships.length === 0) {
        await connection.execute(
          `INSERT INTO memberships (user_id, group_id, role, status, joined_at)
           VALUES (?, ?, 'user', 'active', NOW())`,
          [member.id, group.id],
        );
      } else if (memberships[0].status !== 'active') {
        await connection.execute(
          `UPDATE memberships SET status = 'active', joined_at = COALESCE(joined_at, NOW())
            WHERE id = ?`,
          [memberships[0].id],
        );
      }
    }

    // Pembuat event harus pengurus UKM aktif yang emailnya sudah terverifikasi.
    const [creators] = await connection.execute(
      `SELECT u.id, u.email
         FROM users u
         JOIN memberships m
           ON m.user_id = u.id AND m.group_id = ? AND m.role = 'pengurus_ukm' AND m.status = 'active'
        WHERE u.status = 'active' AND u.email_verified_at IS NOT NULL
        ORDER BY u.id ASC
        LIMIT 1`,
      [group.id],
    );
    if (creators.length === 0) {
      throw new Error(
        `Tidak ada pengurus UKM aktif terverifikasi di UKM ${group.id}. Jalankan "npm run provision:ukm" terlebih dahulu.`,
      );
    }
    const creator = creators[0];

    const now = new Date();
    const params = buildEventParams({
      groupId: group.id,
      title: config.title,
      address: config.address,
      lat: config.lat,
      lng: config.lng,
      radius: config.radius,
      creatorId: creator.id,
      now,
    });

    const [insert] = await connection.execute(insertEventSql, params);
    await connection.commit();

    const windowOpenIso = new Date(now.getTime() - WINDOW_OPEN_OFFSET_MS).toISOString();
    const windowCloseIso = new Date(now.getTime() + WINDOW_CLOSE_OFFSET_MS).toISOString();

    console.log('Kegiatan uji berhasil dibuat.');
    console.log(`ID Kegiatan   : ${insert.insertId}`);
    console.log(`ID UKM        : ${group.id}`);
    console.log(`Jendela Buka  : ${windowOpenIso} (UTC)`);
    console.log(`Jendela Tutup : ${windowCloseIso} (UTC)`);
    console.log(`Lokasi        : lat ${config.lat}, lng ${config.lng}`);
    console.log(`Radius        : ${config.radius} m`);
    console.log(`Pembuat       : ${creator.email}`);
  } catch (error) {
    if (connection) {
      await connection.rollback();
    }

    console.error('Seed kegiatan uji gagal:', error.message);
    process.exitCode = 1;
  } finally {
    if (connection) {
      connection.release();
    }

    await pool.end();
  }
}

const isMain = process.argv[1] === fileURLToPath(import.meta.url);
if (isMain) {
  await seedTestEvent();
}
