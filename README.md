# absenKuy

Presensi kegiatan UKM dan organisasi mahasiswa berbasis geofence dan bukti foto selfie.
Tugas besar Pemrograman Perangkat Bergerak, kelas SE-48-04.

| Anggota | NIM | PIC |
| --- | --- | --- |
| Rifky Albuchori | 103022400126 | Setup proyek & Clean Architecture, Splash, BottomNavigationBar, M4 Presensi, S2 Mock location |
| Affan Salim Yuan Utomo | 103022400058 | Infra backend, M1 Autentikasi, S4 Sesi SQLite |
| Ibnu Hafidz | 103022400064 | M3 Kegiatan, M5 Peta |
| Daniartha Wikus Nugroho | 103022400119 | Desain UI (tema & komponen bersama), M9 Error handling, M6 Riwayat, S3 Skor keaktifan |
| Khalifa Fattan Ahmad | 103022400086 | M2 Kelompok, M7 Rekap, M8 Notifikasi, S1 Izin |

Desain UI: [Figma absenKuy](https://www.figma.com/design/xPvBnz7jcfna56oO7WGZ52/absenKuy)

## Masalah, solusi, dan target pengguna

Pengurus UKM membutuhkan catatan peserta kegiatan yang dapat diperiksa kembali bersama bukti dan lokasi. Pencatatan yang tersebar pada daftar hadir dan percakapan menyulitkan pencocokan data serta penyusunan rekap. Kondisi tersebut merupakan hipotesis kebutuhan proyek yang masih perlu dikonfirmasi melalui pilot, bukan hasil survei yang sudah dilakukan.

absenKuy menghubungkan pengelolaan UKM, kegiatan, presensi GPS dan selfie, riwayat pribadi, serta rekap Pengurus. Target awal adalah Anggota dan Pengurus UKM kampus. Admin internal menyiapkan UKM dan hak Pengurus melalui server.

## Fitur dan status implementasi

Acuan audit dokumentasi 22 Desember 2026 adalah `main` pada [5eece34](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/commit/5eece34). Baris akun dan UKM diperbarui pada 26 Desember 2026. Status berikut menunjukkan kode yang tersedia, bukan pernyataan seluruh alur sudah lulus uji perangkat/server.

| Fitur | Implementasi pada acuan audit | Pekerjaan tersisa |
| --- | --- | --- |
| Akun dan sesi | Registrasi dan login dengan username/NIM, kode pemulihan pribadi, hapus akun, SQLite dan penyimpanan token aman | Uji sesi dari aplikasi versi lama |
| UKM dan anggota | Daftar UKM, anggota, Kode UKM permanen, permintaan bergabung, persetujuan Pengurus, dan pencabutan akses | Regresi bersama PIC UKM |
| Kegiatan dan peta | CRUD kegiatan, jadwal, radius, pemilih lokasi dan peta OpenStreetMap (`flutter_map`) | Uji simpan/baca ulang koordinat dari MySQL |
| Presensi | GPS, waktu/radius, selfie, multipart dan pencegahan duplikat | Uji GPS lanjutan dan pembuktian alur server sampai riwayat/rekap |
| Riwayat dan rekap | Riwayat pribadi, foto, titik lokasi, rekap dan CSV | Detail riwayat perlu memakai endpoint detail, konsistensi data dan akses perlu uji lintas UKM |
| Izin, notifikasi, dan error | Pengajuan izin, pengingat lokal, konfirmasi presensi dan komponen error | Uji perangkat menyeluruh, perubahan akses dan jadwal, serta regresi revisi akun |
| Skor keaktifan | Ringkasan statistik riwayat tersedia | Definisi dan implementasi skor S3 lintas kegiatan belum ditutup |

Alur produk sudah berubah menjadi **tanpa email**, sesuai PRD. Login menggunakan username, kode UKM acak bersifat permanen, dan keanggotaan memerlukan persetujuan Pengurus. Kode pemulihan akun merupakan kode pribadi sekali pakai. Bukti pengujiannya ada di [Demo dan bukti MySQL](backend/docs/demo-dan-bukti-mysql.md).

## Dokumen proyek dan tiket

- [PRD v1.2, termasuk Problem Statement, prioritas, progres, dan pemetaan pedoman](docs/PRD_absenKuy_v1.0.md)
- [Rifky](docs/tiket/rifky.md), [Affan](docs/tiket/affan.md), [Ibnu](docs/tiket/ibnu.md), [Daniartha](docs/tiket/daniartha.md), dan [Khalifa](docs/tiket/khalifa.md)
- [Panduan backend, migrasi MySQL, akun demo, dan pemeriksaan koneksi](backend/README.md)
- [Panduan build rilis Android dan urutan demo kelas](docs/panduan-rilis-dan-demo.md)

Nama file PRD dipertahankan agar tautan lama tetap berlaku. Bagian Progress mencatat acuan commit, bukti yang tersedia, kendala, dan langkah berikutnya. Setiap PIC memperbaruinya ketika ada implementasi atau hasil uji baru.

## Struktur repository

```
mobile/    Aplikasi Flutter (Android)
backend/   REST API Node.js + Express + MySQL
docs/      Dokumen dan wireframe (docs/design)
```

## Menjalankan aplikasi mobile

Siapkan Flutter dengan Dart yang memenuhi batas SDK pada [pubspec.yaml](mobile/pubspec.yaml), Android SDK, emulator atau HP Android, serta backend dan MySQL yang sudah berjalan. Batas SDK saat audit adalah Dart `^3.13.4`. Verifikasi instalasi dengan `flutter doctor` dan `flutter devices`.

```bash
cd mobile
flutter pub get
flutter run
```

Secara default aplikasi menghubungi backend di `http://10.0.2.2:3000` (localhost komputer jika dilihat dari emulator). Untuk HP fisik atau server yang sudah di-deploy:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3000
```

HTTP tanpa enkripsi hanya diizinkan di build debug. Build release wajib memakai HTTPS.

Gunakan alamat LAN komputer yang sebenarnya untuk HP fisik, izinkan koneksi pada firewall lokal seperlunya, dan pastikan HP dapat mengakses `/health` serta `/health/db`. Alamat `10.0.2.2` khusus Android Emulator. `localhost` pada HP menunjuk HP itu sendiri. Panduan backend menjelaskan konfigurasi `PUBLIC_BASE_URL` agar foto bukti juga dapat diakses dari perangkat.

Untuk demo yang mencakup kirim presensi dan akses foto bukti, pakai URL HTTPS yang sudah disiapkan tim. Dari root repository:

```bash
cd mobile
flutter build apk --debug --dart-define=API_BASE_URL=https://api.absenkuy.site
```

Jika tim memakai backend lokal untuk demo presensi, siapkan URL HTTPS yang bisa dijangkau HP melalui [panduan staging](backend/docs/staging.md). APK, AAB, keystore, dan konfigurasi rahasia tetap lokal. Build release membutuhkan signing lokal dan URL HTTPS, lihat [konfigurasi Android](mobile/android/app/build.gradle.kts).

## Demo aplikasi

Demo dijalankan pada aplikasi Android dengan backend Express dan database MySQL yang dapat dijangkau perangkat. Backend lokal di laptop dapat dipakai untuk demonstrasi kelas. Staging publik dan rilis Google Play merupakan target tambahan proyek.

Sebelum demo, Affan menyiapkan UKM A/B, akun Pengurus dan Anggota uji, serta koneksi database. Khalifa menyiapkan keanggotaan. Ibnu memastikan titik kegiatan berada di lokasi demonstrasi dan jendela presensi terbuka. Jangan memakai data pribadi atau menyatakan simulasi API sebagai bukti integrasi server.

| Bagian demo | Langkah dan hasil yang perlu ditunjukkan | PIC |
| --- | --- | --- |
| Masalah dan solusi | Jelaskan kebutuhan UKM serta pembagian tugas | Seluruh tim |
| Navigasi dan sesi | Login, berpindah halaman, tutup dan buka ulang aplikasi | Affan dan Rifky |
| Kegiatan dan peta | Pengurus memilih titik/radius, menyimpan kegiatan, lalu membuka ulang data yang dibaca dari MySQL | Ibnu |
| Kamera dan file | Anggota mengambil selfie, melihat pratinjau, mengambil ulang, dan mengirim dari Detail Kegiatan | Rifky |
| API dan database | Satu presensi tercatat melalui REST API dan hasilnya dibaca kembali | Rifky dan Affan |
| Riwayat, rekap, dan CSV | Catatan yang sama muncul di kedua peran, foto/titik sesuai, CSV dapat dibagikan | Daniartha dan Khalifa |
| Error handling | Perlihatkan satu kegagalan jaringan atau input tidak valid dan cara melanjutkan | Daniartha dan PIC fitur |
| Notification | Tampilkan pengingat nyata atau konfirmasi setelah server mencatat presensi | Khalifa |
| Logout | Keluar, pastikan sesi/pengingat bersih, lalu buka ulang menuju Login | Affan dan Rifky |

Alokasikan sekitar 10 menit untuk pemaparan dan demo, serta 5 menit untuk tanya jawab. Siapkan aplikasi sebelum masuk ruang dan hadir minimal 10 menit sebelum jadwal. Siapkan build, server, dan data sebelum presentasi agar waktu tidak habis untuk instalasi.

**Status bukti demo:** rekaman menyeluruh untuk acuan audit ini belum dilampirkan. Daniartha menyiapkan tautan video demo yang dapat diakses dosen bersama Rifky melalui DAN-06 dan RIF-07. Rekaman mentah dan file tes tetap lokal. `docs/design` merupakan referensi desain, bukan bukti aplikasi sedang berjalan. Setelah revisi tanpa email selesai, langkah login dan gabung harus didemokan dengan username, kode UKM permanen, serta persetujuan Pengurus. Versi lama berbasis email tidak membuktikan revisi tersebut selesai.

## Kesesuaian pedoman PPB

Implementasi sembilan kategori wajib dipetakan pada [PRD bagian 13](docs/PRD_absenKuy_v1.0.md#13-pemetaan-pedoman-dan-syarat-serah-terima). MySQL adalah database utama berbasis server. SQLite lokal hanya mendukung sesi. Peta memakai OpenStreetMap melalui `flutter_map` pada pemilih titik, detail kegiatan, rekap, dan riwayat, tanpa kunci API. Provider dialihkan dari Google Maps setelah dosen menyetujui penggunaan OpenStreetMap pada 25 Desember 2026 (Indra Al Fauzan, "dipersilahkan"), karena Google Maps memerlukan akun billing prabayar; saldo Google Cloud sebesar Rp500.000 tidak dapat dipakai kembali untuk proyek ini. Bukti simpan/baca ulang koordinat di MySQL masih menunggu staging.

Repository mengikuti pola NamaProjectUAS_Kelas dan memuat lima anggota. Pada acuan audit terdapat 207 commit, termasuk 138 non-merge, melebihi batas minimal 40. Setiap anggota tetap harus memiliki kontribusi nyata dan mampu menjelaskan kode serta package yang dipakainya. Akun Git yang memakai alias perlu dipetakan ke nama lengkap oleh pemilik akun tanpa menulis ulang author atau menambah commit kosong untuk mengejar jumlah.

Pengajuan judul maksimal minggu ke-5, pengumpulan repository melalui LMS maksimal minggu ke-6, dan batas commit H-1 presentasi harus dicocokkan dengan kalender dosen. Tanggal kelas serta status penerimaan judul belum diverifikasi dari repository dan dicatat sebagai pekerjaan RIF-07.

## Arsitektur aplikasi (Clean Architecture)

```
mobile/lib/
  main.dart, app.dart
  core/
    constants/   konfigurasi (base URL API, dll.)
    error/       kelas exception dan failure bersama (M9)
    theme/       warna, tipografi, ThemeData (mengikuti desain Figma)
    usecase/     kontrak dasar UseCase
    utils/       helper (mis. Haversine)
    widgets/     komponen UI bersama (kartu, tombol, empty state, banner offline)
  features/
    auth/ group/ event/ attendance/ report/
      presentation/  pages, widgets, bloc
      domain/        entities, repositories (abstract), usecases
      data/          models, datasources (remote via http, local via sqflite), repositories (impl)
```

Target ketergantungan adalah `presentation` -> `domain` <- `data`. Widget dan BLoC/Cubit mengelola tampilan dan state, domain mendefinisikan aturan serta kontrak, sedangkan data menangani HTTP, platform, dan penyimpanan. Komponen loading, kosong, error, dan tema digunakan bersama.

Pada autentikasi, AFF-07 memisahkan kontrak `AuthRepository` dan entitas akun di domain dari `HttpAuthRepository` serta parsing JSON di layer data. `SessionService` memakai kontrak repository dan penyimpanan sesi untuk memulihkan profil dan mengarahkan sesi. [Perubahan AFF-07 di PR #79](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/79)

## Package utama

| Kebutuhan | Package |
| --- | --- |
| State management dan perbandingan nilai state | `flutter_bloc`, `equatable` |
| REST API | `http` |
| Metadata sesi dan path | `sqflite`, `path` |
| Token sesi aman | `flutter_secure_storage` |
| Kamera | `image_picker` |
| Lokasi GPS | `geolocator` |
| Peta dan koordinat | `flutter_map` (OpenStreetMap; tanpa kunci API. Tile publik hanya untuk pilot dan uji lokal, bukan untuk beban produksi) |
| Alamat dari koordinat | `geocoding` |
| Notifikasi | `flutter_local_notifications`, `timezone` |
| File | `path_provider` |
| Membagikan CSV | `share_plus` |
| Format tanggal | `intl` |
| Ikon | `cupertino_icons` |
| Pengujian dan lint | `flutter_test`, `bloc_test`, `mocktail`, `flutter_lints` |

Backend menggunakan `express` untuk REST API, `mysql2` untuk MySQL, `multer` untuk unggahan, `bcrypt` untuk hash kata sandi, `jsonwebtoken` untuk sesi bertoken, `express-rate-limit` untuk pembatasan permintaan, dan `dotenv` untuk konfigurasi lingkungan. `nodemailer` hanya dipakai modul undangan email lama yang rutenya sudah tidak dipasang.

Flutter menyediakan framework UI. Daftar dependensi dan batas versi sebenarnya ada di [pubspec.yaml](mobile/pubspec.yaml), [pubspec.lock](mobile/pubspec.lock), [package.json](backend/package.json), serta [package-lock.json](backend/package-lock.json). Setiap PIC menjelaskan fungsi package yang dipakai, aliran datanya, dan kode yang tetap diimplementasikan sendiri.

## Aturan kerja Git

- Setiap fitur dikerjakan di branch sendiri, mis. `feature/m4-presensi`.
- Gabung ke `main` lewat pull request yang ditinjau minimal satu anggota lain.
- Commit rutin dengan pesan yang jelas.
- Perbarui Progress PRD dan tiket dengan acuan commit, hasil verifikasi, kendala, dan langkah berikutnya. Kode tersedia, simulasi lokal, uji MySQL, dan uji perangkat memiliki status yang berbeda.
- File tes baru, log, rekaman mentah, konfigurasi lokal, dan kunci signing tetap lokal sesuai pengaturan proyek. Ringkasan hasil yang sudah diverifikasi boleh dicatat dalam dokumen.
