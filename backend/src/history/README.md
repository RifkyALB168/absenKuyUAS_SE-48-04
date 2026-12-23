# Integrasi API Riwayat Kehadiran (M6)

Daftarkan `registerHistoryRoutes(router, { authenticate, pool, photoStore, publicBaseUrl })` pada router API HTTPS utama setelah setup Express + MySQL tersedia.

- `authenticate` memverifikasi sesi Bearer token dan mengisi `req.user.id`.
- `pool` menggunakan MySQL2 Promise pool dengan skema tabel yang sama seperti `backend/src/attendance/README.md`:
  - `attendances(id, event_id, user_id, lat, lng, jarak_m, accuracy_m, photo_path, status, created_at)`
  - `events(id, group_id, title, lat, lng, radius_m, address)`
  - `user_groups(id, name)`
- `photoStore.get(key)` membaca file dari penyimpanan privat dan mengembalikan `{ buffer, mimeType }` (atau `null` jika tidak ada).

## Endpoint

| Method & Path | Keterangan | Respons |
| --- | --- | --- |
| `GET /attendances/me` | Daftar riwayat milik `req.user.id` terurut terbaru (`created_at DESC`). Mendukung query opsional `?status=hadir\|izin\|ditolak`. | `200 { "data": [...] }`, `400 INVALID_STATUS`, `401 UNAUTHENTICATED` |
| `GET /attendances/:id` | Detail satu catatan riwayat. Wajib milik `req.user.id`. | `200 { "data": {...} }`, `400 INVALID_REQUEST`, `401 UNAUTHENTICATED`, `403 FORBIDDEN`, `404 NOT_FOUND` |
| `GET /attendances/:id/photo` | Mengirim biner foto bukti privat (`image/jpeg`, `image/png`, `image/webp`) dengan `Cache-Control: private, no-store` setelah cek kepemilikan. | `200 <binary>`, `401`, `403 FORBIDDEN`, `404 NOT_FOUND` / `PHOTO_NOT_FOUND` |

## Aturan Status & Retensi (PRD v1.2 Bagian 6)

- **Status penolakan:** Percobaan presensi yang gagal (`OUT_OF_RANGE`, `WINDOW_CLOSED`, `MOCKED_LOCATION`) ditolak langsung saat submit dan tidak membuat baris di tabel `attendances`. Filter `?status=ditolak` (dan chip `Ditolak` di mobile) mencakup `izin_ditolak` serta `ditolak`; filter `?status=izin` mencakup `izin_pending` dan `izin_disetujui`.
- **Izin yang berubah menjadi Hadir:** Jika peserta sempat mengajukan izin lalu hadir langsung, `attendances.status` menjadi `'hadir'`. Serialisasi hanya mengisi `leave_type` dan `reason` bila `status` berawalan `'izin_'`.
- **Retensi bukti (180 hari):** Saat `photo_path`, `lat`, `lng`, `jarak_m`, dan `accuracy_m` bernilai `NULL`, `GET /attendances/me` dan `GET /attendances/:id` tetap mengembalikan `200` dengan `photo_url: null`, sedangkan `GET /attendances/:id/photo` mengembalikan `404 PHOTO_NOT_FOUND`.

## Uji lokal (Node.js bawaan, tanpa dependensi)

```bash
node --test backend/src/history/route.test.mjs
```
