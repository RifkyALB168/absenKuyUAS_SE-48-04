# Integrasi API presensi

Daftarkan `registerAttendanceRoute(router, { authenticate, multer, pool, photoStore })` pada router API HTTPS. Modul memakai penamaan tabel PRD sebagai kontrak awal sampai migrasi utama tersedia.

- `authenticate` memverifikasi sesi dan mengisi `req.user.id`. Rute memeriksa ulang akun aktif dengan email terverifikasi, keanggotaan aktif, UKM aktif, dan kegiatan yang dipublikasikan.
- `pool` merupakan pool MySQL2 dengan API Promise. Gunakan InnoDB. Modul memakai kolom `events(id, group_id, lat, lng, radius_m, window_open, window_close, status)`, `user_groups(id, status)`, `memberships(user_id, group_id, status)`, dan `users(id, status, email_verified_at)`. Kegiatan yang bisa dipresensi berstatus `published`. Simpan `window_open` dan `window_close` dalam UTC.
- Tabel `attendances` perlu `id` auto-increment, `event_id`, `user_id`, `lat`, `lng`, `jarak_m`, `accuracy_m`, `photo_path`, `is_mocked`, `status`, `request_id` dan `created_at` UTC. Wajib ada unique key `(event_id, user_id)`. `request_id` menampung 32 karakter hex.
- `photoStore.put(buffer, mimeType)` memvalidasi dan menyimpan gambar ke penyimpanan privat, lalu mengembalikan ID file yang dibuat server. `photoStore.remove(key)` menghapus salinan yang batal dicatat. Saat hasil commit tidak pasti, pertahankan file dan rekonsiliasi dengan database sebelum membersihkannya.
- Middleware error umum perlu mengirim HTTP 5xx dengan JSON untuk kegagalan tak terduga. Gunakan pembatasan request dan monitoring di server, serta periksa authorization saat bukti diambil dari penyimpanan privat.

Klien mengirim `Authorization: Bearer <token>` dan `Idempotency-Key`, dengan field multipart `latitude`, `longitude`, `accuracy`, `is_mocked` dan file `photo` (JPEG/PNG/WebP sampai 2 MiB). ID kegiatan merupakan ID positif dalam format angka. Server memakai koordinat kegiatan dari database, menghitung ulang jarak, menggunakan waktu saat request diterima, dan menganggap jendela presensi terbuka pada waktu buka sampai sebelum waktu tutup.

Respons pertama `201 {"id": ..., "status": "hadir"}`. Pengiriman ulang dengan kunci yang sama dan `is_mocked=false` mengembalikan `200` dengan catatan yang sama, termasuk setelah jendela presensi tutup. Untuk peserta dan kegiatan yang sudah tercatat, kunci lain dengan `is_mocked=false` menghasilkan `409 ALREADY_ATTENDED`. Server menolak lokasi bertanda `is_mocked=true` dengan `422 MOCKED_LOCATION` saat validasi kiriman baru maupun pengiriman ulang. Keputusan ditolak menggunakan field `code`.

Flutter memakai `AttendanceApi` dengan token sesi dan `API_BASE_URL` HTTPS. Aplikasi menyambungkan repository ke detail kegiatan dari tab Anggota dan Kelola UKM. Saat koneksi putus atau hasil kiriman belum dapat dipastikan, tombol **Coba Kirim Lagi** memakai selfie, koordinat, dan `Idempotency-Key` yang sama selama halaman selfie masih terbuka. Respons `401` menampilkan aksi **Masuk Ulang**. Respons `409 ALREADY_ATTENDED` menampilkan bahwa presensi sudah tercatat.

Daniartha dapat memverifikasi catatan pada `GET /attendances/me` dan `GET /attendances/:id`. Khalifa dapat memeriksa peserta pada `GET /events/:id/attendances` sebagai Pengurus UKM. Notifikasi konfirmasi dipicu setelah aplikasi menerima respons `201` atau pemulihan kiriman `200` dengan `status: hadir`.
