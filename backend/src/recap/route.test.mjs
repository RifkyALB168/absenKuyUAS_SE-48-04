import assert from 'node:assert/strict';
import { after, before, beforeEach, test } from 'node:test';

import { authenticate } from '../auth/auth.middleware.mjs';
import { createGroupsRouter } from '../groups/route.mjs';
import { startApi } from '../testing/api-harness.mjs';
import { recapToCsv, statusLabels } from './recap.mjs';
import { createRecapRouter } from './route.mjs';

const ids = { arif: 1, budi: 2, citra: 3, dewi: 4, eka: 5, fajar: 6 };
const hour = 3600 * 1000;
const photo = Buffer.from([255, 216, 255, 1]);

let api;

before(async () => {
  api = await startApi({
    users: ids,
    mount: (app, pool) => {
      app.use('/groups', createGroupsRouter({ authenticate, pool }));
      app.use(
        createRecapRouter({
          authenticate,
          pool,
          photoStore: {
            get: async (key) =>
              key === 'foto-budi'
                ? { buffer: photo, mimeType: 'image/jpeg' }
                : null,
          },
        }),
      );
    },
  });
});

after(() => api?.stop());

const fromNow = (hours) => new Date(Date.now() + hours * hour);
const utc = (date) => date.toISOString().slice(0, 19).replace('T', ' ');

async function addMember(userId, groupId, joined, extra = {}) {
  const { role = 'user', status = 'active', left = null } = extra;
  await api.pool.execute(
    `INSERT INTO memberships (user_id, group_id, role, status, joined_at, left_at)
     VALUES (?, ?, ?, ?, ?, ?)`,
    [userId, groupId, role, status, joined, left],
  );
}

async function addEvent(id, groupId, open, close, status = 'published') {
  await api.pool.execute(
    `INSERT INTO events (id, group_id, title, schedule, window_open,
       window_close, lat, lng, radius_m, status, creator_id)
     VALUES (?, ?, ?, ?, ?, ?, -6.97, 107.63, 50, ?, 1)`,
    [id, groupId, `Kegiatan ${id}`, utc(open), utc(open), utc(close), status],
  );
}

async function addAttendance(id, eventId, userId, status = 'hadir', at = fromNow(-2.5)) {
  await api.pool.execute(
    `INSERT INTO attendances (id, event_id, user_id, lat, lng, jarak_m,
       accuracy_m, photo_path, status, request_id, created_at)
     VALUES (?, ?, ?, -6.9701, 107.6301, 12.34, 5, 'foto-budi', ?, ?, ?)`,
    [id, eventId, userId, status, String(id).padStart(32, '0'), utc(at)],
  );
}

// Kegiatan 1 (UKM A) sudah ditutup: dibuka 3 jam lalu, ditutup 2 jam lalu.
// Kegiatan 2 milik UKM B. Arif Pengurus UKM A dan Anggota UKM B.
beforeEach(async () => {
  for (const table of ['attendances', 'events', 'memberships']) {
    await api.pool.query(`DELETE FROM ${table}`);
  }
  await addMember(ids.arif, 1, fromNow(-100), { role: 'pengurus_ukm' });
  await addMember(ids.budi, 1, fromNow(-100));
  await addMember(ids.citra, 2, fromNow(-100), { role: 'pengurus_ukm' });
  await addMember(ids.arif, 2, fromNow(-100));
  await addEvent(1, 1, fromNow(-3), fromNow(-2));
  await addEvent(2, 2, fromNow(-3), fromNow(-2));
});

async function recap(eventId = 1) {
  const res = await api.call('arif', `/events/${eventId}/attendances`);
  assert.equal(res.status, 200);
  const { summary, participants } = res.body.data;
  // Jumlah per status harus selalu sama dengan jumlah peserta.
  assert.equal(summary.total, participants.length);
  for (const status of Object.keys(statusLabels)) {
    assert.equal(
      summary[status],
      participants.filter((item) => item.status === status).length,
    );
  }
  return res.body.data;
}

const byName = (data) =>
  Object.fromEntries(data.participants.map((p) => [p.name, p.status]));

test('rekap memuat peserta, jumlah, dan titik lokasi', async () => {
  await addAttendance(7, 1, ids.budi);
  const data = await recap();
  assert.deepEqual(byName(data), { arif: 'tidak_hadir', budi: 'hadir' });
  assert.equal(data.event.title, 'Kegiatan 1');
  assert.equal(data.event.lat, -6.97);
  const budi = data.participants[1];
  assert.deepEqual(budi.location, {
    lat: -6.9701,
    lng: 107.6301,
    distance_m: 12.34,
    accuracy_m: 5,
    is_mocked: false,
  });
  assert.equal(budi.has_photo, true);
  assert.equal(budi.attendance_id, 7);
  assert.ok(Math.abs(Date.parse(budi.recorded_at) - fromNow(-2.5)) < 5000);
  assert.equal(data.participants[0].location, null);
  assert.equal(budi.username, 'budi');
  assert.equal(budi.nim, 'NIM2');
  assert.equal('email' in budi, false);
  assert.equal(JSON.stringify(data).includes('foto-budi'), false);
});

test('peserta adalah anggota yang aktif saat jendela presensi dibuka', async () => {
  await addMember(ids.citra, 1, fromNow(-2.5)); // bergabung setelah dibuka
  await addMember(ids.dewi, 1, fromNow(-100), {
    status: 'inactive',
    left: fromNow(-1), // keluar setelah kegiatan
  });
  await addMember(ids.eka, 1, fromNow(-100), {
    status: 'inactive',
    left: fromNow(-4), // keluar sebelum kegiatan
  });
  await addMember(ids.fajar, 1, null, { status: 'pending' });
  assert.deepEqual(byName(await recap()), {
    arif: 'tidak_hadir',
    budi: 'tidak_hadir',
    dewi: 'tidak_hadir',
  });

  // Catatan presensi selalu tampil walaupun orangnya baru bergabung.
  await addAttendance(1, 1, ids.citra);
  assert.equal(byName(await recap()).citra, 'hadir');
});

test('mencabut anggota tidak mengubah rekap kegiatan lama', async () => {
  const before = byName(await recap());
  const revoke = () =>
    api.call('arif', '/groups/1/members/2', {
      method: 'PATCH',
      body: { status: 'inactive' },
    });
  assert.equal((await revoke()).status, 200);
  assert.deepEqual(byName(await recap()), before);
  await addEvent(3, 1, fromNow(1), fromNow(2));
  assert.deepEqual(byName(await recap(3)), { arif: 'belum_presensi' });
});

test('belum presensi berubah menjadi tidak hadir setelah jendela ditutup', async () => {
  await addEvent(3, 1, fromNow(-1), fromNow(1));
  assert.equal(byName(await recap(3)).budi, 'belum_presensi');
  await api.pool.execute('UPDATE events SET window_close = ? WHERE id = 3', [
    utc(fromNow(-0.1)),
  ]);
  assert.equal(byName(await recap(3)).budi, 'tidak_hadir');
});

test('kegiatan batal tidak mencatat siapa pun tidak hadir', async () => {
  await addEvent(3, 1, fromNow(-3), fromNow(-2), 'cancelled');
  assert.deepEqual((await recap(3)).participants, []);
  await addAttendance(1, 3, ids.budi);
  assert.deepEqual(byName(await recap(3)), { budi: 'hadir' });
});

test('izin tampil tanpa titik lokasi dan foto', async () => {
  await addAttendance(1, 1, ids.budi, 'izin_disetujui');
  const budi = (await recap()).participants[1];
  assert.equal(budi.status, 'izin_disetujui');
  assert.equal(budi.location, null);
  assert.equal(budi.has_photo, false);
  const res = await api.call('arif', '/events/1/attendances/1/photo');
  assert.equal(res.status, 404);
});

test('rekap, CSV, dan foto ditolak untuk selain Pengurus UKM tersebut', async () => {
  await addAttendance(7, 1, ids.budi);
  await addAttendance(8, 2, ids.arif);
  for (const path of ['attendances', 'attendances.csv', 'attendances/7/photo']) {
    assert.equal((await api.call(null, `/events/1/${path}`)).status, 401);
    for (const [name, eventId] of [
      ['budi', 1], // Anggota UKM A
      ['citra', 1], // Pengurus UKM B
      ['arif', 2], // Anggota UKM B
      ['arif', 999], // tidak ada
    ]) {
      const res = await api.call(name, `/events/${eventId}/${path}`);
      assert.equal(res.status, 403);
      assert.equal(JSON.stringify(res.body).includes('Kegiatan'), false);
    }
    assert.equal((await api.call('arif', `/events/abc/${path}`)).status, 400);
  }
  // Foto UKM B tidak dapat diambil lewat kegiatan UKM A.
  const cross = await api.call('arif', '/events/1/attendances/8/photo');
  assert.equal(cross.status, 404);
});

test('Pengurus melihat foto bukti', async () => {
  await addAttendance(7, 1, ids.budi);
  const res = await api.fetch('arif', '/events/1/attendances/7/photo');
  assert.equal(res.status, 200);
  assert.equal(res.headers.get('content-type'), 'image/jpeg');
  assert.equal(res.headers.get('cache-control'), 'private, no-store');
  assert.deepEqual(Buffer.from(await res.arrayBuffer()), photo);
});

test('CSV memuat peserta dan jumlah yang sama dengan layar', async () => {
  await addAttendance(7, 1, ids.budi);
  const data = await recap();
  const res = await api.fetch('arif', '/events/1/attendances.csv');
  assert.equal(res.status, 200);
  assert.match(res.headers.get('content-type'), /^text\/csv/);
  assert.match(
    res.headers.get('content-disposition'),
    /^attachment; filename="rekap-kegiatan-1-\d{4}-\d\d-\d\d\.csv"$/,
  );
  const bytes = Buffer.from(await res.arrayBuffer());
  assert.deepEqual([...bytes.subarray(0, 3)], [0xef, 0xbb, 0xbf]);
  const text = bytes.toString('utf8');
  assert.equal(text, recapToCsv(data));
  assert.match(text, /\r\nHadir,1\r\n/);
  assert.match(text, /\r\nTidak hadir,1\r\nTotal peserta,2\r\n/);
  assert.match(text, /\r\n1,arif,arif,NIM1,Tidak hadir,,\r\n/);
  assert.match(text, /\r\n2,budi,budi,NIM2,Hadir,\d{4}-[\d-]+ [\d:]+,12\r\n/);
});

test('akun tanpa NIM dan akun terhapus tetap tampil di rekap dan CSV', async () => {
  await addAttendance(7, 1, ids.budi);
  try {
    await api.pool.query("UPDATE users SET nim = NULL WHERE id = 1");
    await api.pool.query(
      `UPDATE users SET name = 'Akun dihapus', username = NULL, nim = NULL,
         email = NULL, status = 'deleted' WHERE id = 2`,
    );
    const [deleted, arif] = (await recap()).participants;
    assert.equal(arif.nim, null);
    assert.deepEqual(
      [deleted.name, deleted.username, deleted.nim, deleted.status],
      ['Akun dihapus', null, null, 'hadir'],
    );
    const csv = await (await api.fetch('arif', '/events/1/attendances.csv')).text();
    assert.match(csv, /,Akun dihapus,,,Hadir,/);
    assert.doesNotMatch(csv, /null|undefined/);
  } finally {
    await api.pool.query("UPDATE users SET nim = 'NIM1' WHERE id = 1");
    await api.pool.query(
      `UPDATE users SET name = 'budi', username = 'budi', nim = 'NIM2',
         status = 'active' WHERE id = 2`,
    );
  }
});

test('CSV aman dari rumus, koma, dan kutip serta memakai WIB', () => {
  const text = recapToCsv({
    event: {
      title: 'Rapat, "Pleno"',
      window_open: '2026-12-01T18:00:00Z',
      window_close: '2026-12-01T19:00:00Z',
    },
    summary: { total: 1 },
    participants: [
      { name: '=HYPERLINK("x")', username: 'budi', nim: '+62', status: 'hadir', recorded_at: null },
    ],
  });
  assert.ok(text.includes('Kegiatan,"Rapat, ""Pleno"""'));
  assert.ok(text.includes('2026-12-02 01:00,2026-12-02 02:00'));
  assert.ok(text.includes(`"'=HYPERLINK(""x"")",budi,'+62,Hadir`));
});
