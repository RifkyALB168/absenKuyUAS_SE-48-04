# Hasil uji alur Pengurus untuk pilot (KHA-06)

**Kesimpulan: alur Pengurus sudah tersambung dari login sampai CSV, tetapi belum siap untuk review rilis.** Penghalang utamanya: lokasi kegiatan belum bisa dipilih di aplikasi, presensi buntu jika tawaran Location Accuracy ditolak, dan akun demo belum tersedia.

- Tanggal uji: 19–20 Desember 2026
- Server: `main` pada `4ac9388` (PR #37), MySQL 8.4 sementara, penerima email lokal
- Aplikasi: `main` pada `f7698ab` (PR #35) ditambah perbaikan notifikasi konfirmasi presensi, di emulator Android. Belum diuji di ponsel fisik.
- Data: UKM Robotika (Pengurus Arif, Anggota Budi) dan UKM Basket (Pengurus Citra). Semua akun fiktif.

Penyesuaian khusus lingkungan uji:

- Email akun ditandai terverifikasi lewat database (temuan 4).
- Saat aplikasi diuji, format waktu API kegiatan ditambal sendiri karena PR #37 belum masuk. Skenario server kemudian diulang pada `4ac9388` tanpa tambalan.
- Aplikasi memercayai sertifikat HTTPS lokal dan membaca GPS Android langsung (temuan 2).

## Hasil per langkah

| Langkah | Server | Aplikasi |
| --- | --- | --- |
| Login UKM | Lulus. Anggota ditolak lewat pilihan UKM | Lulus, langsung ke Kelola UKM |
| Undang anggota | Lulus, dari email sampai diterima | Kirim undangan lulus pada uji 19 Desember. Penerimaan belum diuji di aplikasi |
| Buat kegiatan | Lulus | Tersimpan, tetapi **lokasi tidak bisa dipilih** dan form terisi data contoh |
| Presensi Anggota | Lulus. Kirim ulang tidak membuat data ganda | Lulus dengan kamera dan GPS emulator |
| Konfirmasi presensi | Tidak berlaku | Lulus setelah diperbaiki. Muncul hanya setelah server menyatakan berhasil |
| Tinjau izin | Lulus | Lulus, termasuk foto bukti |
| Rekap dan CSV | Lulus, angka keduanya sama | Lulus, termasuk foto, jarak, dan koordinat. CSV sampai lembar berbagi Android |
| Pengingat | Perubahan jadwal dan pembatalan terbaca Anggota | Lulus: terjadwal, berubah, batal, muncul, dan hilang setelah keluar |
| Batas akses dua UKM | 17 percobaan tanpa hak, semuanya ditolak (403) | Citra hanya melihat UKM Basket |
| Cabut akses | Langsung berlaku, rekap lama tetap utuh | Lulus |

Server lulus 26 dari 29 pemeriksaan. Tiga yang gagal adalah temuan 4 sampai 6. Tes otomatis: backend 65 lulus dan 2 dilewati, Flutter 47 lulus.

## Yang harus diselesaikan sebelum review

| No | Temuan | Pemilik |
| --- | --- | --- |
| 1 | Halaman pilih lokasi selalu mengembalikan titik tetap (-6.973210, 107.638400), dan petanya hanya gambar. Form Buat Kegiatan juga terisi data contoh bertanggal 24/10/2026. | Ibnu |
| 2 | Jika pengguna menolak tawaran Location Accuracy dari Google, presensi buntu dengan pesan "Layanan lokasi mati" padahal GPS menyala. Di lingkungan uji, `AndroidSettings(forceLocationManager: true)` menghilangkan masalah ini. | Rifky |
| 3 | Tombol **Keluar dari akun** di Kelola UKM dua kali tidak bereaksi pada uji 19 Desember, lalu selalu berhasil. Penyebab belum diketahui. | Rifky |
| 4 | Akun dari `npm run provision:ukm` belum terverifikasi emailnya, sehingga Pengurus tertahan di layar verifikasi. | Affan |
| 5 | Mendaftar tidak otomatis mengirim email verifikasi. | Affan |
| 6 | Login dibatasi 5 kali per 15 menit per alamat jaringan, termasuk login yang berhasil. Anggota di Wi-Fi yang sama bisa saling memblokir. | Affan |
| 7 | Akun dan data demo yang bisa dipakai ulang belum tersedia. | Affan |

Server pilot harus memakai HTTPS, karena aplikasi menolak mengirim presensi lewat HTTP. Undangan lewat email memerlukan `SMTP_*` dan `APP_URL`.

## Skenario reviewer dari luar kampus

**Belum bisa dijalankan** karena temuan 1, 4, dan 7. Server menolak lokasi palsu, jadi reviewer harus bisa membuat kegiatan di lokasinya sendiri, di UKM demo yang terpisah dari data pilot.

Draf untuk kolom App access. Kredensial diisi langsung di Play Console, jangan disimpan di repositori.

> 1. On the sign-in screen, choose **UKM** and sign in with the demo organizer account.
> 2. Open **Kegiatan**, then **Buat Kegiatan**. Set the location to where you are now and start the attendance window immediately.
> 3. Sign out. Choose **Anggota** and sign in with the demo member account.
> 4. Open **Kegiatan**, select the event, and tap **Hadir**. Allow camera and location access when asked. Please do not use a mock location app, because mock locations are rejected.
> 5. Take a photo and tap **Kirim Presensi Sekarang**.
> 6. Sign in as the organizer again. Open **Rekap** and select the event to see the attendance and share the CSV.

Langkah ini perlu dicoba bersama Rifky di ponsel fisik setelah temuan 1, 2, 4, dan 7 selesai.

## Bukti

| Konfirmasi presensi | Tinjau izin | Rekap dan bukti |
| --- | --- | --- |
| ![Notifikasi konfirmasi presensi](konfirmasi-presensi.png) | ![Tinjau izin](tinjau-izin.png) | ![Bukti presensi di rekap](rekap.png) |

| Bagikan CSV | UKM kedua |
| --- | --- |
| ![Bagikan CSV](bagikan-csv.png) | ![Kelola UKM Basket](ukm-basket.png) |
