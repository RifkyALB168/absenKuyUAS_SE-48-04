# Tiket kerja Khalifa Fattan Ahmad

Khalifa menangani keanggotaan UKM, rekap, notifikasi lokal, dan izin. Persyaratan mengikuti [PRD v1.2](../PRD_absenKuy_v1.0.md). Audit dokumentasi 22 Desember 2026 memakai `main` pada `5eece34`. Kotak terbuka mencakup revisi dan penerimaan yang belum ditutup, bukan selalu berarti implementasi awal belum ada.

## Dampak audit pedoman

Prioritas Khalifa adalah KHA-02 untuk mengganti undangan email dan KHA-07 untuk membuktikan notifikasi, pengelolaan file CSV, serta konsistensi rekap pada demo. Fitur lama sudah tersedia, tetapi belum seluruh penerimaannya dibuktikan pada lingkungan server/perangkat yang sama. Konfirmasi akun Git/alias yang dipakai, jelaskan kontribusi nyata dan package notifikasi/file, serta serahkan status terbaru ke Progress PRD.

## Perubahan tugas pada revisi tanpa email

Dampak langsung dan besar pada KHA-01/02, dengan regresi KHA-03/04/06. KHA-02 menggantikan undangan email dengan satu kode acak permanen per UKM dan persetujuan Pengurus. Kode bisa dipakai banyak akun, tidak kedaluwarsa, dan tetap sama setelah aplikasi/server dimulai ulang. QR, tautan undangan, dan pergantian kode otomatis tidak masuk cakupan revisi.

**Ketergantungan** Affan menyediakan akun username, migrasi, middleware, dan staging. Daniartha menyediakan desain gabung/permintaan. **Serah terima utama** status permintaan dan perubahan keanggotaan ke Rifky, serta kontrak akses peserta ke Ibnu dan Daniartha. Rekap, izin, dan notifikasi lokal tetap menjadi tugas Khalifa. Kotak revisi tetap terbuka sampai implementasi dan pengujian revisi tersedia.

## Sudah tersedia

- API/UI daftar UKM, anggota, pencabutan akses, undangan email, rekap/CSV, pengajuan/keputusan izin, serta penjadwal notifikasi tersedia pada acuan audit. Rute dipasang pada backend. Kode UKM permanen dan persetujuan permintaan belum tersedia, sehingga tetap menjadi pekerjaan revisi KHA-02.

## KHA-01 — Kelola UKM dan keanggotaan (M2)

- [ ] Implementasikan `GET /groups`, `GET /groups/:id/members`, dan perubahan status keanggotaan yang diizinkan. Gunakan data UKM yang disiapkan manual oleh tim internal serta middleware Affan.
- [ ] Bangun **Kelola UKM** untuk Pengurus, kode UKM dengan aksi Salin, antrean permintaan bergabung, daftar anggota, aksi pencabutan akses, dan pintasan kegiatan, izin, serta rekap. Serahkan halaman utama Kelola UKM ke Rifky untuk jalur login UKM.
- [ ] Tampilkan daftar UKM yang diikuti, keadaan tanpa UKM, dan perpindahan konteks UKM dari Beranda atau Profil. Perbarui tampilan ketika daftar keanggotaan berubah.
- [ ] Uji satu akun bergabung ke dua UKM. Uji pencabutan anggota, penyegaran sesi, dan penolakan aksi Pengurus terhadap UKM lain.

**Selesai ketika** Pengurus yang disiapkan Affan mengelola hanya UKM yang ditetapkan dan anggota melihat keanggotaan aktual dari server. **Menunggu** [Affan](affan.md) untuk skema, data UKM, dan otorisasi. **Bersama** [Rifky](rifky.md) dan [Daniartha](daniartha.md) untuk navigasi serta desain.

## KHA-02 — Kode UKM permanen dan persetujuan bergabung (M2)

- [x] Buat satu kode acak unik per UKM melalui generator acak aman dan batas unik database. Tangani tabrakan saat pembuatan. Simpan kode permanen tanpa kedaluwarsa/pemakaian sekali. Backfill UKM lama satu kali dan jangan mengganti kode yang sudah ada saat seed/migrasi/prosedur dijalankan ulang.
- [x] Implementasikan `GET /groups/:id/join-code` bagi Pengurus UKM terkait. Sediakan tampilan dan Salin. Jangan menghasilkan ulang kode saat halaman dibuka atau kode disalin. Tidak ada ketergantungan SMTP.
- [x] Implementasikan lookup kode dengan login melalui `POST /groups/lookup-code`, tampilkan nama UKM, lalu minta konfirmasi sebelum `POST /group-join-requests`. Sediakan `GET /me/group-join-requests` untuk status sendiri. Jangan membocorkan anggota atau informasi privat saat lookup.
- [x] Simpan satu permintaan per pasangan pengguna/UKM dengan status pending/approved/rejected. Pengiriman ulang saat pending atau sudah aktif tidak membuat duplikat. Pengajuan ulang setelah penolakan memakai permintaan yang sama dan tetap memerlukan persetujuan. Akses dicabut tidak dapat pulih hanya dengan mengetahui kode.
- [x] Implementasikan `GET /groups/:id/join-requests` dan keputusan melalui `PATCH /groups/:id/join-requests/:requestId`. Hanya Pengurus UKM terkait yang dapat meninjau nama/username/NIM, menyetujui, atau menolak. Persetujuan secara atomik mengaktifkan satu keanggotaan Anggota tanpa memberi hak Pengurus. Tolak keputusan lintas UKM.
- [x] Tampilkan status menunggu, disetujui, dan ditolak. Perbarui daftar UKM dan akses setelah persetujuan. Batasi pencarian kode/pengajuan, tolak UKM nonaktif dan akun ditangguhkan, dan bedakan error kode salah dari kegagalan jaringan.
- [ ] Nonaktifkan undangan email lama yang masih menunggu dan berikan petunjuk memakai kode. Pertahankan keanggotaan aktif, riwayat, izin, serta peran yang sudah ada. Koordinasikan migrasi dengan Affan.

**Status 25 Desember 2026** (tergabung di `main` lewat PR #77, `40dead7`):

- Backend: migrasi `010_group_join_codes_and_requests.sql`, `src/groups/join-code.mjs`, `src/groups/join-requests.mjs`, skrip `npm run backfill:join-code`, provisioning mencetak Kode UKM, dan `src/invitations/retired.mjs` yang menjawab endpoint undangan lama dengan `410 INVITATIONS_REPLACED`. Kontrak lengkap di `backend/src/groups/README.md`.
- Mobile: halaman Gabung UKM (kode → nama UKM → konfirmasi), status permintaan di Beranda, kartu Kode UKM dengan Salin di Kelola UKM, dan halaman Permintaan Bergabung (Setujui/Tolak). UI undangan email dihapus.
- Uji: `npm test` 130 tes, 125 lulus, 5 skip khusus MySQL, 0 gagal (30 tes KHA-02 baru). `flutter test` lokal 52/52 lulus, termasuk alur gabung, kode salah vs. jaringan, Salin tanpa kode baru, setujui/tolak, dan layar kecil teks 2×.
- Perbaikan lanjutan: penghapusan akun kini juga menghapus `group_join_requests` milik akun dan mengosongkan `decided_by` (`backend/src/privacy/deletion.service.mjs`).

**Pembaruan 2 Januari 2027** (berdasarkan `main` pada `dedb148`):

- Affan menangani keputusan serentak pada MySQL (`09bcf8a`) dan mencatat 182 tes backend pada MySQL tanpa gagal/skip. Identitas pemohon dan anggota sudah memakai username/NIM, tidak lagi email (`e7f5b14`, `97757d9`).
- Aturan akun terpisah dari Rifky (PR #82, `bfb40bb`): akun Pengurus, termasuk yang aksesnya sudah nonaktif, ditolak saat lookup/pengajuan kode (`403 ANGGOTA_REQUIRED`) dan tidak dapat disetujui sebagai peserta (`409 ANGGOTA_REQUIRED`). Dua tes KHA-02 yang masih memakai aturan lama disesuaikan dan dua tes baru ditambahkan.
- Harness SQLite kini memuat kolom `events.ends_at` dari migrasi `015`, sehingga lima tes kegiatan yang gagal di `main` lulus kembali.
- Uji lokal: `npm test` 186 tes, 176 lulus, 10 skip khusus MySQL, 0 gagal. `flutter test` lokal lulus semua setelah data uji disesuaikan ke username/NIM dan label baru Kelola UKM.
- Belum: konfirmasi bersama Affan bahwa migrasi `010` (pencabutan undangan pending) dan backfill Kode UKM sudah berjalan di server `api.absenkuy.site`. Kotak terakhir di atas tetap terbuka sampai konfirmasi itu ada.

**Selesai ketika** dua akun memakai kode yang sama pada waktu berbeda dan memperoleh permintaan terpisah. Kode tetap sama setelah restart. Pending/rejected tidak dapat membaca kegiatan atau presensi. Persetujuan berulang/bersamaan menghasilkan satu keanggotaan, dan UKM nonaktif/kode salah/akses lintas UKM ditolak. **Menunggu** [Affan](affan.md) untuk migrasi, akun, middleware, dan staging. **Bersama** Rifky dan Ibnu untuk penyegaran konteks serta pengujian akses.

## KHA-03 — Rekap, audit lokasi, dan export CSV (M7, M5)

- [ ] Implementasikan `GET /events/:id/attendances` dan layar rekap Pengurus. Tampilkan daftar peserta per status, jumlah, bukti yang diperbolehkan, serta data titik lokasi untuk peta yang dikerjakan Ibnu.
- [ ] Sepakati bersama Ibnu dan Daniartha populasi peserta per kegiatan dan perlakuan izin agar hasil rekap, CSV, dan skor memakai definisi yang sama.
- [ ] Buat ekspor CSV dengan nama file serta aksi membuka atau membagikannya. Uji bahwa jumlah per status, peserta, dan kegiatan yang dipilih sesuai dengan tampilan.
- [ ] Uji penolakan akses rekap, foto, dan titik presensi UKM lain bersama Affan dan Ibnu.

**Selesai ketika** presensi asli muncul pada rekap kegiatan, data peta sesuai rekaman, CSV cocok dengan layar, dan akses lintas UKM ditolak. **Menunggu** [Ibnu](ibnu.md) untuk data kegiatan, [Rifky](rifky.md) untuk hasil submit, dan [Affan](affan.md) untuk akses bukti privat.

## KHA-04 — Pengingat kegiatan dan notifikasi presensi (M8)

- [ ] Jadwalkan pengingat lokal sebelum kegiatan dari jadwal server. Sesuaikan atau batalkan pengingat setelah jadwal berubah, kegiatan dibatalkan, atau akses ke UKM dicabut.
- [ ] Picu notifikasi konfirmasi hanya setelah server menyatakan presensi berhasil. Pastikan alur tetap dapat diselesaikan saat izin notifikasi ditolak.
- [ ] Jadwalkan kegiatan UKM hanya untuk anggota yang sudah disetujui. Status pending/rejected tidak membuat pengingat UKM. Sinkronkan setelah persetujuan dan bersihkan saat akses dicabut atau sesi ditolak setelah reset kata sandi.
- [ ] Uji waktu pengingat, sinkronisasi perubahan, pembatalan, dan konfirmasi di HP Android fisik.

**Selesai ketika** notifikasi mengikuti jadwal terkini, pengingat yang batal tidak muncul, dan konfirmasi hanya mengikuti hasil presensi sah. **Menunggu** [Ibnu](ibnu.md) untuk jadwal/status kegiatan dan [Rifky](rifky.md) untuk hasil presensi.

## KHA-05 — Pengajuan izin dan sakit (S1)

- [ ] Hubungkan form izin dan sakit ke `POST /events/:id/leaves`, termasuk alasan, lampiran bukti, dan status awal menunggu. Cocokkan skema `leave_requests` dan penyimpanan bukti privat dengan Affan.
- [ ] Buat antrean peninjauan Pengurus UKM dan keputusan setuju/tolak melalui `PATCH /leaves/:id`. Lindungi data dan file sesuai keanggotaan serta hak Pengurus.
- [ ] Tampilkan status menunggu, disetujui, dan ditolak di rekap serta riwayat bersama Daniartha. Sepakati dampak status izin pada CSV dan skor.

**Selesai ketika** Anggota mengirim izin dengan bukti, Pengurus UKM yang berhak memutuskan, dan perubahan status terlihat pada Riwayat serta rekap. Jadwalkan setelah alur inti terintegrasi sesuai PRD.

## KHA-06 — Verifikasi alur Pengurus untuk pilot

- [ ] Dengan akun dan data demo dari Affan, uji login UKM berbasis username, salin kode permanen, permintaan dua anggota, setuju/tolak, buat kegiatan, tinjau izin jika masuk cakupan, periksa rekap dan CSV, serta uji pengingat. Gunakan dua UKM untuk memeriksa batas akses dan jalankan tanpa SMTP.
- [ ] Bersama Rifky, jalankan skenario reviewer dari luar kampus dan catat langkah serta bukti hasil untuk tim rilis.

**Selesai ketika** Pengurus dapat mengikuti skenario demo dari awal sampai rekap dan hasil uji dapat digunakan saat review rilis. **Bersama** [Rifky](rifky.md) dan [Affan](affan.md).

## KHA-07 — Bukti notifikasi, file CSV, dan rekap demo (D.4/D.9, F)

- [ ] Demonstrasikan notifikasi yang benar-benar tampil pada Android. Uji pengingat, konfirmasi setelah presensi sah, penolakan izin, jadwal diubah/dibatalkan, akses dicabut, dan logout. Catat perangkat, tanggal, commit, serta batas alarm yang tidak tepat waktu.
- [ ] Buat satu presensi melalui API/MySQL bersama Rifky. Cocokkan peserta/status di rekap, riwayat Daniartha, dan CSV. Buktikan file CSV lokal dapat dibagikan, lalu salinan sementara dibersihkan.
- [ ] Uji foto dan titik hanya tersedia bagi Pengurus UKM yang berhak. Tinjau data email pada rekap/CSV dan ganti dengan identitas username/NIM yang disepakati setelah migrasi Affan, tanpa merusak referensi peserta.
- [ ] Siapkan data demo agar pengingat dapat ditunjukkan dalam waktu presentasi. Jangan menampilkan notifikasi buatan sebagai bukti keberhasilan presensi server. Bedakan demonstrasi penjadwal lokal dari pengujian alur server.
- [ ] Serahkan ringkasan hasil dan urutan layar ke Daniartha/Rifky untuk DAN-06/RIF-07, lalu perbarui Progress PRD. File tes baru dan rekaman mentah tetap lokal.

**Selesai ketika** demo menunjukkan notifikasi nyata, satu catatan server yang konsisten pada layar/file, serta penolakan akses lintas UKM. **Menunggu** AFF-08 untuk server/akun demo dan RIF-04 untuk hasil presensi. Penerimaan revisi tanpa email juga memerlukan KHA-02.
