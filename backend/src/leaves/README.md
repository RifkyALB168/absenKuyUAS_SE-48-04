# Pengajuan izin dan sakit (S1, KHA-05)

Butuh migrasi `006_create_leave_requests.sql`. Semua endpoint memerlukan sesi Bearer token.

| Method & Path | Akses | Respons |
| --- | --- | --- |
| `POST /events/:id/leaves` | Anggota aktif UKM | `201 { "data": { id, status: "izin_pending" } }` |
| `GET /groups/:groupId/leaves` | Pengurus UKM | `200 { "data": [...] }`, yang menunggu lebih dulu, paling banyak 200 |
| `GET /leaves/:id/evidence` | Pengurus UKM | Foto bukti |
| `PATCH /leaves/:id` | Pengurus UKM | `200 { "data": { id, status } }` |

`POST` memakai multipart: `type` (`sakit` atau `izin`), `reason` (1–200 karakter), dan file `evidence` (JPEG/PNG/WebP sampai 2 MB). Header `Idempotency-Key` berisi 32 karakter hex; mengulang kunci yang sama mengembalikan `200` dengan pengajuan yang sama. Body `PATCH` adalah `{ "status": "izin_disetujui" }` atau `{ "status": "izin_ditolak" }`.

Penolakan: `LEAVE_CLOSED` setelah `window_close`, `LEAVE_EXISTS` jika sudah pernah mengajukan, `ALREADY_ATTENDED` jika sudah presensi, dan `LEAVE_ALREADY_DECIDED` jika keputusan sudah ada atau anggota sudah presensi.

## Status

Status hanya disimpan di `attendances.status` (`izin_pending`, `izin_disetujui`, `izin_ditolak`), jadi riwayat, rekap, dan CSV membacanya tanpa perubahan. Baris izin tidak punya lokasi (`lat`, `lng`, `jarak_m`, `accuracy_m` bernilai `NULL`) dan `photo_path` berisi foto bukti, sehingga pengaju melihatnya lewat `GET /attendances/:id/photo`.

Anggota yang pernah mengajukan izin tetap bisa presensi selama jendela dibuka. Presensi yang sah mengganti status izin menjadi `hadir`, dan pengajuannya hilang dari antrean.

## Usulan untuk skor (S3)

`izin_disetujui` tidak dihitung sebagai hadir maupun tidak hadir. `izin_pending` dan `izin_ditolak` dihitung tidak hadir setelah jendela ditutup. Perlu disepakati dengan Daniartha dan Ibnu.
