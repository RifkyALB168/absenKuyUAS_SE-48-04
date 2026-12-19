import assert from 'node:assert/strict';
import test from 'node:test';

import {
  DEFAULT_OPTIONS,
  MIN_RADIUS_M,
  buildEventParams,
  parseArgs,
  toSqlUtc,
} from './seed-test-event.mjs';

const sqlUtcPattern = /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/;

function sqlUtcToDate(value) {
  return new Date(`${value.replace(' ', 'T')}Z`);
}

test('parseArgs menerapkan nilai default saat hanya --group diberikan', () => {
  const config = parseArgs(['--group', '7']);

  assert.equal(config.groupId, 7);
  assert.equal(config.lat, -6.97321);
  assert.equal(config.lng, 107.6384);
  assert.equal(config.radius, 50);
  assert.equal(config.address, 'Titik uji kampus');
  assert.equal(config.title, 'Kegiatan Uji Lapangan');
  assert.equal(config.userEmail, null);
});

test('parseArgs membaca flag yang diberikan dan menormalkan email', () => {
  const config = parseArgs([
    '--group=12',
    '--lat',
    '-6.9',
    '--lng',
    '107.6',
    '--radius',
    '75',
    '--address',
    'Lapangan Kampus',
    '--title',
    'Uji Lapangan',
    '--user',
    '  Anggota@Example.com ',
  ]);

  assert.equal(config.groupId, 12);
  assert.equal(config.lat, -6.9);
  assert.equal(config.lng, 107.6);
  assert.equal(config.radius, 75);
  assert.equal(config.address, 'Lapangan Kampus');
  assert.equal(config.title, 'Uji Lapangan');
  assert.equal(config.userEmail, 'anggota@example.com');
});

test('parseArgs menolak --group yang hilang', () => {
  assert.throws(() => parseArgs([]), /--group wajib diisi/);
  assert.throws(() => parseArgs(['--radius', '50']), /--group wajib diisi/);
});

test('parseArgs menolak radius di bawah batas minimum', () => {
  assert.equal(MIN_RADIUS_M, 30);
  assert.throws(() => parseArgs(['--group', '7', '--radius', '29']), /minimal 30 meter/);
  assert.equal(parseArgs(['--group', '7', '--radius', '30']).radius, 30);
});

test('toSqlUtc menghasilkan format DATETIME MySQL UTC tanpa T/Z', () => {
  const value = toSqlUtc(new Date('2026-12-19T10:15:30.456Z'));

  assert.equal(value, '2026-12-19 10:15:30');
  assert.match(value, sqlUtcPattern);
});

test('buildEventParams menempatkan jendela presensi 1 jam sebelum dan 3 jam sesudah now', () => {
  const now = new Date('2026-12-19T10:00:00.000Z');
  const params = buildEventParams({
    groupId: 7,
    title: 'Kegiatan Uji Lapangan',
    address: 'Titik uji kampus',
    lat: -6.97321,
    lng: 107.6384,
    radius: 50,
    creatorId: 3,
    now,
  });

  const [groupId, title, description, schedule, windowOpen, windowClose, lat, lng, address, radius, creatorId] =
    params;

  assert.equal(groupId, 7);
  assert.equal(title, 'Kegiatan Uji Lapangan');
  assert.equal(description, 'Kegiatan uji untuk verifikasi lapangan.');
  assert.equal(lat, -6.97321);
  assert.equal(lng, 107.6384);
  assert.equal(address, 'Titik uji kampus');
  assert.equal(radius, 50);
  assert.equal(creatorId, 3);

  for (const value of [schedule, windowOpen, windowClose]) {
    assert.match(value, sqlUtcPattern);
  }

  assert.equal(schedule, '2026-12-19 10:00:00');
  assert.equal(windowOpen, '2026-12-19 09:00:00');
  assert.equal(windowClose, '2026-12-19 13:00:00');

  const openDelta = sqlUtcToDate(windowOpen).getTime() - sqlUtcToDate(schedule).getTime();
  const closeDelta = sqlUtcToDate(windowClose).getTime() - sqlUtcToDate(schedule).getTime();
  assert.equal(openDelta, -60 * 60 * 1000);
  assert.equal(closeDelta, 3 * 60 * 60 * 1000);
});

test('buildEventParams memakai default alamat dan judul', () => {
  const params = buildEventParams({
    groupId: 7,
    title: DEFAULT_OPTIONS.title,
    address: DEFAULT_OPTIONS.address,
    lat: DEFAULT_OPTIONS.lat,
    lng: DEFAULT_OPTIONS.lng,
    radius: DEFAULT_OPTIONS.radius,
    creatorId: 1,
    now: new Date('2026-12-19T00:00:00.000Z'),
  });

  assert.equal(params[1], 'Kegiatan Uji Lapangan');
  assert.equal(params[8], 'Titik uji kampus');
  assert.equal(params[4], '2026-12-18 23:00:00');
  assert.equal(params[5], '2026-12-19 03:00:00');
});
