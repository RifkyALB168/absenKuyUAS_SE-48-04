# Tiket kerja Daniartha Wikus Nugroho

Daniartha menangani Figma, tema dan komponen bersama, riwayat, penanganan error, skor keaktifan, dan aset listing. Persyaratan mengikuti [PRD v1.2](../PRD_absenKuy_v1.0.md). Audit dokumentasi 22 Desember 2026 memakai `main` pada `5eece34`. Kotak terbuka mencakup revisi dan verifikasi yang belum ditutup, bukan selalu berarti kode awal belum ada.

## Dampak audit pedoman

README kini memuat daftar fitur, package aktual, skenario demo, dan batas implementasi. Bukti video demo menyeluruh belum tersedia, menjadi DAN-06 bersama Rifky. Selain desain revisi tanpa email, DAN-02 perlu menghubungkan endpoint detail riwayat dan DAN-04 masih memerlukan skor yang disepakati. Konfirmasi akun Git yang dipakai, jelaskan komponen/state/error yang dibuat, dan perbarui Progress berdasarkan hasil uji sebenarnya.

## Perubahan tugas pada revisi tanpa email

Dampak langsung pada DAN-01/03/05. Desain login berubah ke username, registrasi memakai nama/username/NIM, dan verifikasi/kirim ulang email dikeluarkan dari alur pilot. Tambahkan simpan kode pemulihan, reset dengan kode pribadi, Gabung UKM dengan kode permanen, status permintaan, serta antrean persetujuan Pengurus. Kode pemulihan pribadi dan kode UKM harus memiliki label serta petunjuk yang berbeda.

**Ketergantungan** kontrak akun/pemulihan dari Affan dan permintaan keanggotaan dari Khalifa. **Serah terima utama** frame dan komponen ke Affan, Khalifa, dan Rifky. Affan/Khalifa tetap memiliki implementasi fitur masing-masing. Riwayat dan skor tetap menjadi tugas Daniartha, dengan regresi tampilan username dan hak akses. Kotak revisi tetap terbuka sampai implementasi dan pengujian revisi tersedia.

## Sudah tersedia

- Tema, UI riwayat/filter/detail, serta API riwayat/foto tersedia. `main_page.dart` memakai `HistoryRemoteDataSource`, bukan repository dummy. Halaman detail masih menerima item list dan belum mengambil ulang lewat endpoint detail.
- Komponen loading, kosong, retry, akses ditolak, offline, dan sesi berakhir digunakan pada fitur aplikasi. Regresi lintas fitur serta tampilan revisi akun masih perlu ditutup.
- Referensi desain autentikasi lama, kegiatan, selfie, riwayat, rekap, dan privasi tersedia di `docs/design` serta Figma. Audit ini tidak menyatakan frame Figma live sudah diperbarui ke alur tanpa email.

## DAN-01 — Revisi Figma untuk alur Anggota dan Pengurus

- [ ] Finalkan Login dengan pilihan **Anggota** dan **UKM** serta username/kata sandi. Registrasi khusus Anggota meminta nama, username, NIM, dan kata sandi. Keluarkan verifikasi/kirim ulang email dari alur pilot. Cocokkan Splash, empat tab Anggota, dan tujuan Kelola UKM dengan Rifky dan Affan.
- [ ] Desain penyimpanan kode pemulihan setelah registrasi/akses awal, penggantian kode dari sesi aktif dengan kata sandi, Lupa Kata Sandi menggunakan username/kode pribadi, serta bantuan dukungan jika keduanya hilang. Kode pengganti dan petunjuk tidak dicampur dengan kode UKM.
- [ ] Finalkan keadaan tanpa UKM, input kode UKM, pratinjau nama UKM sebelum konfirmasi, dan status menunggu/disetujui/ditolak. Kelola UKM memuat kode permanen dengan Salin, daftar permintaan, data identitas, serta keputusan setuju/tolak. Tidak perlu QR, kedaluwarsa kode UKM, atau tombol generate ulang otomatis.
- [ ] Finalkan perpindahan UKM dan pembaruan halaman setelah persetujuan/pencabutan. Keluarkan frame Ajukan UKM, undangan email, dan peninjauan Admin dari rancangan pilot. Tandai frame lama sebagai arsip agar PIC tidak mengikuti alur yang sudah diganti.
- [ ] Lengkapi keadaan sesi habis, akses ditolak, jaringan gagal, dan data kosong. Untuk presensi, cek desain saat izin ditolak, GPS mati, radius atau waktu tidak sesuai, unggah gagal, dan lokasi palsu terdeteksi.
- [ ] Tinjau konsistensi riwayat, detail, rekap, status izin, data peta, dan privasi bersama pemilik fitur. Tandai versi layar pilot agar implementasi memakai referensi yang sama.

**Selesai ketika** tiap PIC dapat mengikuti frame terbaru dari Login hingga hasil presensi dan rekap, termasuk kondisi gagal dan kosong. **Bersama** [Rifky](rifky.md), [Affan](affan.md), [Ibnu](ibnu.md), dan [Khalifa](khalifa.md).

## DAN-02 — Riwayat asli dan akses bukti (M6)

- [ ] Hubungkan Flutter dengan `GET /attendances/me` serta `GET /attendances/:id` melalui sesi yang sah. Gunakan hasil server untuk daftar terbaru, filter, status, dan penyegaran setelah presensi.
- [ ] Perbaiki alur `HistoryCard` menuju `AttendanceDetailPage` agar detail dimuat lewat repository berdasarkan ID. Jangan hanya mengandalkan item list yang dapat usang. Tangani loading, 403/404, jaringan gagal, dan foto yang sudah dibersihkan oleh retensi.
- [ ] Tampilkan kegiatan, UKM, tanggal, status, foto, koordinat, dan jarak pada tampilan yang sesuai. Hubungkan titik peta bersama Ibnu dan status izin dari Khalifa.
- [ ] Pasang modul riwayat/foto bersama Affan dan uji hak pemilik, termasuk permintaan detail atau bukti untuk rekaman akun lain. Samakan perlakuan status penolakan dengan keputusan data presensi di PRD.

**Selesai ketika** satu hasil presensi asli atau izin tampil setelah disegarkan, foto dapat dilihat pemilik, dan akses rekaman akun lain ditolak. **Menunggu** [Affan](affan.md) untuk pemasangan rute, sesi, dan penyimpanan privat serta [Rifky](rifky.md) untuk hasil presensi asli.

## DAN-03 — Penanganan error dan aksesibilitas lintas fitur (M9)

- [ ] Samakan pemetaan error API dan penggunaan komponen umum pada login, kegiatan, presensi, UKM, riwayat, dan rekap bersama PIC. Cakup loading, error kolom, offline, sesi habis, akses ditolak, data kosong, dan coba lagi.
- [ ] Cakup username sudah dipakai, kode UKM salah, UKM nonaktif, permintaan masih menunggu/ditolak, dan kode pemulihan gagal/terpakai. Reset tidak membocorkan keberadaan akun. Jangan menampilkan kode UKM sebagai kode pemulihan.
- [ ] Uji jaringan lambat dan putus. Pertahankan input yang masih relevan. Koordinasikan dengan PIC agar retry setelah timeout tidak menggandakan presensi atau aksi lain yang sudah tersimpan.
- [ ] Uji layar kecil, teks besar, label ikon untuk pembaca layar, kontras, dan informasi status dalam teks. Catat temuan dan perubahan yang dibutuhkan tiap PIC.

**Selesai ketika** pesan menjelaskan tindakan berikutnya, pengguna dapat melanjutkan alur setelah kegagalan yang bisa dipulihkan, dan layar utama dapat dipakai pada ukuran teks yang diperbesar.

## DAN-04 — Skor keaktifan (S3)

- [ ] Sepakati dengan Ibnu dan Khalifa definisi peserta yang berhak, periode, pembilang, penyebut, dan perlakuan izin. Gunakan sumber status dan populasi yang sama dengan rekap.
- [ ] Sambungkan ringkasan skor di Beranda ke data asli. Tampilkan keadaan kosong bila belum ada kegiatan yang dapat dihitung.
- [ ] Bandingkan skor dengan rekap dan status kegiatan menggunakan data uji yang sama.

**Selesai ketika** skor mengikuti aturan yang disepakati dan dapat diverifikasi dari rekap. Jadwalkan setelah rekap berfungsi sesuai prioritas PRD. **Menunggu** [Khalifa](khalifa.md) untuk data rekap dan definisi peserta bersama [Ibnu](ibnu.md).

## DAN-05 — Privasi di Profil dan materi Google Play

- [ ] Finalkan layar privasi dan aksi penghapusan akun di Profil, lalu hubungkan aksi dengan proses Affan. Uji jalur aplikasi dan web publik. Sepakati isi pemberitahuan retensi bersama Affan dan Rifky.
- [ ] Perbarui Profil, petunjuk dukungan, kebijakan privasi, Data safety, dan screenshot agar sesuai penggunaan username/NIM serta pemulihan tanpa pengiriman email. Tinjau data aktual bersama Affan, termasuk data email lama yang sementara dipertahankan untuk migrasi.
- [ ] Siapkan deskripsi, ikon, dan screenshot Anggota serta UKM dengan akun dan data demo. Gunakan aset yang tidak memuat foto, token, atau lokasi pribadi.
- [ ] Siapkan materi rating konten, deklarasi iklan, sasaran pengguna, kebijakan privasi publik, dan Data safety bersama pemilik Play Console. Verifikasi informasi pengumpulan data dengan Affan dan PIC fitur.

**Selesai ketika** materi listing siap dipakai tim rilis, informasi privasi sesuai implementasi, dan permintaan penghapusan dapat dikirim dari Profil. **Bersama** [Affan](affan.md) dan [Rifky](rifky.md).

## DAN-06 — Bukti demo dan dokumentasi UI sesuai pedoman (C.1/C.4, D.7, F)

- [ ] Bersama Rifky, siapkan rekaman demonstrasi aplikasi berjalan yang mencakup navigasi, server/MySQL, file, kamera, peta, notifikasi, serta satu penanganan error. Gunakan data contoh, tampilkan acuan commit, dan jangan merekam kredensial/token pribadi.
- [ ] Lampirkan tautan video yang dapat diakses dosen pada bagian Demo README setelah tersedia, lalu uji aksesnya. Rekaman mentah dan file tes baru tetap lokal. Gambar `docs/design` tetap diberi label referensi desain, bukan screenshot runtime.
- [ ] Periksa UI pada layar kecil, teks besar, input tidak valid, offline, data kosong, serta sesi/akses berakhir. Bedakan hasil yang benar-benar diuji dari rencana, dan serahkan temuan kepada PIC.
- [ ] Cocokkan daftar package dengan kode yang dipakai untuk tema, riwayat, komponen error, dan state management. Dokumentasikan kegunaan bila ada perubahan dependency. Jangan mencantumkan provider peta atau frame lama sebagai implementasi terbaru.
- [ ] Perbarui Progress PRD dengan status DAN-01/02/03/04, kendala, bukti dan langkah berikutnya. Siapkan penjelasan teknis kontribusi sendiri untuk sesi wawancara.

**Selesai ketika** tautan demo dapat dibuka dosen, materi sesuai build yang diperagakan, kasus error utama dicatat, dan dokumen tidak mengklaim fitur target sudah selesai. **Menunggu** AFF-08 untuk server/akun, KHA-07 untuk notifikasi/CSV, RIF-07 untuk perangkat/urutan demo, dan IBN-04 untuk penyelesaian peta.
