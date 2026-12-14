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

## Uji lokal (Node.js bawaan, tanpa dependensi)

```bash
node --test backend/src/history/route.test.mjs
```
