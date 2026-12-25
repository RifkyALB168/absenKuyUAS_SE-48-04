# Bahan demo Ibnu: Kegiatan (M3) dan Peta (M5)

Bahan ini diserahkan kepada Rifky (RIF-07) dan Daniartha (DAN-06). Urutan demo disesuaikan dengan bagian "Demo aplikasi" pada README. Dokumen ini tidak menggantikan bukti uji. Klaim yang belum terbukti ditulis apa adanya.

Acuan kode: `main` ddc3ebe (merge PR #64, migrasi Google Maps). PR #70 (keadaan kosong tanpa UKM aktif) dan PR #71 (syarat prepayment kunci Maps) belum bergabung pada acuan ini.

## Yang didemokan Ibnu

### M3 Kegiatan: CRUD kegiatan per UKM

Ibnu mendemokan alur Pengurus mengelola kegiatan pada UKM-nya sendiri:

1. Membuka daftar kegiatan UKM aktif.
2. Membuat kegiatan baru: judul, deskripsi, alamat, titik lokasi, radius, jadwal, dan jendela presensi.
3. Mengubah kegiatan yang dibuat.
4. Membatalkan kegiatan dengan konfirmasi tampil lebih dulu.
5. Menyegarkan halaman dan menunjukkan data dari server, bukan data contoh di aplikasi.

Titik lokasi dipilih pada pemilih titik (lihat M5). Radius minimum 30 meter dan waktu tutup presensi wajib setelah waktu buka divalidasi pada form.

### M5 Peta: pemilih, detail, rekap, dan riwayat

Satu widget `GeofenceMapPreview` berbasis `google_maps_flutter` dipakai di empat tempat. Ibnu menunjukkan keempatnya saat demo:

| Tempat | Yang ditunjukkan |
| --- | --- |
| Pemilih titik (`geofence_picker_page.dart`) | Ketuk peta untuk memindahkan titik tengah, geser radius 30 sampai 200 meter, alamat terisi dari geocoding; bila geocoding gagal, koordinat tampil sebagai pengganti alamat |
| Detail kegiatan (`event_detail_page.dart`) | Marker dan lingkaran radius sesuai data kegiatan yang tersimpan |
| Rekap Pengurus (`evidence_sheet.dart`) | Titik presensi peserta yang dikembalikan API rekap |
| Detail riwayat (`attendance_detail_page.dart`) | Titik presensi milik akun yang sedang masuk |

Provider lama (`flutter_map`, `latlong2`) sudah tidak ada pada `main` ddc3ebe. Pemeriksaan pada `mobile/pubspec.yaml` dan `mobile/lib`: `google_maps_flutter` hadir, `flutter_map` dan `latlong2` absen.

## Syarat sebelum demo

- Backend Express dan MySQL berjalan dan dapat dijangkau perangkat demo. Backend lokal di laptop sah untuk demo kelas.
- `MAPS_API_KEY` terisi lokal: di `mobile/android/local.properties` (gitignored, tidak pernah di-commit) atau variabel lingkungan `MAPS_API_KEY`. Nilai dibaca `build.gradle.kts` dan diteruskan ke manifes Android. Tanpa kunci, peta Google tidak tampil.
- Akun Pengurus UKM demo aktif, keanggotaan Anggota demo disetujui, titik kegiatan berada di ruang demo, dan jendela presensi terbuka pada saat demo.
- Aplikasi dibangun sebelum masuk ruang. Demo tidak bergantung pada instalasi di lokasi.

## Batas yang wajib dinyatakan saat demo

Bukti simpan/baca ulang koordinat pada staging (IBN-04) **belum selesai**. Pengambilan keputusan staging dari PR #71 menunggu Rifky/pemilik proyek: (1) kunci staging milik proyek dari Affan/Rifky, dibatasi ke `com.absenkuy.app` plus SHA-1; (2) prepayment refundable IDR 500.000 pada akun Google sendiri dengan budget alert; atau (3) kembali ke OpenStreetMap/`flutter_map` tanpa kunci.

Sampai keputusan itu jatuh dan bukti staging ada, demo tidak boleh menyatakan siklus simpan/baca ulang koordinat di MySQL pada staging sudah terbukti. Yang boleh ditunjukkan adalah widget peta berjalan pada build demo dan data kegiatan terbaca dari server demo. Koordinat contoh bawaan widget bukan bukti data server.

## Urutan demo Ibnu

Urutan mengikuti tabel demo README. Baris lain milik PIC masing-masing.

1. **Kegiatan dan peta (Ibnu).** Sebagai Pengurus, buat kegiatan: isi form, buka pemilih titik, ketuk peta sampai marker berada di lokasi ruang demo, atur radius, simpan. Buka ulang detail kegiatan dan tunjukkan marker serta radius yang sama. Jelaskan package yang dipakai pada langkah ini: `google_maps_flutter` untuk peta, `geocoding` untuk alamat dari koordinat. `geolocator` bukan dipakai pemilih titik.
2. **Kasus kosong tanpa UKM aktif.** Tanpa UKM aktif, daftar kegiatan menampilkan keadaan kosong, bukan kegiatan contoh. Keadaan ini berasal dari PR #70 yang masih terbuka; bila PR #70 belum bergabung pada build demo, nyatakan apa adanya dan jangan mendemokan daftar kegiatan contoh sebagai data asli.
3. **Kasus pending/rejected.** Akun dengan keanggotaan pending atau rejected tidak memperoleh data kegiatan. Server menyaring status keanggotaan `active` pada setiap permintaan kegiatan (`backend/src/events/route.mjs`). Jangan memakai akun pending untuk membuka rekap atau titik riwayat UKM.
4. **Riwayat, rekap, dan CSV (bersama Daniartha dan Khalifa).** Catatan presensi yang sama muncul di riwayat Anggota dan rekap Pengurus. Titik pada detail riwayat adalah milik akun yang masuk. Titik pada rekap hanya untuk Pengurus yang berhak pada UKM tersebut. Ibnu menunjukkan titiknya; alur presensi dan CSV milik Rifky dan Khalifa.

## Catatan serah terima

### Untuk Rifky (RIF-07)

PR terbuka pada repo RifkyALB168/absenKuyUAS_SE-48-04 dengan basis `main`:

| PR | Isi | Catatan gabung |
| --- | --- | --- |
| #62 | Uji penolakan akses kegiatan pending/rejected (`api.test.mjs`) | Ubah ujung `api.test.mjs` |
| #63 | Uji persetujuan tidak menggandakan kegiatan dan pengingat | Ubah ujung `api.test.mjs` yang sama dengan #62 |
| #69 | Refactor platform Maps palsu ke `mobile/test/` | Tidak menyentuh `api.test.mjs` |
| #70 | Keadaan kosong daftar kegiatan tanpa UKM aktif | Ubah PRD dan halaman daftar kegiatan |
| #71 | Catatan syarat prepayment kunci Google Maps | Keputusan staging menunggu Rifky/pemilik proyek |

PR #62 dan #63 sama-sama mengubah ujung `backend/src/events/api.test.mjs`. Gabungkan satu per satu dan selesaikan konflik ujung file pada gabungan kedua. Jangan menggabungkan keduanya sekaligus tanpa memeriksa hasil akhir file.

Demo ini tidak menggabungkan PR mana pun ke `main`. Keputusan gabung dan urutan demo ada pada Rifky.

### Untuk Daniartha (DAN-06)

Aturan rekaman mengikuti DAN-06:

- Jangan merekam kredensial, token, kode UKM, atau `MAPS_API_KEY`.
- Tampilkan acuan commit pada rekaman (build demo dari commit yang disebut).
- File rekaman mentah dan file tes baru tetap lokal. Hanya tautan video yang dapat diakses dosen yang dilampirkan pada README setelah tersedia.
- `docs/design` adalah referensi desain, bukan bukti aplikasi berjalan. Jangan memberi label screenshot runtime pada gambar desain.
- Bedakan yang benar-benar diuji dari rencana pada catatan demo. Khususnya, jangan menyatakan IBN-04 selesai sebelum bukti staging ada.

## Pernyataan jujur

- Provider peta pada `main` ddc3ebe adalah Google Maps melalui `google_maps_flutter` pada pemilih titik, detail kegiatan, rekap, dan riwayat.
- README bagian package dan demo sudah cocok dengan kode pada acuan ini. Tidak ada `flutter_map` atau `latlong2` yang tertinggal.
- Bukti IBN-04 (simpan/baca ulang koordinat di MySQL pada staging) belum ada. Keputusan kunci Maps menunggu PR #71.
- Dokumen ini tidak mengklaim uji perangkat atau uji staging yang belum dijalankan.
