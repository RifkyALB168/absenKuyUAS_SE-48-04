# Tiket kerja Daniartha Wikus Nugroho

Daniartha menangani Figma, tema dan komponen bersama, riwayat, penanganan error, skor keaktifan, dan aset listing. Persyaratan mengikuti [PRD v1.2](../PRD_absenKuy_v1.0.md). Audit dokumentasi 22 Desember 2026 memakai `main` pada `5eece34`. Kotak terbuka mencakup revisi dan verifikasi yang belum ditutup, bukan selalu berarti kode awal belum ada.

## Dampak audit pedoman

README kini memuat daftar fitur, package aktual, skenario demo, dan batas implementasi. Bukti video demo menyeluruh belum tersedia, menjadi DAN-06 bersama Rifky. Selain desain revisi tanpa email, DAN-02 perlu menghubungkan endpoint detail riwayat dan DAN-04 masih memerlukan skor yang disepakati. Konfirmasi akun Git yang dipakai, jelaskan komponen/state/error yang dibuat, dan perbarui Progress berdasarkan hasil uji sebenarnya.

## Perubahan tugas pada revisi tanpa email

Dampak langsung pada DAN-01/03/05. Desain login berubah ke username, registrasi memakai nama/username/NIM, dan verifikasi/kirim ulang email dikeluarkan dari alur pilot. Tambahkan simpan kode pemulihan, reset dengan kode pribadi, Gabung UKM dengan kode permanen, status permintaan, serta antrean persetujuan Pengurus. Kode pemulihan pribadi dan kode UKM harus memiliki label serta petunjuk yang berbeda.

**Ketergantungan** kontrak akun/pemulihan dari Affan dan permintaan keanggotaan dari Khalifa. **Serah terima utama** frame dan komponen ke Affan, Khalifa, dan Rifky. Affan/Khalifa tetap memiliki implementasi fitur masing-masing. Riwayat dan skor tetap menjadi tugas Daniartha, dengan regresi tampilan username dan hak akses. Kotak revisi tetap terbuka sampai implementasi dan pengujian revisi tersedia.

## Sudah tersedia

- Tema, UI riwayat/filter/detail, serta API riwayat/foto tersedia. `main_page.dart` memakai `HistoryRemoteDataSource`, `AttendanceDetailPage` memuat ulang detail lewat `GET /attendances/:id` (PR #58), menyegarkan token foto lewat `authTokenLoader`, menangani retensi foto/koordinat `NULL`, dan lolos verifikasi E2E terhadap `server.mjs` + MySQL lokal (23 Desember 2026). Uji perangkat Android fisik + staging HTTPS tetap dijadwalkan bersama Rifky dan Affan.
- Komponen loading, kosong, retry, akses ditolak, offline, sesi berakhir, serta pemetaan error alur tanpa email dan rate limit `429` tersedia di `core/error/` dan `core/widgets/` (`feat/DAN-03-a11y-error-audit` @ `73fe1b0`). Audit aksesibilitas dan error lintas fitur sudah diperbarui di [generalNotes.md](../generalNotes.md) (`38/38` tes `test/core/` lulus). Pemasangan dan perbaikan temuan pada layar milik Affan/Ibnu masih mengikuti tiket PIC terkait.
- Referensi desain revisi tanpa email (10 layar baru berakhiran `-v2` dan layar ganti kode pemulihan) sudah ditambahkan pada branch `feat/DAN-01-UI` di `docs/design` (basis `main` `ddc3ebe`). Gambar `docs/design` merupakan referensi desain, bukan bukti screenshot runtime.

## DAN-01 — Revisi Figma untuk alur Anggota dan Pengurus

- [ ] Finalkan Login dengan pilihan **Anggota** dan **UKM** serta username/kata sandi. Registrasi khusus Anggota meminta nama, username, NIM, dan kata sandi. Keluarkan verifikasi/kirim ulang email dari alur pilot. Cocokkan Splash, empat tab Anggota, dan tujuan Kelola UKM dengan Rifky dan Affan. *(Referensi `01-login-v2.png` dan `31-signup-v2.png` sudah sesuai; masih perlu menghapus sisa file `02`/`03` lama di `docs/design`, memperbarui `docs/design/README.md`, serta mencocokkan Splash dan tujuan Kelola UKM bersama Rifky dan Affan.)*
- [ ] Desain penyimpanan kode pemulihan setelah registrasi/akses awal, penggantian kode dari sesi aktif dengan kata sandi, Lupa Kata Sandi menggunakan username/kode pribadi, serta bantuan dukungan jika keduanya hilang. Kode pengganti dan petunjuk tidak dicampur dengan kode UKM. *(Referensi `33-simpan-kode-pemulihan-v2.png`, `29b-ganti-kode-pemulihan.png`, dan `34-lupa-kata-sandi-v2.png` sudah tersedia dan membedakan Kode Pemulihan dari Kode UKM; blok bantuan dukungan jika kata sandi dan kode pemulihan sama-sama hilang belum tampak pada `34-lupa-kata-sandi-v2.png`, dan file `04`/`05` lama masih ada di `docs/design`.)*
- [x] Finalkan keadaan tanpa UKM, input kode UKM, pratinjau nama UKM sebelum konfirmasi, dan status menunggu/disetujui/ditolak. Kelola UKM memuat kode permanen dengan Salin, daftar permintaan, data identitas, serta keputusan setuju/tolak. Tidak perlu QR, kedaluwarsa kode UKM, atau tombol generate ulang otomatis.
- [ ] Finalkan perpindahan UKM dan pembaruan halaman setelah persetujuan/pencabutan. Keluarkan frame Ajukan UKM, undangan email, dan peninjauan Admin dari rancangan pilot. Tandai frame lama sebagai arsip agar PIC tidak mengikuti alur yang sudah diganti. *(Undangan email `32`–`36` sudah dihapus dan `07-beranda-tanpa-ukm-v2.png`, `16b-error-state-revisi-v2.png`, serta `29-Profi-v2.png` sudah tersedia; masih perlu merapikan nama file `29-Profi-v2.png`/`11-Kelola-UKM-v2.png`, memastikan tombol Keluar pada Profil, menghapus sisa file email `02`–`05`, dan menandai arsip di Figma live.)*
- [x] Lengkapi keadaan sesi habis, akses ditolak, jaringan gagal, dan data kosong. Untuk presensi, cek desain saat izin ditolak, GPS mati, radius atau waktu tidak sesuai, unggah gagal, dan lokasi palsu terdeteksi.
- [x] Tinjau konsistensi riwayat, detail, rekap, status izin, data peta, dan privasi bersama pemilik fitur. Tandai versi layar pilot agar implementasi memakai referensi yang sama.

**Selesai ketika** tiap PIC dapat mengikuti frame terbaru dari Login hingga hasil presensi dan rekap, termasuk kondisi gagal dan kosong. **Bersama** [Rifky](rifky.md), [Affan](affan.md), [Ibnu](ibnu.md), dan [Khalifa](khalifa.md).

### Catatan revisi desain DAN-01 (23 Desember 2026)

Perubahan dilakukan pada branch `feat/DAN-01-UI` (basis `main` pada `ddc3ebe`, sebelum commit) untuk memperbarui referensi desain di `docs/design/` sesuai [PRD v1.2](../PRD_absenKuy_v1.0.md) alur tanpa email. Seluruh berkas di `docs/design/` adalah referensi desain, bukan screenshot runtime aplikasi berjalan.

- **Referensi desain baru yang ditambahkan (10 file):** `01-login-v2.png`, `31-signup-v2.png`, `33-simpan-kode-pemulihan-v2.png`, `34-lupa-kata-sandi-v2.png`, `07-beranda-tanpa-ukm-v2.png`, `32-gabung-ukm-kode-v2.png`, `11-Kelola-UKM-v2.png`, `29-Profi-v2.png`, `29b-ganti-kode-pemulihan.png`, dan `16b-error-state-revisi-v2.png`.
- **Referensi desain lama yang dihapus (10 file):** `01-login.png`, `07-beranda-tanpa-ukm.png`, `11-kelola-ukm.png`, `29-profil.png`, `31-signup.png`, serta seluruh alur undangan email `32-buka-undangan.png` sampai `36-undangan-ditolak.png`.
- **Cakupan yang sudah diverifikasi pada audit desain:** alur Login Anggota/UKM berbasis username, Registrasi Anggota (nama/username/NIM/kata sandi), simpan & ganti kode pemulihan pribadi dengan pembedaan tegas dari Kode UKM, Beranda tanpa UKM beserta status menunggu/disetujui/ditolak, Gabung UKM kode permanen + pratinjau nama UKM, Kelola UKM kode permanen + Salin + antrean persetujuan tanpa QR/kedaluwarsa, serta papan state error/pencabutan akses revisi tanpa email.
- **Batas, temuan terbuka, dan langkah berikutnya:**
  1. Hapus sisa 4 file alur email lama yang masih berada di `docs/design/`: `02-verifikasi-email.png`, `03-toast-verifikasi-terkirim.png`, `04-lupa-kata-sandi.png`, dan `05-toast-reset-terkirim.png`.
  2. Rapikan nama file `29-Profi-v2.png` → `29-profil-v2.png` dan `11-Kelola-UKM-v2.png` → `11-kelola-ukm-v2.png`, lalu perbarui indeks [docs/design/README.md](../design/README.md) agar tidak ada tautan putus.
  3. Tambahkan blok bantuan dukungan (ketika kata sandi dan kode pemulihan sama-sama hilang) pada `34-lupa-kata-sandi-v2.png`, pastikan tombol **Keluar dari Akun** tampil di `29-profil-v2.png`, dan hindari ikon menyerupai QR pada tombol `Coba Kode Lain` di `16b-error-state-revisi-v2.png` saat implementasi Flutter.
  4. Konfirmasi pengarsipan frame lama di Figma live serta lakukan tinjauan bersama [Rifky](rifky.md), [Affan](affan.md), [Ibnu](ibnu.md), dan [Khalifa](khalifa.md) untuk mengunci versi pilot sebelum menutup sisa kotak DAN-01.

## DAN-02 — Riwayat asli dan akses bukti (M6)

- [x] Hubungkan Flutter dengan `GET /attendances/me` serta `GET /attendances/:id` melalui sesi yang sah. Gunakan hasil server untuk daftar terbaru, filter, status, dan penyegaran setelah presensi.
- [x] Perbaiki alur `HistoryCard` menuju `AttendanceDetailPage` agar detail dimuat lewat repository berdasarkan ID. Jangan hanya mengandalkan item list yang dapat usang. Tangani loading, 403/404, jaringan gagal, dan foto yang sudah dibersihkan oleh retensi.
- [x] Tampilkan kegiatan, UKM, tanggal, status, foto, koordinat, dan jarak pada tampilan yang sesuai. Hubungkan titik peta bersama Ibnu dan status izin dari Khalifa.
- [x] Pasang modul riwayat/foto bersama Affan dan uji hak pemilik, termasuk permintaan detail atau bukti untuk rekaman akun lain. Samakan perlakuan status penolakan dengan keputusan data presensi di PRD.

**Selesai ketika** satu hasil presensi asli atau izin tampil setelah disegarkan, foto dapat dilihat pemilik, dan akses rekaman akun lain ditolak. **Menunggu** [Affan](affan.md) untuk staging HTTPS/revisi tanpa email serta [Rifky](rifky.md) untuk uji perangkat Android fisik bersama pada demo.

### Hasil verifikasi DAN-02 (23 Desember 2026)

Pengujian dilakukan pada branch `feat/DAN-02-detail-riwayat-api` pada commit `30760e6` (mencakup `c673bd1`, `7ceb731`, dan `30760e6` di atas `main` `ddc3ebe`, 23 Desember 2026).

- **Perubahan yang diverifikasi:**
  - `AttendanceDetailPage` menghapus fallback dummy `assets/images/selfie_proof.jpg`, menampilkan placeholder retensi saat foto/koordinat `NULL`, tombol **Muat Ulang** saat gambar gagal dimuat, serta fallback aman saat seluruh koordinat kosong.
  - `MainPage` selalu menyegarkan token sesi saat tab Riwayat dibuka dan meneruskan `authTokenLoader` ke `AttendanceDetailPage` agar header `Authorization` foto tidak memakai token basi.
  - `backend/src/history/route.mjs` menyembunyikan `leave_type`/`reason` lama saat status menjadi `'hadir'`, mengembalikan `photo_url: null` & `404 PHOTO_NOT_FOUND` untuk data retensi, serta menyelaraskan filter `izin` (`izin_pending`, `izin_disetujui`) dan `ditolak` (`ditolak`, `izin_ditolak`) dengan mobile dan [PRD v1.2](../PRD_absenKuy_v1.0.md) bagian 6.
- **Hasil uji otomatis dan E2E nyata:**
  - `flutter analyze lib/features/history/ test/features/history/`: **0 issue**.
  - `flutter test test/features/history/`: **31/31 lulus** (termasuk retensi `NULL`, fallback koordinat kosong, reload foto, rotasi `authTokenLoader`, dan keselarasan filter status).
  - `node --test src/history/route.test.mjs`: **7/7 lulus** (unit + integrasi harness `node:sqlite`).
  - Uji E2E lokal terhadap proses nyata `backend/server.mjs` + **MySQL lokal (`absenkuy_db`)** dengan 2 akun terisolasi (skrip uji lokal di luar repo, data & file uji dibersihkan setelah selesai): **4/4 skenario lulus** (`/health` & `/health/db` 200; presensi multipart asli → `/attendances/me`, `/:id`, `/:id/photo` 200 pemilik & 403 akun lain & 401 tanpa sesi; izin asli + perubahan ke `izin_ditolak` → filter `?status=izin` & `?status=ditolak` + bukti foto 200/403; simulasi retensi `photo_path/lat/lng/jarak_m = NULL` → `photo_url: null` & `404 PHOTO_NOT_FOUND`).
- **Batas pengujian & langkah berikutnya:** uji E2E memakai MySQL dan `server.mjs` lokal dengan akun email lama (`email_verified_at` aktif). Uji ulang pada HP Android fisik, staging HTTPS, dan pasca migrasi akun tanpa email tetap menjadi syarat serah terima demo ([DAN-06](#dan-06--bukti-demo-dan-dokumentasi-ui-sesuai-pedoman-c1c4-d7-f), [RIF-07](rifky.md)).

## DAN-03 — Penanganan error dan aksesibilitas lintas fitur (M9)

- [ ] Samakan pemetaan error API dan penggunaan komponen umum pada login, kegiatan, presensi, UKM, riwayat, dan rekap bersama PIC. Cakup loading, error kolom, offline, sesi habis, akses ditolak, data kosong, dan coba lagi. *(Komponen bersama, `ErrorMapper`, dan panduan `core/widgets/README.md` sudah siap; penerapan perbaikan pada layar Affan dan Ibnu menunggu tindak lanjut temuan di [generalNotes.md](../generalNotes.md).)*
- [x] Cakup username sudah dipakai, kode UKM salah, UKM nonaktif, permintaan masih menunggu/ditolak, dan kode pemulihan gagal/terpakai. Reset tidak membocorkan keberadaan akun. Jangan menampilkan kode UKM sebagai kode pemulihan.
- [x] Uji jaringan lambat dan putus. Pertahankan input yang masih relevan. Koordinasikan dengan PIC agar retry setelah timeout tidak menggandakan presensi atau aksi lain yang sudah tersimpan.
- [x] Uji layar kecil, teks besar, label ikon untuk pembaca layar, kontras, dan informasi status dalam teks. Catat temuan dan perubahan yang dibutuhkan tiap PIC.

**Selesai ketika** pesan menjelaskan tindakan berikutnya, pengguna dapat melanjutkan alur setelah kegagalan yang bisa dipulihkan, dan layar utama dapat dipakai pada ukuran teks yang diperbesar.

### Hasil verifikasi DAN-03 (23 Desember 2026)

Pengujian dilakukan pada branch `feat/DAN-03-a11y-error-audit` di commit `73fe1b0` (23 Desember 2026). File tes lokal di `mobile/test/core/` tetap lokal sesuai aturan repo.

- **Perubahan yang diverifikasi:**
  - `AppErrorCode` dan `ErrorMapper` kini memetakan `USERNAME_TAKEN` (auto-isi `fieldErrors['username']`), `INVALID_JOIN_CODE` (auto-isi `fieldErrors['code']` dan menegaskan bukan Kode Pemulihan), `GROUP_INACTIVE`, `JOIN_REQUEST_PENDING`, `JOIN_REQUEST_REJECTED`, `RECOVERY_FAILED` (`allowServerMessage: false` agar non-leaking dan tidak menyebut Kode UKM sebagai Kode Pemulihan), HTTP `429` (`TOO_MANY_REQUESTS`), serta alias kode sesi/akses backend (`AUTH_REQUIRED`, `SESSION_INVALID`, `ACCOUNT_INACTIVE`, `GROUP_ACCESS_DENIED`, `PENGURUS_REQUIRED`, `ATTENDANCE_FORBIDDEN`).
  - `AppErrorView` mendukung ikon/warna peringatan untuk `joinRequestPending` dan `tooManyRequests`; panduan [core/widgets/README.md](../../mobile/lib/core/widgets/README.md) diperbarui ke alur tanpa email PRD v1.2.
  - Suite `a11y_error_audit_test.dart` dimigrasikan ke `google_maps_flutter` (`FakeGoogleMapsFlutterPlatform`) dan ditambah skenario offline mempertahankan input (`PrivacyDeletionPage`) serta uji `320×568` @ `1.8x` untuk kode error baru.
- **Hasil uji:**
  - `flutter analyze lib/core/ test/core/`: **0 issue**.
  - `flutter test -r expanded test/core/`: **38/38 lulus** (seluruh layar milik Daniartha dan `EventDetailPage` pasca PR #64 Google Maps kini 0 overflow).
- **Batas & tindak lanjut lintas PIC:** temuan pada `LoginPage` (overflow 64px, 1 tooltip), `RegisterPage` (2 tooltip), `BerandaEventsSection` (overflow 461px), kontras chip `EventCard`, dan penerapan kode error baru saat implementasi AFF-03/04 serta KHA-02 tercatat di [generalNotes.md](../generalNotes.md) untuk ditutup bersama PIC terkait.

## DAN-04 — Skor keaktifan (S3)

- [ ] Sepakati dengan Ibnu dan Khalifa definisi peserta yang berhak, periode, pembilang, penyebut, dan perlakuan izin. Gunakan sumber status dan populasi yang sama dengan rekap. *(Spesifikasi S3 sudah dituangkan di [backend/src/history/README.md](../../backend/src/history/README.md) memakai `isParticipant` dari `recap.mjs` dengan `izin_disetujui` dikecualikan dari penyebut; tinggal konfirmasi akhir dari Ibnu dan Khalifa.)*
- [x] Sambungkan ringkasan skor di Beranda ke data asli. Tampilkan keadaan kosong bila belum ada kegiatan yang dapat dihitung.
- [x] Bandingkan skor dengan rekap dan status kegiatan menggunakan data uji yang sama.

**Selesai ketika** skor mengikuti aturan yang disepakati dan dapat diverifikasi dari rekap. Jadwalkan setelah rekap berfungsi sesuai prioritas PRD. **Menunggu** konfirmasi definisi akhir dari [Khalifa](khalifa.md) dan [Ibnu](ibnu.md).

### Hasil verifikasi DAN-04 (23 Desember 2026)

Pengujian dilakukan pada branch `feat/DAN-04-skor-keaktifan` di commit `7494424` (mencakup `17ae2ea`, `f282d84`, dan `7494424`, 23 Desember 2026).

- **Perubahan yang diverifikasi:**
  - `GET /attendances/me/score` (`backend/src/history/route.mjs`, dokumentasi kontrak di `backend/src/history/README.md`) memakai `isParticipant` langsung dari `backend/src/recap/recap.mjs`, mengecualikan kegiatan `draft`/`cancelled` dan kegiatan yang masih buka tanpa catatan, mengecualikan `izin_disetujui` dari penyebut efektif (`counted_events`), mengembalikan `score_percent: null` saat kosong, dan menolak `403 FORBIDDEN` untuk `group_id` UKM lain.
  - `ActivityScoreCard` (`mobile/lib/features/history/presentation/widgets/activity_score_card.dart`) terpasang di Beranda (`MyGroupsPage` mengikuti UKM aktif dari `GroupsCubit`), menampilkan skor, rincian hadir/penyebut, keadaan kosong, serta error/retry/401; `HistoryCubit` & `SemesterOverviewCard` disinkronkan memakai `getMyScore()`.
- **Hasil uji otomatis dan E2E nyata:**
  - `node --test src/history/route.test.mjs`: **9/9 lulus** (termasuk cross-check `GET /attendances/me/score` terhadap `loadRecap()` M7 dan kasus anggota dicabut `left_at`).
  - `flutter analyze` & `flutter test test/features/history/`: **0 issue** dan **35/35 lulus** (termasuk `ActivityScoreCard` skor terisi, kosong, serta offline+retry di `320×568` @ `1.8x`).
  - Uji E2E lokal terhadap proses nyata `backend/server.mjs` + **MySQL lokal (`absenkuy_db`)** (skrip uji lokal di luar repo, data uji dibersihkan setelah selesai): **4/4 skenario lulus** (`/health/db` 200; perbandingan `GET /attendances/me/score` vs agregasi `GET /events/:id/attendances` M7 pada kegiatan hadir, izin disetujui, izin ditolak, tidak hadir, batal, dan masih buka → cocok 100% (`33.3%`, 1/3); anggota baru tanpa kegiatan terhitung → `score_percent: null`; akses `group_id` UKM lain → `403 FORBIDDEN`).
- **Batas pengujian & langkah berikutnya:** menunggu konfirmasi eksplisit dari [Ibnu](ibnu.md) dan [Khalifa](khalifa.md) atas aturan pengecualian `izin_disetujui` pada penyebut serta uji ulang pada perangkat Android fisik/staging HTTPS.

## DAN-05 — Privasi di Profil dan materi Google Play

- [ ] Finalkan layar privasi dan aksi penghapusan akun di Profil, lalu hubungkan aksi dengan proses Affan. Uji jalur aplikasi dan web publik. Sepakati isi pemberitahuan retensi bersama Affan dan Rifky.
- [ ] Perbarui Profil, petunjuk dukungan, kebijakan privasi, Data safety, dan screenshot agar sesuai penggunaan username/NIM serta pemulihan tanpa pengiriman email. Tinjau data aktual bersama Affan, termasuk data email lama yang sementara dipertahankan untuk migrasi.
- [ ] Siapkan deskripsi, ikon, dan screenshot Anggota serta UKM dengan akun dan data demo. Gunakan aset yang tidak memuat foto, token, atau lokasi pribadi.
- [ ] Siapkan materi rating konten, deklarasi iklan, sasaran pengguna, kebijakan privasi publik, dan Data safety bersama pemilik Play Console. Verifikasi informasi pengumpulan data dengan Affan dan PIC fitur.

**Selesai ketika** materi listing siap dipakai tim rilis, informasi privasi sesuai implementasi, dan permintaan penghapusan dapat dikirim dari Profil. **Bersama** [Affan](affan.md) dan [Rifky](rifky.md).

## DAN-06 — Bukti demo dan dokumentasi UI sesuai pedoman (C.1/C.4, D.7, F)

- [ ] Bersama Rifky, siapkan rekaman demonstrasi aplikasi berjalan yang mencakup navigasi, server/MySQL, file, kamera, peta, notifikasi, serta satu penanganan error. Gunakan data contoh, tampilkan acuan commit, dan jangan merekam kredensial/token pribadi.
- [ ] Lampirkan tautan video yang dapat diakses dosen pada bagian Demo README setelah tersedia, lalu uji aksesnya. Rekaman mentah dan file tes baru tetap lokal. Gambar `docs/design` tetap diberi label referensi desain, bukan screenshot runtime.
- [ ] Periksa UI pada layar kecil, teks besar, input tidak valid, offline, data kosong, serta sesi/akses berakhir. Bedakan hasil yang benar-benar diuji dari rencana, dan serahkan temuan kepada PIC.
- [ ] Cocokkan daftar package dengan kode yang dipakai untuk tema, riwayat, komponen error, dan state management. Dokumentasikan kegunaan bila ada perubahan dependency. Jangan mencantumkan provider peta atau frame lama sebagai implementasi terbaru.
- [ ] Perbarui Progress PRD dengan status DAN-01/02/03/04, kendala, bukti dan langkah berikutnya. Siapkan penjelasan teknis kontribusi sendiri untuk sesi wawancara.

**Selesai ketika** tautan demo dapat dibuka dosen, materi sesuai build yang diperagakan, kasus error utama dicatat, dan dokumen tidak mengklaim fitur target sudah selesai. **Menunggu** AFF-08 untuk server/akun, KHA-07 untuk notifikasi/CSV, RIF-07 untuk perangkat/urutan demo, dan IBN-04 untuk penyelesaian peta.
