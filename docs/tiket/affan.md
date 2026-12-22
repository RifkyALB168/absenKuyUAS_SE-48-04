# Tiket kerja Affan Salim Yuan Utomo

Affan menangani backend bersama, autentikasi, sesi, penyiapan akun Pengurus, dan operasional rilis. Persyaratan mengikuti [PRD revisi tanpa email v1.1](../PRD_absenKuy_v1.0.md). Catatan implementasi awal memakai `main` GitHub `94b7202` dan merupakan riwayat audit, bukan pemeriksaan progres terbaru. [Commit acuan awal](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/commit/94b7202)

## Perubahan tugas pada revisi tanpa email

Dampak langsung dan besar pada AFF-02/03/04/05. Registrasi dan login menggunakan username, registrasi menambahkan NIM, serta AFF-04 menggantikan verifikasi/reset email dengan kode pemulihan pribadi dan bantuan Admin. Layanan SMTP tidak menjadi syarat pilot. Kode UKM permanen dikerjakan Khalifa, berbeda dari kode pemulihan pribadi.

- [ ] Siapkan migrasi akun lama ke username unik tanpa mengganti ID, kata sandi, riwayat, atau keanggotaan aktif. Tangani tabrakan username dan kebutuhan melengkapi NIM. Jangan memakai NIM sebagai bukti tunggal untuk pemulihan.
- [ ] Lepaskan gerbang verifikasi email dan dependensi SMTP dari API, middleware, konfigurasi wajib, serta pemeriksaan kesiapan layanan. Tinjau pula alur penghapusan akun agar pemeriksaan pemilik tidak memerlukan email.
- [ ] Serahkan contoh respons akun baru/lama, status akun, keanggotaan aktif, dan kode error ke Rifky serta Khalifa sebelum integrasi UI. Dokumentasikan strategi pembaruan klien lama.

**Ketergantungan** Daniartha menyediakan desain autentikasi/pemulihan. Khalifa menyediakan kontrak permintaan UKM. **Serah terima utama** kontrak dan data uji ke Rifky, Khalifa, serta Ibnu. Kotak revisi tetap terbuka sampai implementasi dan pengujian revisi tersedia.

## Sudah tersedia

- Express, konfigurasi koneksi MySQL, migrasi awal, serta pemeriksaan kesehatan server dan database.
- Register, login, `/auth/me`, logout di API, dan dasar pemulihan sesi SQLite di Flutter. `/auth/me` saat ini belum menyediakan status verifikasi dan keanggotaan aktif untuk navigasi. [PR #18](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/pull/18)

## AFF-01 — Infrastruktur API, database, dan penyimpanan bukti

- [ ] Verifikasi migrasi dari database kosong. Siapkan dua UKM uji di staging dan cocokkan skema dengan kebutuhan M2, M3, M4, M6, M7, dan S1. Cek unit meter, penyimpanan waktu UTC, respons error, dan pagination bersama PIC endpoint.
- [ ] Pasang rute presensi dan riwayat pada Express bersama Rifky dan Daniartha, lalu integrasikan rute fitur lain saat masing-masing tersedia. Server di commit acuan baru memasang rute autentikasi.
- [ ] Siapkan penyimpanan bukti privat untuk selfie dan izin. Terapkan akses file berdasarkan pemilik rekaman atau hak Pengurus pada UKM terkait dan proses pembersihan file yang gagal dicatat.
- [ ] Siapkan konfigurasi lingkungan tanpa kewajiban SMTP, staging dan produksi HTTPS, pemantauan error, backup database serta bukti, dan prosedur pemulihan. Dokumentasikan URL serta kebutuhan lingkungan untuk tiap PIC.

**Selesai ketika** dua UKM uji tersedia pada server staging yang dapat diakses HP, rute yang sudah diserahkan PIC dapat diuji dari Flutter, dan akses file lintas UKM ditolak. [Server saat ini](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/blob/main/backend/server.mjs)

## AFF-02 — Penyiapan UKM dan akun Pengurus di server (M10)

- [ ] Dokumentasikan proses Admin menambah data UKM, menetapkan username dan kata sandi awal, menyimpan hash kata sandi, lalu menautkan akun Pengurus ke keanggotaan UKM yang tepat. Sediakan alur penyimpanan kode pemulihan Pengurus pada akses awal. Bersama Khalifa, pastikan kode UKM dibuat sekali dan tidak berubah ketika prosedur dijalankan ulang.
- [ ] Uji hasil pembuatan akun dan keanggotaan awal secara konsisten. Catat pelaku dan waktu perubahan akses serta penangguhan. Dokumentasikan cara mengganti Pengurus, mencabut hak, atau menangguhkan akun/UKM.
- [ ] Sepakati data awal UKM dan aturan perubahan akses bersama Khalifa. Siapkan akun uji Pengurus untuk UKM A dan UKM B.

**Selesai ketika** tim internal dapat menyiapkan akun UKM dari prosedur yang terdokumentasi, Pengurus dapat login, dan perubahan hak berlaku pada permintaan berikutnya. **Serahkan** akun uji dan kontrak akses ke [Rifky](rifky.md), [Khalifa](khalifa.md), dan [Ibnu](ibnu.md).

## AFF-03 — Registrasi Anggota, dua pilihan login, dan otorisasi (M1)

- [ ] Pastikan `/auth/register` menerima nama, username unik, NIM, dan kata sandi, serta hanya membuat akun Anggota. Akun baru langsung dapat login tanpa email. Hubungkan form Login berbasis username untuk pilihan **Anggota** dan **UKM**. Server memeriksa status akun dan keanggotaan aktif sebelum memberi akses UKM.
- [ ] Lengkapi `/auth/me` dengan profil, username, NIM, status akun, daftar keanggotaan aktif dan hak per UKM. Status verifikasi email tidak membatasi akses. Permintaan bergabung diambil dari kontrak Khalifa dan tidak dihitung sebagai keanggotaan aktif. Serahkan contoh respons dan kode error ke Rifky dan Khalifa.
- [ ] Sediakan middleware untuk akun aktif dan akses Anggota/Pengurus per UKM. Verifikasi hubungan objek dengan UKM pada permintaan yang dilindungi. Hubungkan logout API ke tindakan keluar di aplikasi. Uji akses pending, ditolak, dan dicabut menggunakan ID objek langsung.

**Selesai ketika** Anggota baru dapat mendaftar dan masuk, pilihan UKM menolak akun tanpa hak Pengurus, akun ditangguhkan kehilangan akses, dan permintaan objek lintas UKM ditolak. **Bersama** [Daniartha](daniartha.md) untuk desain dan [Rifky](rifky.md) untuk routing.

## AFF-04 — Kode pemulihan dan reset kata sandi tanpa email (M1)

- [ ] Buat kode pemulihan pribadi saat registrasi/penyiapan akun. Tampilkan kode mentah hanya saat diterbitkan, simpan hash di server, dan sediakan alur pengguna menyimpannya. Akun lama memperoleh alur pembuatan setelah login dan pembuktian kata sandi.
- [ ] Implementasikan reset menggunakan username, kode pemulihan, dan kata sandi baru. Konsumsi kode dan ubah kata sandi secara atomik, batasi percobaan, dan cegah pemakaian ulang atau dua reset bersamaan. Kode UKM tidak dapat dipakai untuk reset.
- [ ] Cabut seluruh sesi setelah reset. Arahkan ke Login, lalu sediakan kode pemulihan pengganti setelah login berhasil. Penerbitan ulang dari sesi aktif memerlukan kata sandi dan membatalkan kode lama.
- [ ] Dokumentasikan bantuan Admin tanpa UI Admin. Periksa bukti identitas yang sudah dikenal, catat pelaku/alasan/waktu, dan berikan kode sementara sekali pakai dengan kedaluwarsa melalui kanal terverifikasi. Pengurus UKM tidak memiliki hak reset akun anggota. NIM atau username saja tidak cukup.
- [ ] Hubungkan layar Lupa Kata Sandi, simpan kode, dan bantuan dukungan sesuai desain Daniartha. Berikan error generik untuk username/kode salah. Kode, kata sandi, dan token tidak muncul di log.

**Selesai ketika** reset dapat diselesaikan tanpa SMTP, kode sah berhasil sekali, kode salah/terpakai/sementara kedaluwarsa ditolak, kode pengganti menggugurkan kode lama, dan semua sesi sebelum reset ditolak. Uji pula permintaan bersamaan serta bantuan Admin. **Serahkan** kontrak dan akun uji ke Rifky untuk regresi Splash/logout/pengingat.

## AFF-05 — Pemulihan dan pencabutan sesi (S4)

- [ ] Simpan metadata sesi di SQLite dan pindahkan kredensial sesi ke penyimpanan aman Android. Tangani data sesi yang sudah tersimpan pada build sebelumnya.
- [ ] Lengkapi alur validasi dan pembaruan sesi sesuai kontrak autentikasi. Bersihkan sesi setelah logout, pencabutan, atau kedaluwarsa. Bedakan kegagalan jaringan dengan sesi tidak valid.
- [ ] Uji migrasi sesi akun lama yang profilnya berubah dari email ke username. Setelah reset, sesi lama pada perangkat lain ditolak. Pastikan metadata lokal dan pengingat dibersihkan ketika aplikasi menerima penolakan sesi tersebut.
- [ ] Verifikasi tidak ada kata sandi atau token mentah di log. Tes bersama Rifky saat aplikasi dibuka ulang, jaringan terputus, akun ditangguhkan, atau keanggotaan berubah.

**Selesai ketika** sesi sah pulih, sesi yang dicabut kehilangan akses, dan perubahan akses terbaca saat Flutter memvalidasi ulang sesi.

## AFF-06 — Penghapusan akun, retensi, dan dukungan rilis

- [ ] Buat `POST /me/deletion-requests`, halaman permintaan publik, dan proses verifikasi pemilik akun serta penanganan penghapusan data dan bukti. Hubungkan permintaan dari Profil bersama Daniartha.
- [ ] Sepakati jadwal retensi bukti, data lokasi, dan perubahan akses dengan Rifky dan Daniartha. Verifikasi Data safety dan kebijakan privasi memakai pengumpulan serta retensi sebenarnya.
- [ ] Siapkan konfigurasi HTTPS untuk AAB, akun demo Anggota dan UKM, dan data terisolasi untuk skenario reviewer dari luar kampus. Uji bersama Rifky dan Khalifa, lalu serahkan petunjuk berbahasa Inggris untuk bagian App access Play Console. Jaga rahasia server dan kredensial rilis pada penyimpanan tim.

**Selesai ketika** permintaan dari aplikasi dan web dapat diproses sesuai kebijakan, reviewer dapat menjalankan alur demo, dan pengujian staging memiliki data awal yang dapat digunakan ulang.
