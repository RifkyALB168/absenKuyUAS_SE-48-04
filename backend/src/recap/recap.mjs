/** Urutan ini juga dipakai untuk baris jumlah pada CSV. */
export const statusLabels = {
  hadir: 'Hadir',
  izin_disetujui: 'Izin disetujui',
  izin_pending: 'Izin menunggu',
  izin_ditolak: 'Izin ditolak',
  ditolak: 'Presensi ditolak',
  belum_presensi: 'Belum presensi',
  tidak_hadir: 'Tidak hadir',
};

/**
 * Peserta kegiatan adalah anggota, termasuk Pengurus, yang sudah aktif saat
 * jendela presensi dibuka, ditambah siapa pun yang punya catatan presensi.
 * Rekap, CSV, dan skor keaktifan harus memakai definisi ini.
 */
export function isParticipant(row, event) {
  if (row.attendance_id) return true;
  // Kegiatan yang batal tidak membuat siapa pun tercatat tidak hadir.
  if (!['published', 'completed'].includes(event.status)) return false;
  if (row.user_status !== 'active') return false;

  const open = new Date(event.window_open);
  if ((row.joined_at ?? row.member_since) > open) return false;
  return (
    row.member_status === 'active' ||
    (row.member_status === 'inactive' && row.left_at > open)
  );
}

/** Data rekap satu kegiatan, sumber bersama untuk layar dan CSV. */
export async function loadRecap({ pool, event, now = new Date() }) {
  const [rows] = await pool.execute(
    `SELECT u.id AS user_id, u.name, u.username, u.nim, u.status AS user_status,
            m.status AS member_status, m.joined_at, m.left_at,
            m.created_at AS member_since,
            a.id AS attendance_id, a.status, a.lat, a.lng,
            a.jarak_m, a.accuracy_m, a.is_mocked, a.photo_path,
            DATE_FORMAT(a.created_at, '%Y-%m-%dT%H:%i:%sZ') AS recorded_at
       FROM (SELECT user_id FROM memberships WHERE group_id = ?
             UNION
             SELECT user_id FROM attendances WHERE event_id = ?) p
       JOIN users u ON u.id = p.user_id
       LEFT JOIN memberships m ON m.user_id = u.id AND m.group_id = ?
       LEFT JOIN attendances a ON a.user_id = u.id AND a.event_id = ?
      ORDER BY u.name, u.id`,
    [event.group_id, event.id, event.group_id, event.id],
  );

  const absentStatus =
    now < new Date(event.window_close) ? 'belum_presensi' : 'tidak_hadir';
  const participants = rows
    .filter((row) => isParticipant(row, event))
    .map((row) => toParticipant(row, absentStatus));

  const summary = { total: participants.length };
  for (const status of Object.keys(statusLabels)) summary[status] = 0;
  for (const { status } of participants) summary[status] += 1;

  return { event, summary, participants };
}

function toParticipant(row, absentStatus) {
  const status = row.status ?? absentStatus;
  // Pengajuan izin tidak punya bukti lokasi dan selfie.
  const hasEvidence = status === 'hadir' || status === 'ditolak';
  return {
    user_id: row.user_id,
    name: row.name,
    username: row.username ?? null,
    nim: row.nim ?? null,
    status,
    attendance_id: row.attendance_id ?? null,
    recorded_at: row.recorded_at ?? null,
    location: hasEvidence
      ? {
          lat: Number(row.lat),
          lng: Number(row.lng),
          distance_m: Number(row.jarak_m),
          accuracy_m: Number(row.accuracy_m),
          is_mocked: Boolean(row.is_mocked),
        }
      : null,
    has_photo: hasEvidence && Boolean(row.photo_path),
  };
}

/** CSV UTF-8 dengan BOM supaya Excel membaca huruf beraksen dengan benar. */
export function recapToCsv({ event, summary, participants }) {
  const lines = [
    ['Kegiatan', event.title],
    ['Jendela presensi (WIB)', toWib(event.window_open), toWib(event.window_close)],
    [],
    ['Status', 'Jumlah'],
    ...Object.entries(statusLabels).map(([key, label]) => [label, summary[key]]),
    ['Total peserta', summary.total],
    [],
    ['No', 'Nama', 'Username', 'NIM', 'Status', 'Waktu tercatat (WIB)', 'Jarak (m)'],
    ...participants.map((item, index) => [
      index + 1,
      item.name,
      item.username ?? '',
      item.nim ?? '',
      statusLabels[item.status],
      item.recorded_at ? toWib(item.recorded_at) : '',
      item.location ? Math.round(item.location.distance_m) : '',
    ]),
  ];
  return `\uFEFF${lines.map((cells) => cells.map(csvCell).join(',')).join('\r\n')}\r\n`;
}

export function recapFileName({ event }) {
  const slug = event.title
    .normalize('NFKD')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .slice(0, 60)
    .replace(/^-+|-+$/g, '');
  const date = toWib(event.window_open).slice(0, 10);
  return `rekap-${slug || 'kegiatan'}-${date}.csv`;
}

function csvCell(value) {
  let text = String(value);
  // Nama dan judul diisi pengguna; jangan sampai dijalankan sebagai rumus.
  if (/^\s*[=+\-@]/.test(text) || /^[\t\r\n]/.test(text)) text = `'${text}`;
  return /[",\r\n]/.test(text) ? `"${text.replaceAll('"', '""')}"` : text;
}

function toWib(value) {
  const wib = new Date(Date.parse(value) + 7 * 3600 * 1000);
  return wib.toISOString().slice(0, 16).replace('T', ' ');
}
