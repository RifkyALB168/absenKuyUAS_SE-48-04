# Serah terima backend ke tim

PIC: Affan. Diperiksa 27 Desember 2026 pada `main` @ `5eb6cc1` dengan MariaDB 10.11. Rincian tiap rute ada di [auth.md](auth.md) dan README di folder fitur.

## Alamat dan kebutuhan tiap PIC

- API: `https://api.absenkuy.site`. Periksa `/health` dan `/health/db` sebelum menguji.
- Ini satu-satunya server, jadi masih dipakai bersama untuk uji. Jangan memasukkan data asli.
- Menjalankan aplikasi: `flutter run --dart-define=API_BASE_URL=https://api.absenkuy.site`.

| PIC | Yang dibutuhkan |
| --- | --- |
| Rifky | Akun Anggota dan Pengurus, APK. Akses SSH hanya bila ikut mengurus server. |
| Khalifa | Akun Pengurus UKM A dan B, Kode UKM, dua akun Anggota |
| Ibnu | Akun Pengurus UKM A dan akun Anggota yang sudah disetujui |
| Daniartha | Akun Anggota yang punya riwayat, dan alamat `/hapus-akun` |

Kata sandi dan Kode UKM dibagikan lewat chat pribadi. Backend lokal cukup memakai `.env.example`; tidak ada pengaturan SMTP.

## Contoh respons akun

Semua contoh dari `POST /auth/login`. `GET /auth/me` memakai bentuk `user` dan `memberships` yang sama, ditambah `canManage`.

| Keadaan | HTTP | Isi penting |
| --- | --- | --- |
| Akun baru, belum bergabung | 200 | `nim` terisi, `memberships: []`, `needsRecoveryCode: false` |
| Akun lama hasil migrasi | 200 | `username: "budi_5"`, `nim: null`, `needsRecoveryCode: true` |
| Anggota yang sudah disetujui | 200 | `memberships: [{ "groupId": 3, "groupName": "...", "role": "anggota", "joinedAt": "..." }]` |
| Permintaan masih menunggu atau ditolak | 200 | `memberships` tidak memuat UKM itu. Statusnya di `GET /me/group-join-requests`. |
| Kata sandi salah | 401 | `INVALID_CREDENTIALS` |
| Akun ditangguhkan | 403 | `ACCOUNT_INACTIVE` |
| Memilih UKM tanpa hak Pengurus | 403 | `NOT_PENGURUS` |

`nim: null` berarti pengguna perlu melengkapi NIM lewat `PATCH /auth/me`. `needsRecoveryCode: true` berarti pengguna perlu membuat kode pemulihan. Keduanya tidak menutup akses fitur. Daftar kode error lengkap ada di [auth.md](auth.md#kode-galat).

## Aplikasi versi lama

Backend dan aplikasi diperbarui bersamaan. Backend tidak menyediakan mode kompatibilitas untuk aplikasi berbasis email.

| Yang dilakukan aplikasi lama | Jawaban server |
| --- | --- |
| Login dengan email | `400 VALIDATION_ERROR` |
| Verifikasi email dan lupa kata sandi lewat email | `404` |
| Undangan email | `410 INVITATIONS_REPLACED` dengan petunjuk memakai Kode UKM |

Langkah pembaruan:

1. Beri tahu pemilik akun lama username barunya lewat kanal yang sudah dikenal.
2. Perbarui backend, lalu segera bagikan APK baru.
3. Pengguna memasang APK baru di atas yang lama. Sesi yang masih berlaku tetap masuk. Ini hanya berhasil bila kedua APK ditandatangani kunci yang sama.

## Hasil pemeriksaan kontrak

| Hal | Hasil |
| --- | --- |
| Jarak, radius, akurasi | Semua dalam meter |
| Waktu pada respons | ISO 8601 UTC (akhiran `Z`). Tampilan WIB dihitung di aplikasi. |
| Bentuk sukses | `data`, kecuali `POST /events/:id/attendances` (`id` dan `status` langsung) dan `/health` |
| Bentuk error | Selalu ada `code`. Sebagian error presensi dan validasi kegiatan tidak membawa `message`, jadi aplikasi memilih pesan dari `code`. |
| Rute tidak dikenal | `404` berupa HTML, bukan JSON |
| Pagination | Belum ada. Izin dan permintaan bergabung dibatasi 200 baris. Kegiatan, anggota, riwayat, dan rekap mengirim semua baris. |

Pemeriksaan ini menemukan `joined_at` dari `provision:ukm` dan `seed:test-event --user` tercatat 7 jam lebih awal di server berzona UTC. Skripnya sudah diperbaiki. Data lama tidak diubah karena rekap kegiatan tidak terpengaruh.

**Perlu dikonfirmasi Khalifa, Ibnu, dan Daniartha:** usulan untuk pilot adalah tetap tanpa pagination, karena satu UKM diperkirakan di bawah 200 anggota.

## Data yang dikumpulkan

Bahan untuk kebijakan privasi dan Data safety. Isian akhir di Play Console tetap ditinjau Daniartha dan pemilik akun.

| Data | Dari mana | Masa simpan sekarang |
| --- | --- | --- |
| Nama, username, NIM | Registrasi | Sampai akun dihapus |
| Email | Hanya akun lama sebelum migrasi | Sampai akun dihapus |
| Kata sandi dan kode pemulihan | Registrasi, reset | Hanya hash, sampai akun dihapus atau diganti |
| Lokasi presisi, akurasi, tanda lokasi palsu | Saat presensi | Koordinat dan akurasi 180 hari |
| Foto selfie | Saat presensi | 180 hari |
| Foto bukti izin | Pengajuan izin | 180 hari |
| Jenis dan alasan izin, bisa memuat informasi kesehatan | Pengajuan izin | Sampai akun dihapus |
| Status dan waktu presensi | Presensi, izin | Tetap ada tanpa identitas setelah akun dihapus |
| Catatan perubahan akses | Admin internal | Belum ada batas |

- Akun dihapus 7 hari setelah permintaan. Salinannya di backup server hilang paling lama sekitar 15 hari kemudian.
- Data dikirim lewat HTTPS. Tidak ada iklan atau analitik.
- Pihak lain: `tile.openstreetmap.org` menerima permintaan gambar peta di sekitar titik yang dibuka. Saat Pengurus memilih titik kegiatan, koordinatnya dikirim ke layanan alamat bawaan Android.
- Foto selfie dan bukti hanya bisa dibuka pemiliknya atau Pengurus UKM terkait.

## Keputusan yang masih dibutuhkan

| Keputusan | Usulan Affan | Bersama |
| --- | --- | --- |
| Masa simpan foto dan lokasi | 180 hari, kira-kira satu semester | Rifky, Daniartha |
| Alasan izin setelah 180 hari | Ikut dihapus, karena bisa memuat informasi kesehatan. Kodenya belum dibuat. | Khalifa, Daniartha |
| Masa simpan catatan perubahan akses | 1 tahun. Kodenya belum dibuat. | Rifky, Daniartha |
| Kebijakan privasi publik | Perlu halaman web. Yang ada sekarang hanya `/hapus-akun` dan teks singkat di aplikasi. | Daniartha |
| Data awal UKM dan pergantian Pengurus | Ikuti [kelola-akses.md](kelola-akses.md): nama UKM, satu Pengurus awal, dan minimal satu Pengurus aktif. Permintaan perubahan datang dari Pengurus UKM itu dan dicatat alasannya. | Khalifa |
| Server produksi | Pisahkan dari server uji sebelum memakai data asli | Seluruh tim |

## Data untuk reviewer Play Store

1. Buat UKM terpisah dengan `npm run provision:ukm`, misalnya `Reviewer UKM`. Jangan memakai UKM demo atau UKM asli.
2. Daftarkan satu akun Anggota dari aplikasi, gabungkan dengan Kode UKM itu, lalu setujui.
3. Isi username dan kata sandinya di App access Play Console, bukan di repo.

Radius dan waktu tetap diperiksa server, jadi reviewer perlu membuat kegiatan di lokasinya sendiri. Petunjuk untuk App access:

> No email or phone number is needed. Two accounts are provided: an organizer and a member of the same demo group.
>
> 1. On the login screen, choose **UKM** and sign in with the organizer account. Open **Kegiatan** and create an event. Set the map point to your current location and set the attendance window to include the current time.
> 2. Sign out. Choose **Anggota** and sign in with the member account. Open the event, tap **Hadir**, allow precise location and camera access, then take and submit a selfie.
> 3. Open **Riwayat** to see the attendance record. Sign in again as the organizer and open **Rekap** to see the report.
>
> To request account deletion, open **Profil** in the member account or visit https://api.absenkuy.site/hapus-akun. A recovery code is required; create one from **Profil**. Please do not complete a deletion with the shared accounts.

Petunjuk ini belum diuji dari luar kampus.
