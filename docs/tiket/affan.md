# Tiket kerja Affan Salim Yuan Utomo

Affan menangani backend bersama, autentikasi, sesi, penyiapan akun Pengurus, dan operasional rilis. Persyaratan mengikuti [PRD v1.2](../PRD_absenKuy_v1.0.md). Audit dokumentasi 22 Desember 2026 memakai `main` pada `5eece34`. Implementasi tersedia dan penerimaan yang belum lulus dibedakan. Kotak terbuka mencakup revisi serta verifikasi, bukan selalu berarti kode awal belum ada.

## Status 26 Desember 2026

Implementasi AFF-01 sampai AFF-08 tersedia pada branch `chore/env-example` dan terpasang di `https://api.absenkuy.site`. Kotak yang dicentang sudah memiliki bukti uji. Bukti dan batasnya ada di [Demo dan bukti MySQL](../../backend/docs/demo-dan-bukti-mysql.md). Kotak yang masih terbuka membutuhkan kesepakatan atau serah terima dengan PIC lain, atau uji yang belum dilakukan:

- **AFF-01:** pemeriksaan pagination bersama PIC endpoint, dan pemisahan server produksi dari server uji.
- **AFF-02:** kesepakatan aturan akses dengan Khalifa.
- **AFF-05:** akun ditangguhkan, keanggotaan berubah, dan jaringan terputus sudah lulus di HP Affan. Tinggal diulang oleh Rifky.
- **AFF-06:** kesepakatan retensi, Data safety, akun reviewer, dan AAB rilis.

Kontrak, data yang dikumpulkan, dan usulan keputusannya ada di [Serah terima backend](../../backend/docs/serah-terima.md).

Bagian audit di bawah dipertahankan sebagai catatan kondisi 22 Desember 2026.

## Tindak lanjut penerapan setelah audit 27 Desember 2026

Perbaikan bersama Rifky menyelaraskan NIM dengan PRD: username tetap unik,
NIM boleh sama antar akun, dan format NIM 3–30 karakter tanpa spasi dipakai
pada registrasi, pelengkapan profil, serta provisioning Pengurus. Perubahan
schema ada pada `014_allow_shared_nim.sql`; migrasi 001–013 tidak diubah.
Integrasi klien juga memperbaiki persistensi Tetap masuk, filter kegiatan,
Login teks besar, serta pembersihan pengingat dan cache CSV saat sesi berakhir.

Pengujian lokal mencatat 182 tes backend pada MySQL tanpa gagal/skip,
20 tes batas kredensial, 5 pemeriksaan migrasi, 3 pemeriksaan provisioning,
dan 97 tes Flutter lulus. Notifikasi/CSV/sesi diuji pada emulator, dan AAB
kunci uji lulus pemeriksaan paket serta runtime x86_64 16 KB. Tes tambahan,
log, kredensial dan artefak biner tetap lokal. Hasil ini belum membuktikan
penerapan pada MariaDB server atau seluruh penerimaan HP fisik.

Tugas Affan yang perlu ditutup:

1. [ ] Tinjau dan gunakan revision perbaikan yang sudah tersedia di repository.
   Pastikan kode autentikasi dan migrasi 014 diterapkan sebagai satu perubahan.
2. [ ] Backup database dan foto bukti, lalu pastikan arsip dapat dipulihkan
   ke database terpisah. Database aktif tetap dipertahankan.
3. [ ] Uji migrasi 014 pada salinan MariaDB server. Bandingkan akun, sesi,
   keanggotaan dan presensi sebelum/sesudah; buktikan NIM sama dapat dipakai
   dua username berbeda dan username duplikat tetap ditolak.
4. [ ] Deploy backend sesuai [panduan operasional](../../backend/docs/operasional-server.md):
   perbarui kode yang ditinjau, `npm ci --omit=dev`, `npm run migrate`,
   lalu restart `absenkuy-backend`. Berhenti jika ada langkah gagal.
5. [ ] Verifikasi health API/database, registrasi, login Anggota/Pengurus,
   validasi NIM, presensi, foto privat, riwayat, rekap/CSV dan penolakan
   akses antar-UKM memakai data uji yang disepakati.
6. [ ] Periksa cron dan hasil terakhir backup, retensi bukti, penghapusan
   akun serta health monitoring. Sertakan bukti eksekusi yang berhasil;
   keberadaan konfigurasi saja belum menutup tugas ini.
7. [ ] Bersama tim, siapkan akun/data reviewer Anggota dan Pengurus yang
   terisolasi serta petunjuk App access. Bagikan kredensial secara privat.
8. [ ] Jika Rifky membantu administrasi server, tambahkan public key SSH
   miliknya. Jangan mengirim private key, `.env`, atau password database
   ke repository/grup. Laptop Rifky belum memiliki kunci SSH server yang sesuai.

**Serah terima:** catat commit yang benar-benar terpasang, migrasi terakhir,
status layanan, hasil verifikasi, dan pekerjaan yang masih memerlukan HP
atau keputusan rilis tim. Pengujian HP, ARM64 16 KB, profil performa, serta
latihan/rekaman demo tetap dikoordinasikan bersama Rifky dan PIC terkait.

## Dampak audit pedoman

Temuan utama Affan adalah pencampuran HTTP/JSON dan model data pada domain autentikasi, bukti migrasi/operasi MySQL yang belum ditutup, serta panduan backend yang sebelumnya usang. Panduan instalasi dan migrasi sudah diperbarui pada revisi dokumen ini. AFF-07/AFF-08 tetap memerlukan perubahan implementasi atau bukti runtime. Konfirmasi akun Git yang dipakai dan jelaskan kontribusi serta package autentikasi/backend saat wawancara.

## Perubahan tugas pada revisi tanpa email

Dampak langsung dan besar pada AFF-02/03/04/05. Registrasi dan login menggunakan username, registrasi menambahkan NIM, serta AFF-04 menggantikan verifikasi/reset email dengan kode pemulihan pribadi dan bantuan Admin. Layanan SMTP tidak menjadi syarat pilot. Kode UKM permanen dikerjakan Khalifa, berbeda dari kode pemulihan pribadi.

- [x] Siapkan migrasi akun lama ke username unik tanpa mengganti ID, kata sandi, riwayat, atau keanggotaan aktif. Tangani tabrakan username dan kebutuhan melengkapi NIM. Jangan memakai NIM sebagai bukti tunggal untuk pemulihan.
- [x] Lepaskan gerbang verifikasi email dan dependensi SMTP dari API, middleware, konfigurasi wajib, serta pemeriksaan kesiapan layanan. Tinjau pula alur penghapusan akun agar pemeriksaan pemilik tidak memerlukan email.
- [x] Serahkan contoh respons akun baru/lama, status akun, keanggotaan aktif, dan kode error ke Rifky serta Khalifa sebelum integrasi UI. Dokumentasikan strategi pembaruan klien lama.

**Ketergantungan** Daniartha menyediakan desain autentikasi/pemulihan. Khalifa menyediakan kontrak permintaan UKM. **Serah terima utama** kontrak dan data uji ke Rifky, Khalifa, serta Ibnu. Kotak revisi tetap terbuka sampai implementasi dan pengujian revisi tersedia.

## Sudah tersedia

- Express, pool MySQL, sembilan file migrasi, penyimpanan bukti, serta pemeriksaan kesehatan server/database. `server.mjs` sudah memasang autentikasi, UKM, kegiatan, presensi, riwayat, rekap, izin, dan penghapusan akun.
- Register/login email, `/auth/me` dengan status verifikasi dan keanggotaan, logout, serta penyimpanan sesi SQLite/token aman tersedia. Revisi username/NIM, pemulihan pribadi, dan pelepasan email belum tersedia pada acuan audit.

## AFF-01 — Infrastruktur API, database, dan penyimpanan bukti

- [ ] Verifikasi migrasi dari database kosong. Siapkan dua UKM uji di staging dan cocokkan skema dengan kebutuhan M2, M3, M4, M6, M7, dan S1. Cek unit meter, penyimpanan waktu UTC, respons error, dan pagination bersama PIC endpoint.
- [x] Verifikasi integrasi rute presensi, riwayat, dan fitur lain yang sudah dipasang pada Express. Buktikan permintaan dari HP sampai MySQL bersama PIC, termasuk hasil error dan pembacaan foto bukti.
- [x] Siapkan penyimpanan bukti privat untuk selfie dan izin. Terapkan akses file berdasarkan pemilik rekaman atau hak Pengurus pada UKM terkait dan proses pembersihan file yang gagal dicatat.
- [ ] Siapkan konfigurasi lingkungan tanpa kewajiban SMTP, staging dan produksi HTTPS, pemantauan error, backup database serta bukti, dan prosedur pemulihan. Dokumentasikan URL serta kebutuhan lingkungan untuk tiap PIC.

**Selesai ketika** dua UKM uji tersedia pada server staging yang dapat diakses HP, rute yang sudah diserahkan PIC dapat diuji dari Flutter, dan akses file lintas UKM ditolak. [Server saat ini](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/blob/main/backend/server.mjs)

## AFF-02 — Penyiapan UKM dan akun Pengurus di server (M10)

- [x] Dokumentasikan proses Admin menambah data UKM, menetapkan username dan kata sandi awal, menyimpan hash kata sandi, lalu menautkan akun Pengurus ke keanggotaan UKM yang tepat. Sediakan alur penyimpanan kode pemulihan Pengurus pada akses awal. Bersama Khalifa, pastikan kode UKM dibuat sekali dan tidak berubah ketika prosedur dijalankan ulang.
- [x] Uji hasil pembuatan akun dan keanggotaan awal secara konsisten. Catat pelaku dan waktu perubahan akses serta penangguhan. Dokumentasikan cara mengganti Pengurus, mencabut hak, atau menangguhkan akun/UKM.
- [ ] Sepakati data awal UKM dan aturan perubahan akses bersama Khalifa. Siapkan akun uji Pengurus untuk UKM A dan UKM B.

**Selesai ketika** tim internal dapat menyiapkan akun UKM dari prosedur yang terdokumentasi, Pengurus dapat login, dan perubahan hak berlaku pada permintaan berikutnya. **Serahkan** akun uji dan kontrak akses ke [Rifky](rifky.md), [Khalifa](khalifa.md), dan [Ibnu](ibnu.md).

## AFF-03 — Registrasi Anggota, dua pilihan login, dan otorisasi (M1)

- [x] Pastikan `/auth/register` menerima nama, username unik, NIM, dan kata sandi, serta hanya membuat akun Anggota. Akun baru langsung dapat login tanpa email. Hubungkan form Login berbasis username untuk pilihan **Anggota** dan **UKM**. Server memeriksa status akun dan keanggotaan aktif sebelum memberi akses UKM.
- [x] Lengkapi `/auth/me` dengan profil, username, NIM, status akun, daftar keanggotaan aktif dan hak per UKM. Status verifikasi email tidak membatasi akses. Permintaan bergabung diambil dari kontrak Khalifa dan tidak dihitung sebagai keanggotaan aktif. Serahkan contoh respons dan kode error ke Rifky dan Khalifa.
- [x] Sediakan middleware untuk akun aktif dan akses Anggota/Pengurus per UKM. Verifikasi hubungan objek dengan UKM pada permintaan yang dilindungi. Hubungkan logout API ke tindakan keluar di aplikasi. Uji akses pending, ditolak, dan dicabut menggunakan ID objek langsung.

**Selesai ketika** Anggota baru dapat mendaftar dan masuk, pilihan UKM menolak akun tanpa hak Pengurus, akun ditangguhkan kehilangan akses, dan permintaan objek lintas UKM ditolak. **Bersama** [Daniartha](daniartha.md) untuk desain dan [Rifky](rifky.md) untuk routing.

## AFF-04 — Kode pemulihan dan reset kata sandi tanpa email (M1)

- [x] Buat kode pemulihan pribadi saat registrasi/penyiapan akun. Tampilkan kode mentah hanya saat diterbitkan, simpan hash di server, dan sediakan alur pengguna menyimpannya. Akun lama memperoleh alur pembuatan setelah login dan pembuktian kata sandi.
- [x] Implementasikan reset menggunakan username, kode pemulihan, dan kata sandi baru. Konsumsi kode dan ubah kata sandi secara atomik, batasi percobaan, dan cegah pemakaian ulang atau dua reset bersamaan. Kode UKM tidak dapat dipakai untuk reset.
- [x] Cabut seluruh sesi setelah reset. Arahkan ke Login, lalu sediakan kode pemulihan pengganti setelah login berhasil. Penerbitan ulang dari sesi aktif memerlukan kata sandi dan membatalkan kode lama.
- [x] Dokumentasikan bantuan Admin tanpa UI Admin. Periksa bukti identitas yang sudah dikenal, catat pelaku/alasan/waktu, dan berikan kode sementara sekali pakai dengan kedaluwarsa melalui kanal terverifikasi. Pengurus UKM tidak memiliki hak reset akun anggota. NIM atau username saja tidak cukup.
- [x] Perbarui atau hentikan penggunaan script reset lama pada alur baru. `scripts/reset-user-password.mjs` saat audit hanya mengganti hash dan waktu kata sandi, belum mencabut baris sesi aktif. Pastikan reset operasional juga mengikuti pemeriksaan identitas, audit, dan pencabutan seluruh sesi sesuai PRD.
- [x] Hubungkan layar Lupa Kata Sandi, simpan kode, dan bantuan dukungan sesuai desain Daniartha. Berikan error generik untuk username/kode salah. Kode, kata sandi, dan token tidak muncul di log.

**Selesai ketika** reset dapat diselesaikan tanpa SMTP, kode sah berhasil sekali, kode salah/terpakai/sementara kedaluwarsa ditolak, kode pengganti menggugurkan kode lama, dan semua sesi sebelum reset ditolak. Uji pula permintaan bersamaan serta bantuan Admin. **Serahkan** kontrak dan akun uji ke Rifky untuk regresi Splash/logout/pengingat.

## AFF-05 — Pemulihan dan pencabutan sesi (S4)

- [x] Simpan metadata sesi di SQLite dan pindahkan kredensial sesi ke penyimpanan aman Android. Tangani data sesi yang sudah tersimpan pada build sebelumnya.
- [x] Lengkapi alur validasi dan pembaruan sesi sesuai kontrak autentikasi. Bersihkan sesi setelah logout, pencabutan, atau kedaluwarsa. Bedakan kegagalan jaringan dengan sesi tidak valid.
- [x] Uji migrasi sesi akun lama yang profilnya berubah dari email ke username. Setelah reset, sesi lama pada perangkat lain ditolak. Pastikan metadata lokal dan pengingat dibersihkan ketika aplikasi menerima penolakan sesi tersebut.
- [ ] Verifikasi tidak ada kata sandi atau token mentah di log. Tes bersama Rifky saat aplikasi dibuka ulang, jaringan terputus, akun ditangguhkan, atau keanggotaan berubah.

**Selesai ketika** sesi sah pulih, sesi yang dicabut kehilangan akses, dan perubahan akses terbaca saat Flutter memvalidasi ulang sesi.

## AFF-06 — Penghapusan akun, retensi, dan dukungan rilis

- [x] Buat `POST /me/deletion-requests`, halaman permintaan publik, dan proses verifikasi pemilik akun serta penanganan penghapusan data dan bukti. Hubungkan permintaan dari Profil bersama Daniartha.
- [ ] Sepakati jadwal retensi bukti, data lokasi, dan perubahan akses dengan Rifky dan Daniartha. Verifikasi Data safety dan kebijakan privasi memakai pengumpulan serta retensi sebenarnya.
- [ ] Siapkan konfigurasi HTTPS untuk AAB, akun demo Anggota dan UKM, dan data terisolasi untuk skenario reviewer dari luar kampus. Uji bersama Rifky dan Khalifa, lalu serahkan petunjuk berbahasa Inggris untuk bagian App access Play Console. Jaga rahasia server dan kredensial rilis pada penyimpanan tim.

**Selesai ketika** permintaan dari aplikasi dan web dapat diproses sesuai kebijakan, reviewer dapat menjalankan alur demo, dan pengujian staging memiliki data awal yang dapat digunakan ulang.

## AFF-07 — Konsistensi Clean Architecture autentikasi (C.1, H.2)

- [x] Pisahkan kontrak repository dan entity domain dari implementasi HTTP/JSON. `auth/domain/repositories/auth_repository.dart` saat audit masih mengimpor `http` dan `data/models/user_model.dart` serta melakukan request langsung.
- [x] Pindahkan request, parsing respons, dan model transport ke layer data. Tinjau pula `auth/domain/services/session_service.dart` yang bergantung pada model data. Hindari mengubah perilaku sesi bersamaan tanpa pengujian regresi yang jelas.
- [x] Pertahankan injeksi repository/storage agar login dan pengarah sesi dapat diuji. Koordinasikan pembaruan kontrak dengan Rifky dan perubahan username/pemulihan AFF-03/04.
- [x] Uji login Anggota/UKM, restore, logout, offline, token dicabut/reset, akses presensi, dan pembersihan pengingat. Catat hasil beserta commit dan batasnya. File tes baru tetap lokal.

**Selesai ketika** domain tidak lagi bergantung pada implementasi HTTP atau model data autentikasi, state management tetap jelas, dan regresi tidak merusak alur utama. **Bersama** Rifky untuk sesi dan PIC lain untuk akses API.

## AFF-08 — Bukti MySQL dan lingkungan demo (D.2/D.3, F)

- [x] Jalankan langkah [panduan backend](../../backend/README.md) dari database MySQL kosong. Periksa seluruh migrasi berurutan dan dokumentasikan prosedur database lama tanpa menjalankan ulang `ALTER TABLE` secara buta.
- [x] Siapkan dua UKM, akun Pengurus/Anggota, serta API yang bisa diakses HP. Buktikan `/health`, `/health/db`, API fitur, unggah/baca foto, dan penolakan akses lintas UKM. Untuk demo kelas server lokal dapat digunakan, sementara staging HTTPS tetap target rilis.
- [x] Jalankan mode tes MySQL sebenarnya, termasuk kasus duplikasi registrasi dan keputusan bersamaan yang bisa dilewati oleh mode harness. Catat tanggal, commit, jumlah lulus/gagal/skip, serta database yang digunakan.
- [x] Serahkan akun demo secara privat dan instruksi menjalankan server kepada tim. Kredensial, `.env`, database uji, file tes baru, serta log tetap lokal. Simulasi atau seed administratif diberi label dan tidak menggantikan bukti fitur baru.
- [x] Bersama Khalifa, revisi skema/profil/CSV yang masih memakai email sesudah migrasi username. Pertahankan ID akun, riwayat, dan keanggotaan aktif.

**Selesai ketika** tim dapat mengulangi persiapan demo dari panduan, aplikasi berkomunikasi dengan MySQL nyata, dan bukti hasil tersedia untuk RIF-07. Panduan yang sudah ditulis tidak otomatis menutup pengujian ini.
