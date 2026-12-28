# Demo dan bukti MySQL (AFF-08)

PIC: Affan. Data demo memakai nama fiktif. Kata sandi dan kode pemulihan dibagikan lewat kanal privat tim, bukan lewat repo.

## Menyiapkan demo dua UKM

Semua perintah dijalankan dari `backend`.

1. Buat database kosong, isi `DB_NAME` di `.env`, lalu jalankan `npm run migrate`.
2. Jalankan `npm run provision:ukm` dua kali, untuk UKM A dan UKM B. Catat ID UKM, Kode UKM, dan kode pemulihan tiap Pengurus.
3. Jalankan server dengan `npm start`, lalu buka `/health` dan `/health/db` dari HP.
4. Daftarkan akun Anggota dari aplikasi. Masukkan Kode UKM A, lalu setujui permintaannya dari akun Pengurus A.
5. Buat kegiatan di lokasi demo: `npm run seed:test-event -- --group <ID_UKM_A> --lat <lat> --lng <lng> --radius 100`. Jendela presensi dibuka selama 3 jam sejak skrip dijalankan. Kegiatan juga bisa dibuat dari aplikasi.
6. Lakukan presensi dengan akun Anggota, lalu periksa riwayat, rekap, foto, dan CSV.
7. Masuk sebagai Pengurus B dan pastikan data UKM A tidak tampil.

Kegiatan dari `seed:test-event` adalah data administratif untuk demo. Opsi `--user` melewati persetujuan Pengurus, jadi jangan dipakai saat mendemokan Kode UKM.

Untuk HP di jaringan lain, ikuti [panduan staging](staging.md).

## Hasil uji 26 Desember 2026

Kode yang diuji: commit `731edb8` ditambah perubahan AFF-08, lalu diulang setelah AFF-02 (migrasi 013) untuk migrasi 013 dan `npm test`. Server dan database berjalan di Linux dalam satu mesin, dan permintaan dikirim lewat HTTP ke `npm start`.

| Pemeriksaan | MySQL 8.0.46 | MariaDB 10.11.14 |
| --- | --- | --- |
| Migrasi 001–012 dari database kosong | Lulus | Lulus |
| Migrasi 013 pada database yang sudah berisi data demo | Lulus | Lulus |
| Migrasi 011–012 pada database lama yang tercatat sampai 010 | Lulus | Lulus |
| `npm test` (zona waktu UTC dan WIB) | 182 lulus, 0 gagal, 0 skip | 182 lulus, 0 gagal, 0 skip |
| Alur demo dua UKM lewat HTTP (36 pemeriksaan) | 36 lulus | 36 lulus |

Tanpa MySQL, `npm test` memakai SQLite: 172 lulus, 0 gagal, 10 skip. Yang dilewati adalah kasus serentak yang membutuhkan MySQL.

Alur demo mencakup `/health`, `/health/db`, provisioning dua UKM, registrasi serentak (satu berhasil), login, permintaan bergabung, persetujuan, presensi dengan unggah foto, riwayat, pembacaan foto, rekap, CSV, izin dengan bukti, dan dua keputusan izin serentak (satu berhasil). Pengurus UKM lain ditolak pada daftar anggota, Kode UKM, permintaan bergabung, rekap, CSV, foto, pencabutan anggota, bukti izin, dan keputusan izin.

Pada database lama, ID akun, hash kata sandi, status, keanggotaan, dan presensi dibandingkan sebelum dan sesudah migrasi di MariaDB. Hasilnya sama.

Pengujian ini menemukan bahwa pengajuan bergabung yang terkirim bersamaan bisa dijawab `500` di MySQL walaupun permintaannya tersimpan. Penyebabnya sudah diperbaiki di `src/groups/join-requests.mjs`.

## Server dan HP, 26 Desember 2026

- Kode `a773734` terpasang di `https://api.absenkuy.site`. Migrasi 001–013 berhasil pada database kosong di MariaDB 10.11.14, dan `/health/db` berhasil lewat HTTPS.
- Affan menguji APK debug di HP fisik terhadap server tersebut dan melaporkan seluruh langkah lancar: registrasi, gabung dengan Kode UKM, persetujuan, pembuatan kegiatan, presensi GPS dengan selfie, notifikasi presensi, riwayat, pemulihan sesi, rekap, CSV, dan pembatasan antar-UKM.
- Lupa kata sandi juga lulus di HP: kode salah dan kode terpakai ditolak, kode sah mengganti kata sandi, dan kode pengganti dibuat setelah login. Permintaan hapus akun menampilkan jadwal dan bisa dibatalkan.

## Sesi, 27 Desember 2026

Diuji otomatis pada `main` @ `5eb6cc1` dan `fix/rifky-perbaikan-audit` @ `537b689`. File tesnya tetap lokal.

- File SQLite dari tiga skema lama yang berbasis email (versi 1, 2, dan 3) dibuka dengan aplikasi baru. Sesi tetap masuk, username terisi dari server, dan mode UKM tidak berubah. Token dipindahkan ke penyimpanan aman.
- Setelah server menolak token, sesi lokal, token, dan pengingat terhapus.
- Login Anggota dan UKM, pemulihan sesi, logout, jaringan terputus, dan token dicabut lulus.
- Di backend, reset kata sandi menolak sesi lama dan akun ditangguhkan ditolak. Log server tidak memuat kata sandi, hash, token, maupun kode pemulihan, termasuk saat database error dan JSON rusak.

Penyimpanan aman dan jawaban server disimulasikan pada tes aplikasi, jadi ini belum menggantikan uji di HP.

Affan lalu menguji tiga keadaan di HP fisik terhadap `https://api.absenkuy.site`, dan ketiganya lulus. Pengulangan oleh Rifky belum dilakukan.

- Aplikasi dibuka dalam mode pesawat: akun tidak keluar, dan aplikasi pulih setelah jaringan kembali.
- Akun ditangguhkan: aplikasi kembali ke Login dan login ditolak sampai akun diaktifkan lagi.
- Akun dikeluarkan dari UKM: UKM dan kegiatannya hilang.

## Backup dan pekerjaan berkala di server, 27 Desember 2026

- Backup server dipulihkan ke database terpisah di MariaDB 10.11.14. Migrasi 014 dari `537b689` dijalankan pada salinan itu. Checksum `users`, `sessions`, `memberships`, dan `attendances` sama sebelum dan sesudahnya (6 akun, 64 sesi, 6 keanggotaan, 5 presensi). NIM yang sama diterima dan username duplikat ditolak.
- Cron 26 Desember berjalan: backup pukul 19.00 UTC selesai, dan retensi pukul 20.00 UTC selesai tanpa kegagalan. Pemeriksaan kesehatan tidak mencatat error.
- Pencocokan file dengan database menemukan bahwa bukti izin milik anggota yang akhirnya hadir tidak ikut terhapus oleh retensi dan penghapusan akun. Penyebabnya sudah diperbaiki di `src/privacy/deletion.service.mjs`. Setelah perbaikan, `npm test` mencatat 184 lulus, 0 gagal, 0 skip di MariaDB, dan 174 lulus, 0 gagal, 10 skip di SQLite.

## Belum diuji

- APK versi lama yang diperbarui langsung di HP.
- Akun ditangguhkan dan jaringan terputus di HP.
- Pengingat kegiatan terjadwal di HP.
- Build rilis (AAB).
- MariaDB 10.4 bawaan XAMPP.
