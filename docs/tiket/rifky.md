# Tiket kerja Rifky Albuchori

Rifky menangani kerangka Flutter, navigasi, presensi, deteksi lokasi palsu, dan koordinasi build Android. Persyaratan mengikuti [PRD v1.2](../PRD_absenKuy_v1.0.md). Audit dokumentasi 22 Desember 2026 memakai `main` pada `5eece34`. Hasil pengujian logout RIF-01 memakai kode `main` pada `5dce480` sebelum revisi tanpa email; pengujian migrasi sesi berikutnya memakai basis `7d41c35` beserta perbaikan pembersihan sesi. Kotak terbuka mencakup revisi dan penerimaan yang tersisa. [Commit pengujian logout](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/commit/5dce480)

## Dampak audit pedoman

RIF-07 menambahkan koordinasi dokumentasi, bukti demo, dan pengumpulan kelas. Revisi PRD/README dan tiket dikerjakan pada perubahan dokumentasi ini. Demo menyeluruh, kalender pengumpulan, validasi judul, dan kesesuaian provider peta tetap terbuka. RIF-01–06 mempertahankan cakupannya. Build/Play Console merupakan target rilis tambahan, sementara demo kelas dapat memakai API dan MySQL pada laptop yang dapat dijangkau HP.

## Perubahan tugas pada revisi tanpa email

Dampak langsung pada RIF-01, dengan regresi RIF-02/04/05/06. Splash dan pengarah sesi tidak lagi memakai gerbang Verifikasi Email. Anggota tanpa UKM atau dengan permintaan pending tetap dapat login, tetapi belum memiliki akses kegiatan UKM tersebut. Hasil sembilan tes sesi sebelumnya dipertahankan sebagai bukti lama dan perlu dilengkapi tes kontrak baru.

- [ ] Sesuaikan pengarah sesi dengan username, status akun, dan keanggotaan aktif dari Affan. Hubungkan tujuan tanpa UKM, Gabung UKM, serta status permintaan milik Khalifa. Jangan menghitung pending/rejected sebagai akses aktif.
- [ ] Segarkan konteks setelah Pengurus menyetujui atau mencabut akses, termasuk daftar kegiatan dan pengingat. Uji pula akun lama sesudah migrasi tanpa kehilangan ID/riwayat.
- [ ] Uji kode pemulihan bersama Affan dari sisi sesi. Setelah reset, token lama ditolak, metadata/token lokal serta pengingat dibersihkan saat penolakan diterima, dan buka ulang menuju Login. Penolakan jaringan tetap dibedakan dari sesi tidak sah.
- [ ] Ulangi alur kegiatan → GPS → selfie → submit → riwayat/rekap setelah anggota disetujui. Pending/rejected tidak boleh presensi lewat ID langsung. Build lokal harus berjalan tanpa konfigurasi SMTP.

Kontrak akun tanpa email, kode UKM, dan permintaan bergabung sudah tersedia di `main` melalui PR #79 dan #77. API HTTPS dan akun demo Anggota/Pengurus sudah digunakan untuk pengujian sesi. Skenario perubahan keanggotaan dan reset kata sandi masih perlu diuji bersama Affan dan Khalifa pada tahap penerimaan.

### Status implementasi dan integrasi

| Tiket | Implementasi yang tersedia | Sisa penerimaan atau koordinasi |
| --- | --- | --- |
| RIF-01 | Splash dan login memakai pengarah sesi bersama. Akun tanpa keanggotaan aktif dapat melihat status permintaan dan bergabung lewat kode. Penyegaran saat aplikasi kembali aktif memperbarui permintaan, daftar UKM, serta konteks kegiatan dan pengingat. Pengurus yang kehilangan seluruh hak kelola bisa masuk ulang. | Migrasi penyimpanan ke SQLite versi 4, navigasi tiga akun demo, pemulihan, dan logout sudah diuji terhadap API asli pada emulator. Sisa uji mencakup pembaruan APK lama di HP, perubahan keanggotaan, akun ditangguhkan, offline, dan pencabutan sesi lewat reset. |
| RIF-02 / RIF-03 | Kegiatan API memakai koordinat, radius, dan jadwal presensi. Ada pemeriksaan izin/GPS sebelum selfie serta tampilan akurasi, jarak, dan penolakan. Alur kamera sudah tersedia. | Ulangi alur di HP saat Location Accuracy ditolak dan perangkat mendapat koordinat. |
| RIF-04 / RIF-05 | Submit multipart melalui HTTPS, validasi lokasi di klien/server, penyimpanan bukti, dan percobaan ulang dengan ID yang sama tersedia. Detail Kegiatan menampilkan status tercatat ketika server mengonfirmasi hasil. Sesi yang ditolak saat kirim dibersihkan. | Buktikan satu catatan MySQL saat retry, kecocokan riwayat/rekap, dan penolakan lokasi palsu pada perangkat. |
| RIF-06 / RIF-07 | Signing rilis dan panduan build/demo tersedia. | Sepakati pemilik Play Console, application ID, upload key resmi, data reviewer, jadwal dan pembagian demo. Pengujian rilis, perangkat ARM64 16 KB, dan performa dijadwalkan pada tahap akhir. |

## Sudah tersedia

- Kerangka proyek, Splash dengan logo, dan BottomNav Beranda, Kegiatan, Riwayat, Profil sudah di-merge. Beranda menampilkan kegiatan UKM aktif dan Profil menyediakan aksi akun. [PR #2](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/2) · [PR #3](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/3) · [PR #52](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/52)
- Detail kegiatan memakai data API dan memiliki tombol **Hadir**. Pemeriksaan lokasi, waktu, radius, dan `isMocked`, alur selfie, klien HTTP, modul submit, dan logika permintaan ulang sudah terintegrasi. [PR #33](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/33) · [PR #34](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/34) · [PR #36](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/36)

## RIF-01 — Navigasi berdasarkan akun dan sesi (M1, S4)

- [ ] Pakai hasil `login` dan `/auth/me` dari Affan untuk menentukan halaman awal Anggota atau UKM. Hubungkan Splash dan login ke pengarah halaman yang sama.
- [ ] Arahkan Anggota aktif ke empat tab dan Pengurus yang memilih UKM ke Kelola UKM. Tampilkan akses berdasarkan keanggotaan aktif dari server. Hubungkan navigasi Beranda dan Profil dengan halaman UKM, sesi, dan riwayat milik PIC terkait. Anggota tanpa UKM/pending mendapat aksi Gabung UKM atau status permintaan, tanpa akses kegiatan UKM.
- [ ] Lepaskan tujuan Verifikasi Email dari alur pilot. Bedakan kondisi sesi habis atau dicabut, akun ditangguhkan, dan validasi gagal karena jaringan. Sediakan **Coba Lagi** saat koneksi gagal. Uji pembersihan sesi/pengingat setelah token ditolak akibat reset kata sandi.

**Selesai ketika** login dan buka ulang aplikasi memberi tujuan yang benar bagi Anggota dan Pengurus, termasuk setelah sesi habis atau akses UKM dicabut. Kontrak sesi dan Kelola UKM sudah terintegrasi. Verifikasi dengan API staging dikoordinasikan bersama Affan dan Khalifa. [PR #42](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/42)

### Hasil tes logout dan pemulihan sesi RIF-01

Sembilan tes integrasi lulus pada emulator Android 17 x86_64 dengan page size 16.384 byte. Pengujian memakai halaman Kelola UKM, SQLite, penyimpanan token aman, serta penjadwal notifikasi Android yang sebenarnya. Respons API autentikasi disimulasikan secara lokal.

- [x] Sesi Pengurus yang masih sah dipulihkan ke Kelola UKM. Metadata tersimpan di SQLite dan token dibaca dari penyimpanan aman. Kolom token SQLite tetap kosong.
- [x] Tombol **Keluar dari akun** diuji sembilan percobaan, masing-masing tiga untuk respons sukses, koneksi putus, dan server 503. Setiap percobaan menekan tombol dua kali dan menghasilkan satu permintaan logout.
- [x] Sesudah logout, tabel sesi kosong, token aman terhapus, dan daftar pengingat Android kosong. Tampilan kembali ke Login.
- [x] Buka ulang dari konteks sesi baru setelah setiap percobaan logout kembali ke Login.
- [x] Proses APK uji dihentikan melalui force-stop, kemudian dijalankan lagi. Penanda dalam database membuktikan pengujian memakai penyimpanan yang sama. Splash menuju Login dan sesi, token, serta pengingat tetap kosong.
- [x] Sesi kedaluwarsa, sesi yang ditolak dengan 401, dan akun nonaktif yang ditolak dengan 403 dibersihkan beserta pengingatnya. Aksi **Masuk Ulang** membuka Login.
- [x] Gangguan jaringan saat pemulihan mempertahankan sesi dan pengingat. Aksi **Coba Lagi** berhasil membuka Kelola UKM setelah respons profil pulih.
- [ ] Ulangi logout dan pencabutan sesi pada staging HTTPS. Pastikan token yang dicabut ditolak pada permintaan API berikutnya.
- [ ] Uji perubahan keanggotaan Pengurus dari server dan pastikan akses terbaru terlihat setelah sesi diperiksa kembali.

APK pengujian menggunakan package terpisah dan data fiktif. File tes serta log disimpan lokal pada worktree `.worktrees/rif01-session-test/mobile/`, di folder `integration_test/` dan `.dart_tool/`. Pengujian ini belum membuktikan pencabutan token pada server staging.

### Hasil uji migrasi penyimpanan sesi RIF-01

Pengujian 25 Desember 2026 menggunakan emulator Android 17 x86_64 dengan page size 16.384 byte dan package uji terpisah. Sembilan skenario lulus dalam 27 tahap: penyiapan sesi lama, migrasi/pemulihan, lalu buka ulang. Setiap tahap memakai PID Android berbeda. Penanda dalam database membuktikan data yang sama bertahan antar proses.

SQLite, penyimpanan token aman melalui `SecureTokenStore`, dan pengingat Android memakai implementasi native sebenarnya. Respons `/auth/me`, gangguan jaringan, serta kegagalan penulisan token disimulasikan. Fixture skema versi 1 dan 2 mengikuti `database_helper.dart` pada commit `811c6f2` dan `d8d7185`.

- [x] Dua skenario token lama pada SQLite versi 1 dan 2 berhasil dimigrasikan ke skema versi 3. Token dapat dibaca dari penyimpanan aman; kolom token SQLite kosong. ID pengguna, waktu pembuatan sesi, serta pilihan Anggota/UKM tetap sesuai dan sesi sah berhasil dipulihkan setelah buka ulang.
- [x] Dua skenario sesi dengan token yang sudah tersimpan aman, pada skema versi 2 dan 3, tetap dapat dipulihkan setelah buka ulang. Pengingat aktif tetap tersedia.
- [x] Dua skenario gagal menulis token, sebelum penulisan dan setelah token sempat tersimpan aman, membersihkan metadata SQLite, token aman, serta pengingat. Buka ulang tetap menghasilkan keadaan tanpa sesi.
- [x] Sesi kedaluwarsa dibersihkan beserta token dan pengingat; buka ulang tetap tanpa sesi.
- [x] Gangguan jaringan mempertahankan sesi dan pengingat setelah migrasi. Buka ulang dengan respons profil yang pulih berhasil mengembalikan sesi sah.
- [x] Database tanpa sesi dapat ditingkatkan dan dibuka ulang tanpa membuat sesi atau pengingat baru.
- [x] `flutter analyze --no-pub --no-fatal-infos lib` selesai tanpa error atau warning. Terdapat 60 catatan informasional pada kode proyek yang sudah ada.

Pengujian awal menemukan pengingat tertinggal ketika migrasi token gagal. Jalur kegagalan kini memakai pembersihan yang sama dengan logout, termasuk menghapus token yang sempat tertulis. Pembersihan saat migrasi memakai koneksi database yang sedang dibuka agar tidak membuka ulang koneksi dari `onUpgrade`.

File tes, konfigurasi khusus uji, APK, dan log tetap lokal pada `.worktrees/rif01-migration/mobile/`, terutama `integration_test/` dan `.dart_tool/`. Cakupan ini memakai fixture skema historis; pembaruan langsung dari APK produksi lama ke APK produksi terbaru belum diuji. Staging HTTPS, pencabutan token di server, serta migrasi akun/keanggotaan untuk revisi tanpa email tetap menunggu Affan dan Khalifa sesuai kontrak masing-masing.

## RIF-02 — Detail kegiatan dan pemeriksaan GPS (M4.1, M4.2, M4.3)

- [ ] Hubungkan **Hadir** ke ID dan data kegiatan asli dari Ibnu. Gunakan koordinat, radius dalam meter, dan jendela presensi UTC dari server.
- [ ] Verifikasi izin lokasi dan status GPS dari alur normal. Tampilkan tindakan saat izin ditolak atau GPS mati. Pastikan kamera baru terbuka setelah pemeriksaan awal lulus.
- [ ] Tampilkan akurasi GPS dan jarak Haversine dalam meter. Bedakan pesan di luar radius dengan di luar waktu, lengkap dengan jarak/radius atau jadwal yang berlaku. Cocokkan pesan klien dengan keputusan server.

**Selesai ketika** anggota membuka kegiatan asli dari daftar dan mendapat hasil yang tepat saat GPS mati, izin ditolak, berada di luar radius, atau jendela belum buka/sudah tutup. API dan data uji kegiatan dari Ibnu sudah tersedia. Alur sampai selfie pada HP setelah Location Accuracy ditolak masih perlu diverifikasi saat perangkat mendapat koordinat yang valid. [PR #38](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/38) · [PR #54](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/54)

## RIF-03 — Verifikasi alur selfie pada HP fisik (M4.4)

- [x] Uji preferensi kamera depan, pengambilan foto, pratinjau, foto ulang, dan syarat selfie sebelum Kirim aktif. Uji pesan penolakan izin dengan simulasi di APK uji pada HP fisik.
- [x] Verifikasi parameter kompresi kualitas 60 pada uji konfigurasi kamera dan ukuran aktual 359 × 480 piksel pada HP. Verifikasi file dibersihkan saat foto diganti, kamera dibatalkan, halaman ditutup, atau pengiriman berhasil dalam simulasi.
- [x] Verifikasi percobaan ulang memakai foto dan ID permintaan yang sama setelah timeout simulasi.

**Selesai ketika** alur yang sudah tersedia di `main` lulus uji pada HP Android fisik, termasuk penolakan izin dan ambil ulang.

**Hasil uji pada Samsung SM-F946B** Kamera dan pratinjau fisik lulus. Samsung Camera membuka kamera belakang pada perangkat uji meski aplikasi meminta kamera depan. Pengguna dapat beralih manual, lalu mengambil selfie. Tambahan petunjuk di pratinjau membantu pengguna memilih kamera depan. File JPEG kosong dari pembatalan kini dibersihkan. Pengujian kirim ulang memakai simulasi lokal di perangkat. Suite presensi lulus 24 tes.

## RIF-04 — Submit presensi asli dan pencegahan duplikat (M4.5, M4.6)

- [ ] Pasang repository presensi ke jalur asli memakai sesi akun dan endpoint HTTPS. Kirim foto dan koordinat dengan multipart ke `POST /events/:id/attendances`.
- [ ] Integrasikan modul submit bersama Affan. Server memeriksa akun, keanggotaan dan kelayakan kegiatan, membaca koordinat/radius kegiatan, menghitung ulang jarak, memutuskan dengan waktu server, menyimpan bukti secara privat, dan mencatat ke MySQL.
- [ ] Tampilkan proses kirim dan hasil yang dikembalikan server. Pastikan catatan unik per peserta dan kegiatan. Saat respons terputus, baca hasil atau ulangi dengan `Idempotency-Key` yang sama.
- [ ] Serahkan contoh hasil sukses dan kode error ke Daniartha untuk riwayat dan ke Khalifa untuk rekap serta pemicu notifikasi.

**Selesai ketika** presensi dari HP fisik tercatat satu kali, pengiriman ulang memberi hasil yang tepat, dan catatan yang sama muncul di riwayat serta rekap. Implementasi sesi, rute, penyimpanan bukti, serta data kegiatan sudah tersedia. Uji penerimaan masih membutuhkan staging HTTPS dan akun uji dari Affan.

## RIF-05 — Validasi lokasi palsu di alur asli (S2)

- [ ] Uji indikator `isMocked` dan pesan penolakan spesifik pada perangkat Android. Pastikan keputusan klien diteruskan konsisten selama pengiriman.
- [ ] Bersama Affan, verifikasi bahwa server tetap menghitung jarak, memeriksa waktu, dan membatasi akses bukti. Uji bahwa penolakan lokasi palsu tidak membentuk catatan Hadir.

**Selesai ketika** indikator dari perangkat memicu penolakan yang dapat dipahami pengguna dan hasil uji tercatat bersama kasus radius, waktu, serta izin perangkat.

## RIF-06 — Build Android dan koordinasi pilot Google Play

Langkah build, signing, pemeriksaan artefak, dan kebutuhan App access dicatat di [panduan rilis dan demo](../panduan-rilis-dan-demo.md#build-android).

- [x] Buat AAB rilis lokal dan APK demo dari basis `5eb6cc1` beserta perubahan integrasi lokal RIF-01/RIF-04. Keduanya bertanda tangan kunci uji dan diarahkan ke server HTTPS demo. Validasi paket, kesamaan sertifikat, application ID `com.absenkuy.app`, versi `1.0.0+1`, target SDK 36, dan alignment ZIP 16 KB lulus. Artefak dan checksum tersimpan lokal di `mobile/.dart_tool/rif06-rif07-prep/`.
- [ ] Sepakati perangkat uji dan cakupan S1–S3 bersama tim sebelum memilih build produksi. Koordinasikan pengujian alur akun, UKM, kegiatan, presensi, riwayat, rekap, dan notifikasi dengan tiap PIC. Pastikan tiap PR mencantumkan ID fitur, bukti uji, dampak ke kontrak API, dan ditinjau minimal satu anggota lain.
- [ ] Konfirmasi application ID final dan pemilik Play Console. Siapkan upload key resmi, Play App Signing, version code, target SDK sesuai PRD, serta URL HTTPS. Konfigurasi signing release sudah masuk `main` dan AAB lokal bertanda tangan kunci uji berhasil diverifikasi. [PR #55](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/55)
- [ ] Uji AAB release di staging dan kompatibilitas pustaka native dengan page size 16 KB. Jalankan skenario reviewer Anggota dan UKM bersama Affan dan Khalifa memakai data demo, termasuk jalur presensi yang bisa ditinjau dari luar kampus.
- [ ] Koordinasikan internal testing, perbaikan temuan, dan closed testing yang berlaku untuk akun developer. Pemilik Play Console menangani pengajuan produksi. Sepakati retensi bukti bersama Affan dan Daniartha.

**Selesai ketika** AAB bertanda tangan bisa dipasang melalui jalur uji, kasus penerimaan kritis lulus, dan bukti uji diserahkan ke tim rilis. Runtime Android 16 KB pada emulator x86_64 sudah lulus untuk instalasi, pembukaan ulang, dan layar autentikasi. Runtime ARM64 16 KB serta alur server pada staging masih perlu diuji. [Hasil build dan runtime di PR #55](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/55)

## Penerimaan perangkat, demo, dan rilis

Uji migrasi penyimpanan sesi lokal sudah lulus; hasil dan batas cakupannya tercatat pada RIF-01 di atas.

1. Ulangi RIF-02 dengan HP Android lain yang dapat memperoleh GPS saat Google Location Accuracy nonaktif. Selesaikan alur **Hadir** sampai halaman selfie setelah memilih **Lain kali**.
2. Uji APK dari AAB pada Android ARM64 dengan page size 16 KB jika perangkat atau emulator yang sesuai tersedia.
3. Konfirmasikan bersama tim pemilik Play Console, application ID final, pengelola upload key resmi, serta cakupan S1–S3 untuk build produksi.

API HTTPS dan akun demo sudah tersedia. Sepakati data dan lingkungan uji bersama Affan, Khalifa, serta Daniartha untuk skenario yang mengubah password, hak UKM, kegiatan, atau catatan presensi.

## RIF-07 — Dokumentasi, kesiapan demo, dan serah terima pedoman (C.3/C.4, E/F/H.4)

- [x] Susun urutan demo 10 menit, topik tanya jawab 5 menit, dan pembagian persiapan tiap PIC. [Urutan demo](../panduan-rilis-dan-demo.md#urutan-pemaparan-dan-demo-10-menit)

- [x] Lengkapi Problem Statement, Proposed Solution, Feature List & Prioritization, Progress, serta pemetaan sembilan kategori wajib pada PRD. Perbarui README utama/backend dan tiket tiap PIC sesuai temuan audit. Status implementasi dan bukti uji dipisahkan.
- [ ] Koordinasikan pembaruan Progress setelah setiap perubahan atau hasil uji. Catat tanggal, commit, perangkat/database, batas simulasi, kendala, PIC, dan langkah berikutnya. Minta setiap pemilik akun mengonfirmasi pemetaan alias Git ke nama lengkap tanpa mengubah author atau membuat commit kosong untuk mengejar jumlah.
- [ ] Bersama Daniartha, jalankan urutan [demo README](../../README.md#demo-aplikasi) sekitar 10 menit dan latihan tanya jawab sekitar 5 menit. Tunjukkan sembilan kategori wajib melalui aplikasi nyata. Tiap anggota menyiapkan penjelasan class/function, state management, arsitektur, package, dan kontribusinya.
- [ ] Siapkan APK Android/perangkat, koneksi server/MySQL, akun dua UKM, titik kegiatan di lokasi demo, kamera, izin, file, dan notifikasi sebelum presentasi. Uji buka ulang sesudah logout, offline, serta alur presensi sampai riwayat/rekap. Jangan menganggap uji dengan API simulasi sebagai demo integrasi server.
- [ ] Serahkan rekaman kepada Daniartha untuk tautan demo yang dapat diakses dosen. Simpan rekaman mentah, file tes, log, APK/AAB, keystore, dan konfigurasi lokal di luar commit. Sebelum pengumpulan, cek hanya dokumen/tautan bukti yang memang dibagikan.
- [ ] Bersama Ibnu, tutup IBN-04: provider OpenStreetMap (`flutter_map`) sudah terpasang tanpa kunci API, bukti simpan/baca ulang koordinat di MySQL pada staging masih menunggu. Status kategori peta tetap terbuka sampai bukti tersedia.
- [ ] Konfirmasi penerimaan judul dan keunikan topik melalui mekanisme kelas. Catat jadwal pengajuan judul minggu ke-5, pengumpulan repository minggu ke-6, batas commit H-1 presentasi, dan URL/bukti LMS yang sesuai kelas. Jadwal aktual belum diketahui dari audit repository, sehingga jangan menebak tanggal.
- [ ] Pastikan repository dapat diakses dosen, PRD/README menunjukkan versi yang didemokan, dan lima anggota siap hadir minimal 10 menit sebelum jadwal. Semua anggota mengikuti presentasi sesuai aturan kelas.

**Selesai ketika** dokumen terkini, demo wajib dapat diulang, tautan bukti tersedia, provider peta diterima, serta bukti validasi judul/pengumpulan dan jadwal kelas terkonfirmasi. Affan mengonfirmasi kesiapan server dan data demo. Khalifa menyiapkan CSV/notifikasi, Ibnu menyiapkan titik kegiatan, dan Daniartha mengoordinasikan bukti demo.
