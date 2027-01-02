# Persiapan rilis Android dan demo absenKuy

Panduan kerja RIF-06/RIF-07. Gunakan APK bertanda tangan untuk demo langsung di HP. Siapkan AAB dengan upload key resmi ketika tim siap memasukkan build ke Play Console.

## Build Android

- Konfigurasi sekarang memakai application ID `com.presensiorganisasi.absenkuy` dan versi dasar `1.0.0+1`. Pakai application ID yang disepakati tim sebelum membuat entri Play Console. Untuk pengajuan, pilih `versionCode` yang lebih tinggi dari versi yang sudah pernah diunggah.
- Pakai `https://api.absenkuy.site` untuk APK demo apabila Affan mengonfirmasi lingkungan dan datanya siap. Untuk rilis, isi URL HTTPS yang disepakati tim karena nilainya ditanam saat build. Periksa `/health` dan `/health/db` dari jaringan yang akan dipakai HP.
- Siapkan `mobile/android/key.properties` secara lokal dengan properti `storeFile`, `storePassword`, `keyAlias`, dan `keyPassword`. Path `storeFile` relatif terhadap folder `mobile/android` atau absolut. Jika memakai path absolut di Windows, gunakan garis miring `/`. Simpan keystore dan kata sandinya di penyimpanan privat tim.
- Untuk APK dengan tanda tangan berbeda dari aplikasi yang sudah terpasang, sediakan HP atau profil Android khusus demo. Android memerlukan tanda tangan yang cocok untuk menimpa instalasi yang sudah ada.

Contoh PowerShell dari root repository. Tentukan URL, nama versi, dan nomor versi sesuai peruntukan build.

```powershell
cd mobile
$apiBaseUrl = 'https://api.absenkuy.site'
$versionName = '1.0.0'
$versionCode = 1
flutter pub get
flutter build appbundle --release "--dart-define=API_BASE_URL=$apiBaseUrl" "--build-name=$versionName" "--build-number=$versionCode"
flutter build apk --release "--dart-define=API_BASE_URL=$apiBaseUrl" "--build-name=$versionName" "--build-number=$versionCode"
```

AAB dihasilkan di `mobile/build/app/outputs/bundle/release/app-release.aab`. Dari perintah APK di atas, gunakan `mobile/build/app/outputs/flutter-apk/app-release.apk`. Catat hash sumber, status perubahan lokal, URL API, versi, sidik jari sertifikat, dan SHA-256 masing-masing artefak. Arsipkan APK/AAB dan log build secara lokal.

Periksa struktur AAB dengan `bundletool validate`, tanda tangan AAB dengan `jarsigner -verify`, serta tanda tangan APK dengan `apksigner verify --print-certs`. Baca application ID, versi, dan target SDK dari manifest hasil build. Cek `PAGE_ALIGNMENT_16K` melalui `bundletool dump config` dan alignment APK dengan `zipalign -c -P 16 -v 4`. Konfirmasi aturan target SDK yang berlaku saat unggah. Runtime ARM64 16 KB dan pengujian alur rilis dikerjakan pada tahap penerimaan. [Target API Play](https://developer.android.com/google/play/requirements/target-sdk) · [Panduan Android 16 KB](https://developer.android.com/guide/practices/page-sizes)

## Persiapan demo kelas

| PIC | Siapkan sebelum presentasi |
| --- | --- |
| Rifky | Dua HP atau satu HP dan emulator dengan APK demo yang sama, plus satu HP fisik untuk GPS dan kamera. Pastikan izin lokasi presisi, kamera, dan notifikasi dapat ditampilkan. |
| Affan | Server HTTPS dan MySQL siap sebelum demo. Sediakan dua UKM, dua Pengurus, satu Anggota tanpa UKM untuk alur bergabung, dan akun cadangan yang sudah disetujui. Bagikan akses secara privat. |
| Khalifa | Siapkan kode UKM A dan antrean permintaan pada perangkat Pengurus. Siapkan rekap dan ekspor CSV. Gunakan notifikasi konfirmasi setelah submit jika jadwal pengingat tidak cocok dengan durasi presentasi. |
| Ibnu | Cek lokasi demonstrasi, radius, serta jendela presensi. Siapkan satu kegiatan cadangan yang belum dipresensi oleh akun Anggota cadangan. |
| Daniartha | Siapkan rekaman melalui dua layar, nama kegiatan yang sama untuk riwayat/rekap, satu contoh error yang aman, serta catatan acuan build. Rapikan bagian yang menampilkan kredensial, NIM, foto, atau koordinat pribadi sebelum membagikan rekaman. |

Untuk menyiapkan data pada lingkungan demo baru, ikuti [panduan demo MySQL](../backend/docs/demo-dan-bukti-mysql.md). Pakai Kode UKM yang dibagikan Pengurus untuk langkah bergabung. Pakai kode pemulihan pribadi hanya pada alur pemulihan yang direncanakan terpisah.

### Urutan pemaparan dan demo 10 menit

| Waktu | PIC dan tindakan | Bukti yang ditunjukkan |
| --- | --- | --- |
| 00:00–00:45 | Rifky memperkenalkan masalah absensi UKM dan menampilkan versi build APK. | Tujuan aplikasi dan acuan build yang didemokan. |
| 00:45–02:05 | Affan masuk sebagai Anggota. Khalifa memperlihatkan Kelola UKM di perangkat kedua. Anggota mengirim permintaan lewat kode, melihat status menunggu, lalu Pengurus menyetujui. Segarkan Beranda Anggota. | Navigasi dua peran dan perubahan akses dari API/MySQL (D.1, D.2, D.3). |
| 02:05–03:40 | Ibnu menyimpan kegiatan UKM A dengan titik OpenStreetMap dan radius. Buka ulang detail dari daftar Anggota setelah segarkan. | Titik, radius, dan jadwal dibaca kembali dari server (D.2, D.3, D.8). |
| 03:40–06:05 | Rifky menekan **Hadir**, membaca jarak dan akurasi, mengambil selfie, membuka pratinjau dan mengirim. Khalifa menunjukkan notifikasi konfirmasi ketika server menerima presensi. | Kamera, file sementara, perubahan state, serta notifikasi hasil server (D.4, D.5, D.6, D.9). |
| 06:05–07:50 | Daniartha membuka Riwayat dan Detail Presensi. Khalifa membuka Rekap untuk kegiatan yang sama lalu menampilkan lembar berbagi CSV. | Nama kegiatan, peserta, dan status konsisten pada riwayat, rekap, serta file (D.2–D.4). |
| 07:50–09:00 | Daniartha memperlihatkan kode dengan format salah di alur Gabung UKM tanpa mengirim permintaan. Tunjukkan bahwa pengguna bisa memperbaiki isian. | Validasi input dan pemulihan dari error (D.7). |
| 09:00–10:00 | Affan dan Rifky menunjukkan logout dan buka ulang menuju Login, lalu menutup demo. | Navigasi dan akhir sesi (D.1, D.6). |

Gunakan 5 menit berikutnya untuk tanya jawab. Affan menjelaskan sesi dan MySQL, Khalifa menjelaskan persetujuan dan notifikasi, Ibnu menjelaskan simpan/baca koordinat, Daniartha menjelaskan state riwayat serta error, dan Rifky menjelaskan alur lokasi → selfie → submit serta percobaan ulang dengan ID permintaan yang sama.

Jika data atau jaringan menghambat demo langsung, gunakan hasil server yang sudah direkam dari skenario yang sama. Sebutkan kapan dan pada build mana rekaman dibuat. Jika pengiriman tidak memberi kepastian, gunakan aksi **Coba Kirim Lagi** pada formulir yang sama.

## Keputusan yang perlu disepakati tim

| Keputusan | PIC pengambil keputusan | Hasil yang diperlukan |
| --- | --- | --- |
| Kepemilikan rilis | Tim dan pemilik Play Console | Akun pemilik, application ID, upload key resmi serta pengelola cadangannya, Play App Signing, nomor versi pertama, dan jalur uji yang berlaku untuk akun. [Persyaratan testing akun personal baru](https://support.google.com/googleplay/android-developer/answer/14151465) |
| Lingkungan dan akses reviewer | Affan, Khalifa, Rifky | URL rilis, akun Anggota/Pengurus yang dapat dipakai kembali, data reviewer terpisah, dan cara menjalankan alur geofence dari luar kampus. Gunakan kegiatan reviewer di lokasi yang bisa dijangkau atau alur Pengurus untuk membuat kegiatan uji di lokasi reviewer dengan dua akun. Validasi radius dan waktu tetap berlaku. [Persyaratan akses reviewer](https://support.google.com/googleplay/android-developer/answer/15748846) |
| Privasi dan cakupan rilis | Affan, Daniartha, pemilik Play Console | Fitur S1–S3 yang masuk build pertama, URL kebijakan privasi dan penghapusan akun, retensi foto/lokasi, serta isian Data safety berdasarkan perilaku server. |
| Jadwal, lokasi, dan bukti demo | Rifky, Ibnu, Daniartha, seluruh tim | Waktu dan lokasi, HP yang dipakai, pembagian peran, tautan rekaman yang dapat dibuka dosen, serta tanggal dan bukti LMS dari kelas. |

### Draf instruksi App access untuk dilengkapi setelah data reviewer tersedia

> Choose **Anggota** (Member) on the sign-in screen and use the member demo credentials supplied in Play Console. The demo member is already approved in the reviewer group. Open **Kegiatan** (Events), select the reviewer event, and use **Hadir** (Check in) when the event window is open and the device is inside the displayed radius. Allow precise location and camera access, capture a selfie, and submit. Open **Riwayat** (History) to see the result.
>
> Sign out. Choose **UKM** (Organizer) and use the organizer demo credentials supplied in Play Console. From **Kelola UKM**, open **Kegiatan** to manage events or **Rekap** to view attendance and export CSV.

Lengkapi petunjuk dengan nama UKM/kegiatan serta langkah menyiapkan kegiatan sesuai lokasi reviewer yang disetujui. Uji kedua akun dari jaringan di luar kampus sebelum petunjuk dipakai untuk review.
