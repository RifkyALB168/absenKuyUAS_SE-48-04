# absenKuy Backend (REST API)

Backend Node.js + Express + MySQL menyediakan autentikasi, UKM, kegiatan, presensi, riwayat, rekap, izin, dan penghapusan akun. Affan menangani infrastruktur serta kontrak bersama. Endpoint per fitur tetap dimiliki masing-masing PIC, lihat [README utama](../README.md) dan [tiket tim](../docs/tiket/affan.md).

Akun memakai username, NIM, dan kode pemulihan sesuai [PRD v1.2](../docs/PRD_absenKuy_v1.0.md). Server tidak mengirim email dan tidak membutuhkan konfigurasi SMTP.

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
| `PUBLIC_BASE_URL` | Alamat server yang dapat dijangkau HP untuk foto bukti dari API riwayat |
| `NODE_ENV`, `TRUST_PROXY` | Mode layanan dan jumlah proxy yang benar-benar dipakai lingkungan |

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

### Database lama

1. Buat backup dan pulihkan salinannya ke database lain. Kerjakan langkah berikut pada salinan itu lebih dulu.
2. Periksa apakah tabel `schema_migrations` ada:
   - Ada: jalankan `npm run migrate`. Hanya migrasi yang belum tercatat yang dijalankan.
   - Tidak ada: runner berhenti tanpa mengubah tabel. Jangan menjalankan ulang file SQL satu per satu, karena `ALTER TABLE` yang sudah pernah diterapkan akan gagal. Cocokkan skema dengan isi `migrations/` dulu, atau pakai database kosong untuk pengembangan.
3. Jalankan `npm run backfill:join-code` untuk UKM lama. Kode yang sudah ada tidak diganti.
4. Bandingkan jumlah akun, keanggotaan, dan presensi sebelum dan sesudahnya.

Migrasi 011 memberi akun lama username dari bagian depan email ditambah ID, misalnya `budi_5`, atau `legacy_12` bila bagian depannya terlalu pendek. ID, kata sandi, keanggotaan, dan riwayat tidak berubah. NIM kosong sampai pemilik akun melengkapinya. Beri tahu pemilik akun username barunya lewat kanal yang sudah dikenal.

Migrasi 014 melepas batas unik NIM agar sesuai PRD lintas kampus. Username tetap unik; akun, sesi, riwayat, dan keanggotaan dipertahankan. Jalankan `npm run migrate` sebelum mengaktifkan backend yang memakai aturan baru. Registrasi, pelengkapan profil, dan provisioning Pengurus memakai NIM 3–30 karakter tanpa spasi (huruf, angka, titik, garis miring, atau tanda hubung).

Hasil uji migrasi dan alur demo ada di [Demo dan bukti MySQL](docs/demo-dan-bukti-mysql.md). Migrasi staging belum dijalankan.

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

`npm run provision:ukm` menjalankan script interaktif untuk membuat UKM dan akun Pengurus pada database yang dikonfigurasi. Script meminta nama operator, data UKM, serta nama, username, NIM, dan kata sandi awal Pengurus. Jalankan untuk UKM A dan UKM B dengan data fiktif, lalu catat ID UKM, Kode UKM, dan kode pemulihan secara lokal. Jangan menggunakan database produksi untuk persiapan demo.

Anggota mendaftar lewat aplikasi, lalu bergabung dengan Kode UKM dan persetujuan Pengurus. Untuk membuat kegiatan uji:

```bash
npm run seed:test-event -- --group 1 --lat -6.97321 --lng 107.6384 --radius 50
```

Ganti ID dan koordinat dengan data uji lokal. Script membuat jendela presensi relatif terhadap waktu eksekusi. Opsi `--user <username>` langsung menjadikan akun tersebut anggota aktif tanpa persetujuan Pengurus. Gunakan hanya pada data demo terisolasi, dan jangan dipresentasikan sebagai bukti fitur Kode UKM. Untuk demo GPS sah, titik kegiatan harus sesuai lokasi perangkat sebenarnya.

Untuk mengganti Pengurus atau menangguhkan akun/UKM, ikuti [Kelola akses](docs/kelola-akses.md).

Untuk akun yang kehilangan kata sandi dan kode pemulihan, `npm run recovery:issue` menerbitkan kode sementara 60 menit dengan catatan audit. Ikuti prosedur [Bantuan Admin](docs/auth.md#bantuan-admin). Script lama `reset:password` sudah dihapus.

## API dan penyimpanan

Semua rute utama dipasang pada [server.mjs](server.mjs). Mayoritas fitur memerlukan `Authorization: Bearer <token>` dan pemeriksaan hak akses di server.

| Modul | Referensi implementasi/kontrak |
| --- | --- |
| Autentikasi dan sesi | [auth.routes.mjs](src/auth/auth.routes.mjs), [auth.middleware.mjs](src/auth/auth.middleware.mjs) |
| UKM dan anggota | [Panduan UKM](src/groups/README.md) |
| Undangan email lama | [Panduan undangan](src/invitations/README.md), sudah diganti Kode UKM |
| Kegiatan dan lokasi | [Panduan kegiatan](src/events/README.md) |
| Presensi GPS/selfie | [Panduan presensi](src/attendance/README.md) |
| Riwayat dan bukti | [Panduan riwayat](src/history/README.md) |
| Rekap dan CSV | [Panduan rekap](src/recap/README.md) |
| Izin/sakit | [Panduan izin](src/leaves/README.md) |
| Penghapusan akun | [deletion.routes.mjs](src/privacy/deletion.routes.mjs) |

Foto disimpan melalui [photo-store.mjs](src/storage/photo-store.mjs), dengan unggahan yang diatur [upload.mjs](src/storage/upload.mjs). Direktori upload lokal bukan file yang perlu dipush. Pengambilan bukti harus melewati endpoint dengan pemeriksaan akses, bukan membuka direktori upload sebagai file publik.

Backup, pemulihan, tugas berkala, dan pembaruan server dijelaskan di [Operasional server](docs/operasional-server.md).

## Pengujian lokal dan batas bukti

Dari `backend`, `npm test` menjalankan suite yang tersedia. Tes API tertentu memakai SQLite di memori sebagai harness. Hasil itu tidak menggantikan uji database utama MySQL. Untuk uji MySQL, atur `TEST_DB_HOST`, `TEST_DB_PORT`, `TEST_DB_USER`, dan `TEST_DB_PASSWORD` pada sesi terminal lokal dengan akun tes yang sesuai, lalu jalankan `npm test`.

Harness membuat database bernama `absenkuy_test_*` dan membersihkannya setelah tes. Gunakan akun/lingkungan pengujian tersendiri, dan periksa hasil skip atau kegagalan. Catat tanggal, commit, mode database, jumlah tes lulus/gagal/skip, serta keterbatasannya. Hasil terakhir dicatat di [Demo dan bukti MySQL](docs/demo-dan-bukti-mysql.md).

File tes baru, log, `.env`, foto, dan artefak build tetap lokal. Daftar package beserta kegunaan tersedia pada [README utama](../README.md#package-utama).
