# Integrasi API Event (M3)

Daftarkan `registerEventsRoutes(router, { authenticate, pool })` pada router API HTTPS utama setelah setup Express + MySQL tersedia. Modul memakai penamaan tabel PRD sebagai kontrak awal; `backend/migrations/003_create_events_and_attendances.sql` membuat tabel `events` dan `attendances`, lalu `backend/migrations/004_events_schedule_and_creator.sql` menambahkan kolom `description`, `schedule`, dan `creator_id` pada `events`; `users`, `user_groups`, dan `memberships` berasal dari migrasi setup backend yang harus dijalankan lebih dulu.

- `authenticate` memverifikasi sesi Bearer token dan mengisi `req.user.id`.
- `pool` merupakan pool MySQL2 dengan API Promise. Modul membaca `events`, `user_groups g` (status `active`), `memberships m` (`status = 'active'`, role `user` atau `pengurus_ukm`), dan `users u` (`status = 'active'`).
- Semua endpoint mensyaratkan path `id` angka positif (`/^[1-9]\d{0,19}$/`) dan sesi login.
- List dan detail hanya melayani member aktif UKM pemilik event (access join). Cross-UKM menjadi `403 FORBIDDEN`. Create dan patch hanya untuk role `pengurus_ukm`.
- Update memakai last-write-wins: tanpa lock dan tanpa kolom versi.
- `address` nullable, maksimal 255 karakter. Judul maksimal 150 karakter, deskripsi maksimal 65.535 byte UTF-8, radius bilangan bulat 30–4.294.967.295 meter. Masukan di luar batas ditolak 400 sebelum query.
- UKM nonaktif ditolak pada gerbang daftar/buat kegiatan, selain pemeriksaan pada detail/ubah.
- Jalankan migrasi `015_event_ends_at.sql` melalui `npm run migrate` sebelum menerapkan backend ini. `ends_at` menyimpan Jam Selesai kegiatan, terpisah dari `window_close`. Nilainya ISO UTC dan harus setelah `schedule` bila dikirim. POST tanpa field ini tetap diterima untuk kompatibilitas klien lama; PATCH yang tidak mengirimnya mempertahankan nilai sebelumnya.
- Kegiatan lama memiliki `ends_at: null`; migrasi tidak mengisi perkiraan atau mengubah akun, sesi dan data kegiatan lama. Aplikasi meminta Pengurus memeriksa Jam Selesai saat mengedit data lama.

## Endpoint

| Method & Path | Keterangan | Respons |
| --- | --- | --- |
| `GET /groups/:id/events` | Daftar event UKM `:id` terurut `window_open ASC, id ASC`; status `cancelled` dikecualikan. | `200 { "data": [...] }`, `400 INVALID_REQUEST`, `401 UNAUTHENTICATED`, `403 FORBIDDEN` |
| `POST /groups/:id/events` | Membuat event published pada UKM `:id`. Hanya `pengurus_ukm`. Semua field wajib kecuali `address`. | `201 { "data": {...} }`, `400 INVALID_REQUEST` / `INVALID_SCHEDULE` / `INVALID_LOCATION` / `RADIUS_TOO_SMALL`, `401`, `403 FORBIDDEN` |
| `GET /events/:id` | Detail satu event, termasuk event `cancelled` (hanya daftar yang mengecualikan). | `200 { "data": {...} }`, `400 INVALID_REQUEST`, `401`, `403 FORBIDDEN`, `404 NOT_FOUND` |
| `PATCH /events/:id` | Perubahan sebagian; field yang tidak dikirim memakai nilai lama. Hanya `pengurus_ukm`. | `200 { "data": {...} }`, `400 INVALID_REQUEST` / `INVALID_SCHEDULE` / `INVALID_LOCATION` / `RADIUS_TOO_SMALL`, `401`, `403 FORBIDDEN`, `404 NOT_FOUND` |

## Satuan dan format

- `radius_m` dalam meter; minimum 30 (`RADIUS_TOO_SMALL` di bawah itu).
- `schedule`, `window_open`, `window_close` UTC ISO 8601. Respons memakai format MySQL `YYYY-MM-DDTHH:MM:SS.000000Z`. `window_close` wajib setelah `window_open` (`INVALID_SCHEDULE`).
- `lat` pada rentang [-90, 90], `lng` pada rentang [-180, 180] (`INVALID_LOCATION`).
- `status` event: `published` atau `cancelled`.

## Kode kesalahan

| HTTP | `code` | Sebab |
| --- | --- | --- |
| 401 | `UNAUTHENTICATED` | Tidak ada `req.user` (sesi tidak valid). |
| 403 | `FORBIDDEN` | Bukan member aktif UKM pemilik event; atau create/patch tanpa role `pengurus_ukm`. |
| 404 | `NOT_FOUND` | `events/:id` tidak dikenal (sebelum cek keanggotaan). |
| 400 | `INVALID_REQUEST` | Path `id` bukan angka positif, atau field wajib POST tidak lengkap/kosong. |
| 400 | `INVALID_SCHEDULE` | `window_close` tidak setelah `window_open`, atau timestamp window tidak valid. |
| 400 | `RADIUS_TOO_SMALL` | `radius_m` di bawah 30 meter. |
| 400 | `INVALID_LOCATION` | `lat`/`lng` di luar rentang. |

## Contoh payload

`GET /groups/7/events` → `200`:

```json
{
  "data": [
    {
      "id": 101,
      "group_id": 7,
      "title": "Rapat Pleno UKM Robotika",
      "description": "Pembahasan agenda semester",
      "schedule": "2026-12-01T09:00:00.000000Z",
      "window_open": "2026-12-01T08:30:00.000000Z",
      "window_close": "2026-12-01T09:30:00.000000Z",
      "lat": -6.97321,
      "lng": 107.63034,
      "address": "Gedung TULT Lt. 3",
      "radius_m": 50,
      "status": "published",
      "creator_id": 10,
      "created_at": "2026-11-20T04:15:00.000000Z",
      "updated_at": "2026-11-20T04:15:00.000000Z"
    }
  ]
}
```

`POST /groups/7/events` (request):

```json
{
  "title": "Sosialisasi Kepengurusan",
  "description": "Perkenalan pengurus baru",
  "schedule": "2026-12-05T10:00:00Z",
  "window_open": "2026-12-05T09:30:00Z",
  "window_close": "2026-12-05T10:30:00Z",
  "lat": -6.97321,
  "lng": 107.63034,
  "radius_m": 30,
  "address": null
}
```

`POST /groups/7/events` → `201`:

```json
{
  "data": {
    "id": 201,
    "group_id": 7,
    "title": "Sosialisasi Kepengurusan",
    "description": "Perkenalan pengurus baru",
    "schedule": "2026-12-05T10:00:00.000000Z",
    "window_open": "2026-12-05T09:30:00.000000Z",
    "window_close": "2026-12-05T10:30:00.000000Z",
    "lat": -6.97321,
    "lng": 107.63034,
    "address": null,
    "radius_m": 30,
    "status": "published",
    "creator_id": 10,
    "created_at": "2026-11-20T04:15:00.000000Z",
    "updated_at": "2026-11-20T04:15:00.000000Z"
  }
}
```

`GET /events/101` → `200`:

```json
{
  "data": {
    "id": 101,
    "group_id": 7,
    "title": "Rapat Pleno UKM Robotika",
    "description": "Pembahasan agenda semester",
    "schedule": "2026-12-01T09:00:00.000000Z",
    "window_open": "2026-12-01T08:30:00.000000Z",
    "window_close": "2026-12-01T09:30:00.000000Z",
    "lat": -6.97321,
    "lng": 107.63034,
    "address": "Gedung TULT Lt. 3",
    "radius_m": 50,
    "status": "published",
    "creator_id": 10,
    "created_at": "2026-11-20T04:15:00.000000Z",
    "updated_at": "2026-11-20T04:15:00.000000Z"
  }
}
```

`PATCH /events/101` (request, hanya field yang berubah):

```json
{
  "window_open": "2026-12-01T10:00:00Z",
  "window_close": "2026-12-01T11:30:00Z"
}
```

`PATCH /events/101` → `200`:

```json
{
  "data": {
    "id": 101,
    "group_id": 7,
    "title": "Rapat Pleno UKM Robotika",
    "description": "Pembahasan agenda semester",
    "schedule": "2026-12-01T09:00:00.000000Z",
    "window_open": "2026-12-01T10:00:00.000000Z",
    "window_close": "2026-12-01T11:30:00.000000Z",
    "lat": -6.97321,
    "lng": 107.63034,
    "address": "Gedung TULT Lt. 3",
    "radius_m": 50,
    "status": "published",
    "creator_id": 10,
    "created_at": "2026-11-20T04:15:00.000000Z",
    "updated_at": "2026-11-20T05:00:00.000000Z"
  }
}
```

## Uji lokal (Node.js bawaan, tanpa dependensi)

```bash
node --test backend/src/events/route.test.mjs
```
