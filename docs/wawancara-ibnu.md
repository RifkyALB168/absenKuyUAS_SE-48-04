# Materi wawancara Ibnu Hafidz: Kegiatan (M3) dan Peta (M5)

Ibnu Hafidz (103022400064) memegang M3 manajemen **Kegiatan** dan M5 peta pada absenKuy. Dokumen ini menjawab baris 7 `docs/tiket/ibnu.md`: konfirmasi akun Git yang dipakai, kontribusi Kegiatan/peta, package, dan validasi sendiri. Semua klaim di bawah dikutip dari log Git, badan PR, dan kode pada `main` ddc3ebe. Angka hasil uji dikutip dari badan PR yang ditulis penulisnya saat PR dibuat. dokumen ini tidak menjalankan ulang uji tersebut.

## 1. Konfirmasi akun Git

Jawaban singkatnya adalah akun `Xaxeric`, bukan `IbnuHafidz234`. Seluruh PR Ibnu dibuka dari fork `Xaxeric/absenKuyUAS_SE-48-04` ke `RifkyALB168/absenKuyUAS_SE-48-04` branch `main`, dengan author commit `Xaxeric <xaxeric.dev@gmail.com>`. Di mesin ini `gh auth status` melaporkan akun `Xaxeric` sebagai akun aktif, sedangkan akun `IbnuHafidz234` gagal masuk dengan token tidak valid (HTTP 401). Tidak ada satu pun commit ber-author `IbnuHafidz234` di seluruh log yang dapat dijangkau lokal maupun remote.

Bukti dari `git log --format='%an <%ae>' --all`, diurutkan sebagai hitungan kemunculan:

```text
61 Xaxeric <xaxeric.dev@gmail.com>
 1 dnr <xaxeric.dev@gmail.com>
```

Tidak ada baris author `IbnuHafidz234` dan tidak ada baris yang namanya memuat `Ibnu` atau `Hafidz`. Satu commit ber-author `dnr` memakai email yang sama, `xaxeric.dev@gmail.com`. pada GitHub login pemilik PR tetap tercatat sebagai `Xaxeric` dengan nama tampilan `dnr`.

Bukti dari branch `ibnu-*` yang belum bergabung ke `main` (`git log --format='%an <%ae> %h %s' <branch> --not main`):

```text
Xaxeric <xaxeric.dev@gmail.com> 77f841d test(events): tolak akses kegiatan untuk keanggotaan pending dan rejected
Xaxeric <xaxeric.dev@gmail.com> 5de0628 test(events,notification): pastikan persetujuan tidak menggandakan kegiatan dan pengingat
Xaxeric <xaxeric.dev@gmail.com> 6d7465d refactor(mobile): move fake Google Maps platform and its tests out of lib/
Xaxeric <xaxeric.dev@gmail.com> 1d9d5c1 chore(git): track mobile/test instead of ignoring it
Xaxeric <xaxeric.dev@gmail.com> fc0d843 fix(event): show empty state instead of demo events when no active group
Xaxeric <xaxeric.dev@gmail.com> 26b8e6a docs: perbarui Progress 24 Des 2026 (PR #61/#64 merged, #62/#63/#69/#70 open)
Xaxeric <xaxeric.dev@gmail.com> f5eb229 refactor(event): hapus cabang group null tak terjangkau di _openForm/_openDetail
```

Remote fork aktif juga milik akun yang sama: `origin` menunjuk ke `git@github.com:Xaxeric/absenKuyUAS_SE-48-04.git`, sedangkan remote `rifky` menunjuk ke repository utama. Konfigurasi Git lokal mencatat nama `Xaxeric` dan email `xaxeric.dev@gmail.com`.

Teks tiket hanya menugaskan konfirmasi ini. jawaban di atas berasal dari log dan status `gh`, bukan dari teks tiket. Saat wawancara, sebutkan akun yang benar. Jangan mengklaim author `IbnuHafidz234`, jangan menulis ulang author lama, dan jangan menambah commit kosong untuk mengejar hitungan, sesuai aturan Git di README utama.

## 2. Kontribusi Kegiatan dan peta

| Bidang | Commit dan PR | Isi | Status |
| --- | --- | --- | --- |
| API Kegiatan dan migrasi | `09270b0`, `87d66f5`, `dd388a1`, `f512452`. PR #21 | Endpoint `GET/POST /groups/:id/events` dan `GET/PATCH /events/:id` pada `backend/src/events/route.mjs`, migrasi `events` yang dibatasi pada tabel milik fitur, kolom pencipta bernama `creator_id` | Bergabung ke `main` |
| Layer data mobile | `37d9c9c`, `913e189`, `be73ad7`, `bfb7740`, `5491ed8`, `49c4809`. PR #22 | Entitas **Kegiatan**, kontrak repository, usecase CRUD, model JSON, datasource REST, geocoding alamat otomatis, implementasi repository | Bergabung ke `main` |
| Form dan validasi klien | `9aa5379`. PR #29 | Form buat **Kegiatan** dengan **jendela presensi** dan validasi klien | Bergabung ke `main` |
| Waktu UTC ke MySQL | `64b4fa8`. PR #37 | Waktu dikirim sebagai DATETIME UTC ke MySQL | Bergabung ke `main` |
| Seed dan uji API | `361277c`. PR #38. `0850ccd`. PR #39 | Seed **Kegiatan** uji berstatus published dengan **jendela presensi** terbuka. uji integrasi API lewat kerangka uji API | Bergabung ke `main` |
| Payload alamat | `912e4a7`. PR #41 | `address` disertakan pada payload POST dan PATCH **Kegiatan** | Bergabung ke `main` |
| Aksi ubah dan batalkan | `b9fb7a3`. PR #43 | Aksi ubah dan batalkan untuk **Pengurus** dengan dialog konfirmasi | Bergabung ke `main` |
| Peta OpenStreetMap (riwayat) | `0add30b`. PR #49 | Pemilih lokasi dan detail memakai `flutter_map` dan `latlong2` | Bergabung ke `main`, lalu diganti PR #64 |
| Peta **Rekap** | `50b44c5`. PR #50 | Titik presensi peserta dan **radius** pada lembar bukti **Rekap** | Bergabung ke `main` |
| Beranda | `a15bde0`. PR #52 | **Kegiatan** **UKM** aktif tampil di Beranda, terbagi **Kegiatan** hari ini dan mendatang | Bergabung ke `main` |
| Tanpa gerbang email | `3d0714b`. PR #61 | Gerbang `email_verified_at` dilepas dari `accessJoinSql` dan `findMembership` sesuai PRD revisi tanpa email. status akun aktif tetap dicek | Bergabung ke `main` |
| Provider Google Maps | `cdd9a44`. PR #64 | `flutter_map` dan `latlong2` diganti `google_maps_flutter` 2.19.0. `GeofenceMapPreview` tetap komponen bersama | Bergabung ke `main` |
| Uji akses pending/rejected | `77f841d`. PR #62 | Uji integrasi menolak **Anggota** berstatus pending dan rejected. kode produksi tidak berubah karena route sudah menyaring `m.status = 'active'` | Terbuka |
| Uji persetujuan dan pengingat | `5de0628`. PR #63 | Persetujuan tidak menggandakan **Kegiatan** atau pengingat. kode produksi tidak berubah | Terbuka |
| Relokasi fake test | `6d7465d`, `1d9d5c1`. PR #69 | Fake platform Google Maps dan test-nya pindah dari `lib/` ke `mobile/test/`. `GeofenceMapPreview.dispose()` membuang controller. `/mobile/test/` keluar dari `.gitignore` | Terbuka |
| Keadaan kosong daftar | `fc0d843`, `26b8e6a`, `f5eb229`. PR #70 | `EventListPage(group: null)` menampilkan keadaan kosong, bukan tiga **Kegiatan** contoh dan tombol buat | Terbuka |

`GeofenceMapPreview` (`mobile/lib/features/event/presentation/widgets/geofence_map_preview.dart`) adalah satu komponen peta bersama untuk empat permukaan: pemilih titik (`geofence_picker_page.dart`), detail **Kegiatan** (`event_detail_page.dart`), lembar bukti **Rekap** (`evidence_sheet.dart`), dan detail **Riwayat** (`attendance_detail_page.dart`). Komponen ini menerima pusat koordinat, **radius** dalam meter, label pusat, dan penanda tambahan, lalu menggambar `Circle` dan `Marker` Google Maps dari nilai-nilai tersebut. Pada pemilih titik, ketukan peta mengembalikan koordinat baru lewat `onTap`, kamera mengikuti titik baru, dan alamat diisi dari reverse geocoding dengan cadangan menampilkan koordinat bila geocoding gagal.

## 3. Validasi sendiri sebagai bukti lokal

Hasil berikut adalah bukti lokal dari badan PR, bukan bukti staging. Badan PR #49 mencatat `+34` test Flutter lulus, PR #50 mencatat `+37` test Flutter dan 10 test backend **Rekap** lulus, dan PR #52 mencatat `+40` test Flutter lulus.

- PR #61: `node --test backend/src/events/route.test.mjs backend/src/events/api.test.mjs`: tests 29, pass 29, fail 0. **Anggota** aktif dengan `email_verified_at` NULL tetap dapat melihat daftar, detail, dan membuat **Kegiatan**. akun inactive tetap 403.
- PR #62, dengan perintah yang sama: tests 23 + 8, pass 31, fail 0. Keanggotaan pending dan rejected ditolak 403 pada daftar, detail, ID langsung, buat, dan ubah. **Pengurus** berstatus pending juga ditolak, lalu berhasil setelah status menjadi active.
- PR #63, dengan perintah backend yang sama: tests 30, pass 30, fail 0. Untuk reminder dan reminder_sync, `flutter test` mencatat 12 test lulus. ID **Kegiatan** tetap sama setelah persetujuan dan setelah pencabutan lalu persetujuan ulang. pengingat memakai ID stabil `eventId * 2 + index`.
- PR #64: `flutter test` pada empat berkas widget peta mencatat `00:13 +14` test lulus. Test membuktikan target kamera, **radius** lingkaran, dan jumlah penanda berasal dari props, bukan konstanta. Pencarian `flutter_map`, `latlong2`, dan `OpenStreetMap` pada kode, pubspec, dan dokumen yang relevan kosong.
- PR #69: `flutter test test/` mencatat 14 dari 14 test lulus. `flutter analyze` mencatat 58 issue berlevel info yang sudah ada sebelumnya, 0 error, dan 0 warning. `git check-ignore` pada `mobile/test` keluar dengan status 1, artinya tidak lagi diabaikan. pencarian fake platform pada `mobile/lib` kosong.
- PR #70: `flutter test` mencatat 16 dari 16 test lulus, termasuk test halaman daftar baru dan rangkaian detail, pemilih, dan Beranda. `flutter analyze` mencatat 2 info yang sudah ada sebelumnya. pencarian `daftarKegiatan` dan `activities:` kosong.

Bukti staging secara eksplisit belum dikerjakan. Siklus simpan titik pilihan ke MySQL lalu baca ulang pada staging (IBN-04) belum dibuktikan, konfigurasi `MAPS_API_KEY` lingkungan staging bersama Affan belum selesai, dan pembuktian pada perangkat menunggu key yang dapat dipakai, sesuai catatan pending pada PR #69.

## 4. Package yang dipakai dan alasannya

| Package | Versi pada pubspec `main` | Dipakai di | Alasan dan batas |
| --- | --- | --- | --- |
| `google_maps_flutter` | ^2.19.0 | `GeofenceMapPreview`, pemilih titik, dan test widget peta | Provider peta paska-migrasi PR #64 karena pedoman D.8/H.1 menyebut Google Maps. Memerlukan `MAPS_API_KEY` dari `android/local.properties` atau env. kunci tidak pernah di-commit. |
| `geolocator` | ^14.1.2 | `geofence_picker_page.dart` | Memeriksa layanan lokasi, izin, dan posisi saat ini untuk tombol lokasi pada pemilih titik. |
| `geocoding` | ^5.1.0 | `geofence_picker_page.dart` | Reverse geocoding dari koordinat ke alamat. bila gagal, koordinat ditampilkan sebagai alamat pengganti. |
| `http` | ^1.6.0 | `event_remote_data_source.dart` | Klien REST untuk daftar, detail, buat, ubah, dan batal **Kegiatan**. |
| `equatable` | ^3.0.0 | Entitas `Event` pada domain | Perbandingan nilai entitas **Kegiatan** agar state dapat dibandingkan tanpa menulis ulang `==` dan `hashCode`. |
| `intl` | ^0.20.3 | `event_form_page.dart` | Format tanggal dan jam pada form **Kegiatan**. |
| `sqflite` | ^2.4.5 | Diimpor tidak langsung lewat `DatabaseHelper` pada `EventRepositoryImpl` | Penyimpanan lokal proyek. lapisan ini bukan bukti integrasi server. |
| `flutter_map` dan `latlong2` | ^8.4.0 dan ^0.10.1, hanya pada branch PR #49 | Sejarah pemilih lokasi dan detail sebelum PR #64 | Provider OpenStreetMap awal. Keduanya sudah tidak ada pada pubspec `main` dan tidak boleh diklaim sebagai provider aktif. |
| `google_maps_flutter_platform_interface` | Transitif dari `google_maps_flutter` | Fake platform pada test widget, termasuk relokasi PR #69 | Antarmuka platform yang diganti fake pada test agar tidak memerlukan perangkat atau kunci. Versi tidak ditulis pada pubspec aplikasi. |

Dua hal perlu dijawab dengan jujur bila ditanya. Pertama, `flutter_bloc` terdaftar pada pubspec proyek, tetapi kode fitur event saat ini tidak mengimpornya. Halaman event adalah `StatefulWidget`, jadi jangan mengklaim BLoC sebagai bagian M3/M5 berjalan. Kedua, `route.mjs` backend tidak mengimpor modul eksternal apa pun. Router dan pool MySQL disuntikkan pemanggilnya, dan test-nya memakai `node:test` bawaan dengan kerangka uji API. Express dan MySQL berada pada level server, bukan pada berkas route event.

## 5. Persiapan tanya jawab

**Mengapa radius minimum 30 meter?** Route backend menetapkan `minRadiusMeters = 30` dan menolak nilai di bawah itu dengan kode `RADIUS_TOO_SMALL`. Form mobile menerapkan batas yang sama di klien dan tidak pernah men-clamp nilai. masukan tidak valid ditolak. Angka yang sama menjadi **radius** lingkaran pada `GeofenceMapPreview`, sehingga titik dan **radius** yang dilihat **Pengurus** pada form adalah nilai yang dikirim dan yang dipakai untuk memeriksa **Presensi**.

**Mengapa jendela presensi memakai UTC?** Kolom `schedule`, `window_open`, dan `window_close` disimpan dan dikembalikan sebagai UTC ISO 8601, dan cara kirim ke MySQL dikonversi eksplisit ke DATETIME UTC pada PR #37. Konversi ini mencegah jam bergeser ketika perangkat dan server berada pada zona waktu berbeda. **Jadwal kegiatan** sengaja merupakan kolom terpisah dari **jendela presensi**: jendela boleh terbuka sebelum jadwal dimulai dan tertutup setelahnya. Backend mewajibkan `window_close` setelah `window_open`, bila tidak, responsnya `INVALID_SCHEDULE`.

**Bagaimana gerbang keanggotaan aktif bekerja?** Setiap query akses menggabungkan tiga syarat sekaligus: **UKM** berstatus active, keanggotaan berstatus active, dan akun pengguna berstatus active. **Pengguna** yang bukan **Anggota** aktif **UKM** pemilik **Kegiatan** menerima 403 `FORBIDDEN`, termasuk untuk akun **UKM** lain. Pembuatan dan perubahan hanya untuk peran **Pengurus** **UKM** terkait. Daftar mengecualikan **Kegiatan** berstatus `cancelled`, sedangkan detail berdasarkan ID tetap dapat dibaca sehingga baris **Kegiatan** yang dibatalkan tidak hilang begitu saja.

**Apa yang terjadi pada akun pending atau rejected?** Akun tersebut tidak memiliki akses data **UKM** sama sekali. PR #62 membuktikan penolakan 403 pada daftar, detail, ID langsung, buat, dan ubah, baik untuk anggota biasa maupun **Pengurus** berstatus pending, tanpa baris yang berubah. Kode produksinya tidak diubah pada PR itu karena route sudah menyaring keanggotaan active. PR #63 melengkapi sisi sebaliknya: setelah disetujui, ID **Kegiatan** yang sama tetap berlaku dan jumlah baris **Kegiatan** tetap satu, pencabutan lalu persetujuan ulang juga mempertahankan ID yang sama, dan pengingat tidak digandakan karena ID pengingatnya stabil.

**Mengapa Google Maps, bukan OpenStreetMap?** Urutan faktanya adalah OpenStreetMap lebih dulu pada PR #49, lalu diganti ke Google Maps pada PR #64 karena pedoman D.8/H.1 menyebut Google Maps. Kontrak komponen dipertahankan: `GeofenceMapPreview` tetap satu-satunya pintu peta untuk pemilih titik, detail, **Rekap**, dan **Riwayat**, sehingga penggantian provider tidak mengubah props di empat permukaan tersebut. Harga keputusan ini adalah ketergantungan pada `MAPS_API_KEY` dan akun billing Google. PR #71 yang masih terbuka mencatat syarat prepayment satu kali IDR 500.000 untuk pembuatan key, sehingga bukti di perangkat dan staging terhambat sampai keputusan key dibuat.

**Apa yang masih terhalang?** Empat hal belum selesai dan harus diakui apa adanya. Pertama, bukti simpan dan baca ulang koordinat di MySQL pada staging untuk IBN-04 belum ada, termasuk kesesuaian penanda dan **radius** terhadap nilai server. Kedua, konfigurasi `MAPS_API_KEY` staging bersama Affan belum selesai dan kunci tetap lokal. Ketiga, PR #62, PR #63, PR #69, PR #70, dan PR #71 masih terbuka dan belum bergabung ke `main`, jadi test pending, persetujuan, relokasi fake, dan keadaan kosong belum menjadi bagian `main` yang terpasang. Keempat, sisa keadaan pending pada UI, teks Beranda, dan wiring penyegaran bukan pekerjaan Ibnu menurut badan PR #70. uji dua **UKM** bersama Khalifa dan Affan, data **Rekap** dari Khalifa, dan detail **Riwayat** bersama Daniartha tetap ketergantungan tiket IBN-03.

**Apa satu kalimat penutup yang aman?** Katakan bahwa Kegiatan dan peta sudah tersedia sebagai API dan layar dengan provider Google Maps melalui satu komponen bersama, validasi lokalnya tercatat pada badan PR, dan bukti staging MySQL adalah pekerjaan yang masih menunggu key dan lingkungan staging.
