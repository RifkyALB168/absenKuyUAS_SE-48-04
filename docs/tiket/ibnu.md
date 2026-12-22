# Tiket kerja Ibnu Hafidz

Ibnu menangani kegiatan dan peta. Persyaratan mengikuti [PRD v1.2](../PRD_absenKuy_v1.0.md). Audit dokumentasi 22 Desember 2026 memakai `main` pada `5eece34`. Kotak terbuka mencakup revisi dan penerimaan yang belum ditutup, bukan selalu berarti implementasi awal belum ada.

## Dampak audit pedoman

Temuan utama Ibnu adalah perbedaan provider peta. Pedoman D.8/H.1 menyebut Google Maps, sementara kode menggunakan OpenStreetMap melalui `flutter_map`. IBN-04 wajib menyelesaikan persetujuan dosen atau penggantian provider jika alternatif ditolak, beserta bukti simpan/baca ulang koordinat. Konfirmasi akun Git yang dipakai dan jelaskan kontribusi kegiatan/peta, package, serta validasi sendiri saat wawancara.

## Perubahan tugas pada revisi tanpa email

Dampak pada integrasi dan regresi IBN-01/03. Kegiatan dan peta memakai keanggotaan aktif setelah persetujuan Pengurus. Memiliki kode atau permintaan pending tidak memberi akses data UKM. Logika koordinat, radius, dan jadwal tetap mengikuti kontrak kegiatan sebelumnya.

- [ ] Perbarui konteks UKM setelah permintaan disetujui atau akses dicabut. Anggota tanpa UKM/pending mendapat keadaan kosong yang sesuai, tanpa data kegiatan atau marker UKM yang belum boleh diakses.
- [ ] Uji akun pending/rejected terhadap daftar, detail, dan ID kegiatan langsung. Uji pula akses titik rekap/riwayat sesuai hak pemilik/Pengurus, dengan dua UKM dan akun berbasis username.
- [ ] Pastikan persetujuan baru tidak membuat duplikat kegiatan/pengingat, serta migrasi akun lama tetap menampilkan kegiatan dan riwayat dengan ID yang sama. Serahkan jadwal/status terbaru ke Khalifa.

**Ketergantungan** Affan menyediakan middleware/status akun dan staging, Khalifa menyediakan keanggotaan setelah persetujuan, Rifky mengintegrasikan navigasi. Ibnu tidak perlu mengambil alih autentikasi, kode UKM, atau pemulihan akun. Kotak revisi tetap terbuka sampai implementasi dan pengujian revisi tersedia.

## Sudah tersedia

- UI dan API list/detail/create/update/cancel kegiatan sudah tersedia, dengan repository, migrasi `events`, jadwal, radius, dan alamat. Data contoh masih ada di sumber, tetapi tidak dijadikan bukti alur API selesai.
- Pemilih titik, lingkaran radius, serta peta detail/rekap/riwayat menggunakan `GeofenceMapPreview` berbasis OpenStreetMap. Kesesuaian penyebutan Google Maps belum ditutup.

## IBN-01 — Kontrak, API, dan manajemen kegiatan per UKM (M3)

- [ ] Sepakati kontrak ID kegiatan/UKM, judul, deskripsi, alamat, koordinat, radius meter, jadwal kegiatan, jendela presensi UTC, status, dan pencipta. Cocokkan migrasi dengan kebutuhan form serta presensi bersama Affan. Serahkan contoh payload ke Rifky sejak awal agar integrasi bisa berjalan paralel.
- [ ] Implementasikan dan sambungkan `GET/POST /groups/:id/events` serta `GET/PATCH /events/:id`. Hubungkan daftar dan detail dengan UKM aktif, termasuk data yang tampil di Beranda. Tampilkan aksi buat, ubah, dan batalkan bagi Pengurus UKM terkait.
- [ ] Validasi radius minimum 30 meter dan waktu tutup setelah waktu buka. Minta konfirmasi saat membatalkan. Pastikan perubahan jadwal/status tersedia saat sinkronisasi dan serahkan datanya ke Khalifa untuk pengingat.
- [ ] Uji Pengurus UKM A membuat kegiatan yang tampil untuk Anggota UKM A. Uji perlindungan akses baca, buat, ubah dan batal dari akun yang tidak punya hak pada UKM tersebut.

**Selesai ketika** kegiatan asli dari API tampil di Flutter, dapat dipakai oleh tombol Hadir dan notifikasi, serta perubahan status tercermin setelah penyegaran. **Menunggu** [Affan](affan.md) untuk middleware dan staging serta [Khalifa](khalifa.md) untuk konteks UKM dan keanggotaan. **Serahkan** data detail ke [Rifky](rifky.md).

## IBN-02 — Pemilihan lokasi dan peta detail kegiatan (M5)

- [ ] Selesaikan keputusan provider melalui IBN-04. Implementasi OpenStreetMap sudah ada. Jika dosen tidak menyetujui alternatif, hubungkan pemilih lokasi dan detail ke Google Maps. Simpan koordinat pilihan serta tampilkan marker/radius sesuai nilai server.
- [ ] Isi alamat dengan hasil geocoding. Tampilkan koordinat saat alamat tidak dapat ditemukan. Pastikan form memakai radius yang sama dengan detail dan alur presensi.
- [ ] Uji perubahan titik/radius dan akurasi tampilan terhadap data tersimpan. Koordinasikan konfigurasi Maps antarlingkungan bersama Affan.

**Selesai ketika** marker, lingkaran, alamat atau koordinat pengganti, dan nilai radius pada detail sesuai dengan data kegiatan yang diterima Rifky.

## IBN-03 — Peta rekap Pengurus dan detail riwayat (M5, M6, M7)

- [ ] Tampilkan titik presensi peserta yang dikembalikan API rekap Khalifa. Pastikan pin dan detail lokasi sesuai record dan hanya tersedia bagi Pengurus yang berhak.
- [ ] Siapkan tampilan titik presensi di detail Riwayat bersama Daniartha. Gunakan data rekaman milik akun yang sedang masuk.
- [ ] Sepakati bersama Daniartha dan Khalifa siapa yang masuk populasi kegiatan serta bagaimana izin dihitung di rekap dan skor. Uji akses rekap/titik bersama Khalifa dan Affan menggunakan dua UKM.

**Selesai ketika** koordinat yang tercatat tampil konsisten pada detail Riwayat dan peta rekap, serta akun UKM lain tidak memperoleh data. **Menunggu** [Khalifa](khalifa.md) untuk data rekap dan [Daniartha](daniartha.md) untuk detail riwayat.

## IBN-04 — Penyelesaian Google Maps dan bukti lokasi (D.8, H.1)

- [ ] Bersama Rifky, minta konfirmasi dosen apakah OpenStreetMap diterima untuk kategori yang menyebut Google Maps. Catat tanggal, keputusan, dan referensi konfirmasi yang dapat diperiksa tim. Jangan menandai sesuai hanya karena peta terlihat di layar.
- [ ] Jika alternatif tidak diterima, ganti provider ke Google Maps pada pemilih titik, detail kegiatan, rekap, dan riwayat. Pertahankan kontrak koordinat/radius, penanganan error dan reusable component. Koordinasikan konfigurasi lingkungan dengan Affan, dan jangan commit rahasia lokal.
- [ ] Sesudah keputusan selesai, uji Pengurus memilih titik, menyimpan kegiatan melalui API ke MySQL, menutup halaman, lalu membuka ulang titik/radius yang sama. Buktikan lokasi berasal dari data server dan bukan koordinat contoh yang ditanam pada widget.
- [ ] Uji marker peserta/riwayat sesuai record dan hak akses bersama Khalifa/Daniartha. Periksa regresi radius, alamat pengganti, perpindahan UKM, serta penolakan akses pending/rejected.
- [ ] Perbarui README, dokumentasi package, Progress PRD, dan bahan demo dengan provider yang benar. Serahkan hasil kepada RIF-07/DAN-06. File tes baru dan log tetap lokal.

**Selesai ketika** ada dasar penerimaan provider oleh dosen atau implementasi Google Maps yang berjalan, dan siklus simpan/baca ulang lokasi di MySQL berhasil didemonstrasikan. Penyelesaian IBN-04 tidak menggantikan penerimaan API/kegiatan IBN-01.
