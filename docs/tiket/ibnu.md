# Tiket kerja Ibnu Hafidz

Ibnu menangani kegiatan dan peta. Persyaratan mengikuti [PRD revisi tanpa email v1.1](../PRD_absenKuy_v1.0.md). Catatan implementasi awal memakai `main` GitHub `94b7202` dan merupakan riwayat audit, bukan pemeriksaan progres terbaru. [Commit acuan awal](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/commit/94b7202)

## Perubahan tugas pada revisi tanpa email

Dampak pada integrasi dan regresi IBN-01/03. Kegiatan dan peta memakai keanggotaan aktif setelah persetujuan Pengurus. Memiliki kode atau permintaan pending tidak memberi akses data UKM. Logika koordinat, radius, dan jadwal tetap mengikuti kontrak kegiatan sebelumnya.

- [ ] Perbarui konteks UKM setelah permintaan disetujui atau akses dicabut. Anggota tanpa UKM/pending mendapat keadaan kosong yang sesuai, tanpa data kegiatan atau marker UKM yang belum boleh diakses.
- [ ] Uji akun pending/rejected terhadap daftar, detail, dan ID kegiatan langsung. Uji pula akses titik rekap/riwayat sesuai hak pemilik/Pengurus, dengan dua UKM dan akun berbasis username.
- [ ] Pastikan persetujuan baru tidak membuat duplikat kegiatan/pengingat, serta migrasi akun lama tetap menampilkan kegiatan dan riwayat dengan ID yang sama. Serahkan jadwal/status terbaru ke Khalifa.

**Ketergantungan** Affan menyediakan middleware/status akun dan staging, Khalifa menyediakan keanggotaan setelah persetujuan, Rifky mengintegrasikan navigasi. Ibnu tidak perlu mengambil alih autentikasi, kode UKM, atau pemulihan akun. Kotak revisi tetap terbuka sampai implementasi dan pengujian revisi tersedia.

## Sudah tersedia

- UI daftar kegiatan, detail, form kegiatan, pemilih titik/radius, dan pratinjau peta sudah ada. Jalur daftar kegiatan masih menggunakan data contoh. [Kode kegiatan di main](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/tree/main/mobile/lib/features/event)
- Migrasi awal `events` sudah tersedia dari Affan. [Migrasi kegiatan dan presensi](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/blob/main/backend/migrations/003_create_events_and_attendances.sql)

## IBN-01 — Kontrak, API, dan manajemen kegiatan per UKM (M3)

- [ ] Sepakati kontrak ID kegiatan/UKM, judul, deskripsi, alamat, koordinat, radius meter, jadwal kegiatan, jendela presensi UTC, status, dan pencipta. Cocokkan migrasi dengan kebutuhan form serta presensi bersama Affan. Serahkan contoh payload ke Rifky sejak awal agar integrasi bisa berjalan paralel.
- [ ] Implementasikan dan sambungkan `GET/POST /groups/:id/events` serta `GET/PATCH /events/:id`. Hubungkan daftar dan detail dengan UKM aktif, termasuk data yang tampil di Beranda. Tampilkan aksi buat, ubah, dan batalkan bagi Pengurus UKM terkait.
- [ ] Validasi radius minimum 30 meter dan waktu tutup setelah waktu buka. Minta konfirmasi saat membatalkan. Pastikan perubahan jadwal/status tersedia saat sinkronisasi dan serahkan datanya ke Khalifa untuk pengingat.
- [ ] Uji Pengurus UKM A membuat kegiatan yang tampil untuk Anggota UKM A. Uji perlindungan akses baca, buat, ubah dan batal dari akun yang tidak punya hak pada UKM tersebut.

**Selesai ketika** kegiatan asli dari API tampil di Flutter, dapat dipakai oleh tombol Hadir dan notifikasi, serta perubahan status tercermin setelah penyegaran. **Menunggu** [Affan](affan.md) untuk middleware dan staging serta [Khalifa](khalifa.md) untuk konteks UKM dan keanggotaan. **Serahkan** data detail ke [Rifky](rifky.md).

## IBN-02 — Pemilihan lokasi dan peta detail kegiatan (M5)

- [ ] Hubungkan pemilih lokasi dan detail kegiatan ke Google Maps. Simpan koordinat dari titik yang dipilih dan tampilkan marker serta lingkaran radius sesuai nilai server.
- [ ] Isi alamat dengan hasil geocoding. Tampilkan koordinat saat alamat tidak dapat ditemukan. Pastikan form memakai radius yang sama dengan detail dan alur presensi.
- [ ] Uji perubahan titik/radius dan akurasi tampilan terhadap data tersimpan. Koordinasikan konfigurasi Maps antarlingkungan bersama Affan.

**Selesai ketika** marker, lingkaran, alamat atau koordinat pengganti, dan nilai radius pada detail sesuai dengan data kegiatan yang diterima Rifky.

## IBN-03 — Peta rekap Pengurus dan detail riwayat (M5, M6, M7)

- [ ] Tampilkan titik presensi peserta yang dikembalikan API rekap Khalifa. Pastikan pin dan detail lokasi sesuai record dan hanya tersedia bagi Pengurus yang berhak.
- [ ] Siapkan tampilan titik presensi di detail Riwayat bersama Daniartha. Gunakan data rekaman milik akun yang sedang masuk.
- [ ] Sepakati bersama Daniartha dan Khalifa siapa yang masuk populasi kegiatan serta bagaimana izin dihitung di rekap dan skor. Uji akses rekap/titik bersama Khalifa dan Affan menggunakan dua UKM.

**Selesai ketika** koordinat yang tercatat tampil konsisten pada detail Riwayat dan peta rekap, serta akun UKM lain tidak memperoleh data. **Menunggu** [Khalifa](khalifa.md) untuk data rekap dan [Daniartha](daniartha.md) untuk detail riwayat.
