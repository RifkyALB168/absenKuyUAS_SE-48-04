# absenKuy Backend (REST API)

Backend Node.js + Express + MySQL menyediakan autentikasi, UKM, kegiatan, presensi, riwayat, rekap, izin, dan penghapusan akun. Affan menangani infrastruktur serta kontrak bersama. Endpoint per fitur tetap dimiliki masing-masing PIC, lihat [README utama](../README.md) dan [tiket tim](../docs/tiket/affan.md).

Panduan ini diperiksa terhadap `main` pada `5eece34`, 22 Desember 2026. Implementasi saat itu masih menggunakan email. Target username, kode UKM permanen, serta pemulihan tanpa email mengikuti [PRD v1.2](../docs/PRD_absenKuy_v1.0.md) dan belum diimplementasikan. Jangan menghapus konfigurasi SMTP pada server yang masih menjalankan alur lama lalu menganggap registrasi/undangan baru sudah tersedia.

## Prasyarat

- Node.js dan npm. Harness pengujian menggunakan `node:sqlite` dan membutuhkan Node.js 22.13 atau lebih baru sesuai dokumentasi tes proyek.
- Server MySQL dengan database tersendiri dan akun yang memiliki hak pada database tersebut. MySQL adalah database utama aplikasi.
- MySQL client untuk menjalankan migrasi. Akun pengujian MySQL terpisah membutuhkan hak membuat/menghapus database khusus tes, dijelaskan di bawah.
- HP/emulator yang dapat menjangkau server. Untuk demo kelas server dapat berjalan di laptop, sedangkan build release menggunakan HTTPS.

## Instalasi dan konfigurasi

Dari root repository, jalankan PowerShell:

```powershell
Set-Location backend
npm ci
Copy-Item -LiteralPath .env.example -Destination .env
```

Lakukan penyalinan hanya jika `.env` belum ada agar konfigurasi lokal tidak tertimpa. Isi file lokal tersebut sesuai lingkungan. Jangan masukkan kredensial asli ke dokumentasi, commit, atau rekaman demo.

| Variabel | Penggunaan |
| --- | --- |
| `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_PASSWORD`, `DB_NAME` | Koneksi pool MySQL dari `config/database.mjs` |
| `JWT_SECRET` | Rahasia acak untuk penerbitan dan pemeriksaan token sesi |
| `PORT` | Port Express, bawaan 3000 |
| `APP_URL` | Alamat yang dapat diakses untuk tautan akun pada implementasi email lama |
| `PUBLIC_BASE_URL` | Alamat server yang dapat dijangkau HP untuk foto bukti dari API riwayat |
| `NODE_ENV`, `TRUST_PROXY` | Mode layanan dan jumlah proxy yang benar-benar dipakai lingkungan |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM` | Konfigurasi pengiriman email pada implementasi lama |
| `INVITATION_DEV_LOG` | Hanya pengembangan lokal untuk undangan lama. Tidak menggantikan pengujian pengiriman email atau alur kode UKM baru. |

Gunakan `http://10.0.2.2:3000` sebagai alamat server yang dilihat Android Emulator dan alamat LAN komputer untuk HP fisik saat demo debug. Sesuaikan `PUBLIC_BASE_URL` dengan perangkat yang sedang diuji. `localhost` tidak menunjuk laptop ketika tautannya dibuka oleh HP. Untuk layanan publik/build release gunakan URL HTTPS yang sebenarnya dan konfigurasi proxy yang sesuai.

## Database kosong dan migrasi

Buat database terlebih dahulu menggunakan MySQL client:

```sql
CREATE DATABASE absenkuy_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```

Pastikan `DB_NAME` pada `.env` menunjuk ke database tersebut. Dari direktori `backend`, jalankan:

```bash
npm run migrate
```

Migration runner membaca file SQL bernomor secara berurutan. Migrasi yang berhasil dicatat pada tabel `schema_migrations` beserta checksum SHA-256. Migrasi yang sudah tercatat akan dilewati. Jika isi file migrasi yang sudah diterapkan berubah, runner akan berhenti.

Gunakan runner otomatis hanya pada database kosong atau database yang sudah memiliki riwayat `schema_migrations` yang benar. Jika database sudah berisi tabel aplikasi tetapi belum memiliki tabel riwayat migrasi, runner akan menolak melanjutkan. Jangan membuat catatan migrasi secara manual tanpa memverifikasi skema.

MySQL dapat melakukan implicit commit pada perintah DDL. Jika migrasi gagal di tengah proses, sebagian perubahan mungkin sudah diterapkan walaupun migrasi belum tercatat berhasil. Periksa kondisi database dan lakukan pemulihan manual sebelum mencoba kembali. Jangan mengubah file migrasi yang sudah diterapkan; buat file migrasi baru.

Pengujian migrasi pada database MySQL kosong dan verifikasi staging masih harus dilakukan setelah seluruh tiket Affan selesai. Dokumentasi ini bukan bukti bahwa migrasi staging atau produksi sudah berhasil.
## Menjalankan dan memeriksa server

Dari direktori `backend`:

```bash
npm start
```

Pada terminal lain, periksa alamat yang sesuai:

```powershell
Invoke-RestMethod -Uri http://localhost:3000/health
Invoke-RestMethod -Uri http://localhost:3000/health/db
```

`/health` memeriksa proses API. `/health/db` memeriksa koneksi MySQL. Keduanya perlu berhasil. Dari HP, uji alamat LAN laptop yang sama sebelum menjalankan Flutter. Respons sehat tidak otomatis membuktikan seluruh endpoint dan foto bukti sudah berfungsi.

## Akun dan kegiatan demo

`npm run provision:ukm` menjalankan script interaktif untuk membuat UKM dan akun Pengurus pada database yang dikonfigurasi. Pada versi saat audit, script meminta email dan kata sandi awal. Jalankan untuk UKM A dan UKM B dengan data fiktif, lalu catat ID hasilnya secara lokal. Jangan menggunakan database produksi untuk persiapan demo.

Anggota dapat didaftarkan melalui aplikasi lama. Untuk kegiatan uji lokal, script berikut dapat digunakan setelah UKM dan akun Anggota tersedia:

```bash
npm run seed:test-event -- --group 1 --lat -6.97321 --lng 107.6384 --radius 50 --user anggota-demo@example.test
```

Ganti ID, koordinat, dan email contoh dengan data uji lokal. Script membuat jendela presensi relatif terhadap waktu eksekusi. Opsi `--user` menandai akun contoh sebagai terverifikasi dan menambah/mengaktifkan keanggotaan, sehingga hanya digunakan pada data demo terisolasi. Itu bukan implementasi registrasi tanpa email atau persetujuan kode UKM, dan tidak boleh dipresentasikan sebagai bukti fitur tersebut selesai. Untuk demo GPS sah, titik kegiatan harus sesuai lokasi perangkat sebenarnya.

Untuk akun yang kehilangan kata sandi dan kode pemulihan, `npm run recovery:issue` menerbitkan kode sementara 60 menit dengan catatan audit. Ikuti prosedur [Bantuan Admin](docs/auth.md#bantuan-admin). Script lama `reset:password` sudah dihapus.

## API dan penyimpanan

Semua rute utama dipasang pada [server.mjs](server.mjs). Mayoritas fitur memerlukan `Authorization: Bearer <token>` dan pemeriksaan hak akses di server.

| Modul | Referensi implementasi/kontrak |
| --- | --- |
| Autentikasi dan sesi | [auth.routes.mjs](src/auth/auth.routes.mjs), [auth.middleware.mjs](src/auth/auth.middleware.mjs) |
| UKM dan anggota | [Panduan UKM](src/groups/README.md) |
| Undangan email lama | [Panduan undangan](src/invitations/README.md), akan diganti KHA-02 |
| Kegiatan dan lokasi | [Panduan kegiatan](src/events/README.md) |
| Presensi GPS/selfie | [Panduan presensi](src/attendance/README.md) |
| Riwayat dan bukti | [Panduan riwayat](src/history/README.md) |
| Rekap dan CSV | [Panduan rekap](src/recap/README.md) |
| Izin/sakit | [Panduan izin](src/leaves/README.md) |
| Penghapusan akun | [deletion.routes.mjs](src/privacy/deletion.routes.mjs) |

Foto disimpan melalui [photo-store.mjs](src/storage/photo-store.mjs), dengan unggahan yang diatur [upload.mjs](src/storage/upload.mjs). Direktori upload lokal bukan file yang perlu dipush. Pengambilan bukti harus melewati endpoint dengan pemeriksaan akses, bukan membuka direktori upload sebagai file publik.

## Pengujian lokal dan batas bukti

Dari `backend`, `npm test` menjalankan suite yang tersedia. Tes API tertentu memakai SQLite di memori sebagai harness. Hasil itu tidak menggantikan uji database utama MySQL. Untuk uji MySQL, atur `TEST_DB_HOST`, `TEST_DB_PORT`, `TEST_DB_USER`, dan `TEST_DB_PASSWORD` pada sesi terminal lokal dengan akun tes yang sesuai, lalu jalankan `npm test`.

Harness membuat database bernama `absenkuy_test_*` dan membersihkannya setelah tes. Gunakan akun/lingkungan pengujian tersendiri, dan periksa hasil skip atau kegagalan. Catat tanggal, commit, mode database, jumlah tes lulus/gagal/skip, serta keterbatasannya. AFF-08 menutup bukti MySQL termasuk kasus bersamaan yang tidak dijalankan oleh mode bawaan.

Panduan ini diperbarui melalui inspeksi kode dan pemeriksaan dokumen. Tidak ada eksekusi migrasi, pengujian runtime baru, atau deployment yang dinyatakan lulus hanya karena panduan tersedia. File tes baru, log, `.env`, foto, dan artefak build tetap lokal. Daftar package beserta kegunaan tersedia pada [README utama](../README.md#package-utama).
