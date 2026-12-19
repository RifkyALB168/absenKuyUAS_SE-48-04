# Rekap kegiatan dan ekspor CSV (M7, KHA-03)

Butuh migrasi `005_add_membership_left_at.sql`. Semua endpoint memerlukan sesi Bearer token dari Pengurus aktif UKM pemilik kegiatan. Kegiatan yang tidak ada dan kegiatan UKM lain sama-sama dijawab `403 FORBIDDEN`.

| Method & Path | Respons |
| --- | --- |
| `GET /events/:id/attendances` | `200 { "data": { event, summary, participants } }` |
| `GET /events/:id/attendances.csv` | File CSV dengan nama di `Content-Disposition`. Isinya dari data yang sama dengan endpoint di atas, waktu dalam WIB. |
| `GET /events/:id/attendances/:attendanceId/photo` | Foto bukti. `404 PHOTO_NOT_FOUND`, atau `503 PHOTO_UNAVAILABLE` selama `photoStore` belum dipasang di `server.mjs`. |

## Definisi peserta

Peserta adalah anggota, termasuk Pengurus, yang sudah aktif saat jendela presensi dibuka (`window_open`), ditambah siapa pun yang punya catatan presensi. Skor keaktifan (S3) perlu memakai `isParticipant` dari `recap.mjs` supaya hasilnya sama.

- Anggota yang dicabut setelah kegiatan tetap terhitung, berdasarkan `memberships.left_at`. Admin yang mengubah status langsung di database perlu mengisi `left_at` juga.
- Anggota yang keluar lalu bergabung kembali dihitung sejak bergabung kembali. Kegiatan lama tanpa catatan presensi tidak ikut terhitung.
- Kegiatan yang dibatalkan hanya menampilkan catatan yang sudah ada.

## Status

`hadir`, `izin_pending`, `izin_disetujui`, `izin_ditolak`, dan `ditolak` berasal dari `attendances.status`. Peserta tanpa catatan berstatus `belum_presensi` sampai `window_close`, lalu `tidak_hadir`. `summary` memuat jumlah setiap status dan `total`.

## Data untuk peta (M5)

Titik kegiatan ada di `event.lat`, `event.lng`, dan `event.radius_m`. Titik peserta ada di `participants[].location` (`lat`, `lng`, `distance_m`, `accuracy_m`, `is_mocked`), bernilai `null` jika tidak ada bukti lokasi. Koordinat tidak disertakan dalam CSV.
