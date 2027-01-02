# PRD absenKuy v1.2 untuk UKM Kampus

| Informasi | Keterangan |
| --- | --- |
| Proyek | absenKuy · Pemrograman Perangkat Bergerak · SE-48-04 |
| Tanggal draf awal | 21 November 2026 |
| Pembaruan dokumentasi pedoman | 22 Desember 2026, acuan audit `main` pada `5eece34` |
| Revisi cakupan | Akun tanpa email, kode UKM acak permanen, dan persetujuan keanggotaan oleh Pengurus |
| Status | Alur produk disetujui Rifky. Implementasi revisi dan pengujian lintas tim masih perlu dikerjakan. |
| Target penilaian | Aplikasi Android fungsional sesuai pedoman PPB, repository, PRD, serta demonstrasi dan wawancara teknis |
| Target distribusi tambahan | Google Play setelah alur pilot UKM kampus dan kesiapan rilis terpenuhi |
| Referensi | [Repository](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04) · [Figma absenKuy](https://www.figma.com/design/xPvBnz7jcfna56oO7WGZ52/absenKuy) · [Pembagian PIC awal](../README.md) |

absenKuy membantu UKM mencatat kehadiran kegiatan tatap muka. Pengurus membuat kegiatan dan menetapkan jendela presensi serta radius lokasi. Anggota mengambil selfie saat presensi dan server memeriksa kelayakan sebelum mencatat kehadiran. Anggota bisa melihat hasilnya di riwayat, sedangkan Pengurus bisa memeriksa rekap UKM yang dia urus.

Registrasi di aplikasi tersedia untuk anggota. Tim internal menambahkan data UKM dan akun Pengurus secara manual di server. Anggota mendaftar tanpa email, memasukkan kode UKM, lalu menunggu persetujuan Pengurus. Alur siap pilot ketika Pengurus dapat masuk, menyetujui anggota, membuat kegiatan, dan melihat hasil presensi di rekap melalui perangkat Android fisik.

Revisi ini menggantikan persyaratan verifikasi email, reset melalui email, serta undangan email sekali pakai. Nama file dipertahankan agar tautan tiket tetap berlaku. Revisi dokumen belum berarti perubahan aplikasi sudah diterapkan. Hasil pengujian yang tercatat sebelumnya tetap menjadi bukti untuk implementasi sebelum revisi.

## Problem Statement

**Permasalahan.** Pengurus perlu memastikan siapa yang hadir pada kegiatan, mencocokkan bukti dengan peserta dan waktu/lokasi, serta menyusun rekap yang dapat diperiksa kembali. Catatan yang tidak terhubung dengan kegiatan dan identitas peserta menyulitkan penelusuran saat terjadi perbedaan data.

**Pihak terdampak.** Anggota membutuhkan status kehadiran dan riwayat yang jelas. Pengurus membutuhkan daftar peserta, bukti, keputusan izin, serta rekap UKM yang dia kelola. Admin internal membutuhkan penyiapan akun dan batas akses yang dapat diaudit.

**Kondisi awal yang menjadi hipotesis proyek.** Pencatatan melalui daftar hadir dan pengiriman bukti melalui percakapan terpisah dapat memerlukan pencocokan ulang secara manual. Data antar kegiatan berpotensi tersebar dan tidak langsung tersedia sebagai riwayat pribadi. Hipotesis ini perlu dikonfirmasi bersama UKM pilot. Dokumen tidak mengklaim survei, wawancara, besaran kecurangan, atau penghematan waktu yang belum diukur.

**Urgensi.** Sebelum dipakai untuk evaluasi keaktifan atau keputusan organisasi, data kehadiran perlu konsisten, tidak ganda, dan hanya dapat diakses pihak yang berhak. Proyek mengutamakan satu alur yang dapat dibuktikan dari kegiatan, presensi, hingga riwayat/rekap, lalu diuji pada perangkat Android.

## Proposed Solution

absenKuy menyediakan aplikasi Android untuk Anggota dan Pengurus UKM kampus, dengan API Express dan MySQL sebagai penyimpanan utama berbasis server. Admin internal menyiapkan UKM serta akses Pengurus langsung melalui prosedur server, tanpa interface Admin di aplikasi.

Anggota mendaftar tanpa email, login dengan username, memasukkan kode UKM permanen, dan menunggu persetujuan. Pengurus membuat kegiatan dengan jadwal dan lokasi. Peserta yang berhak mengambil selfie dan koordinat, lalu API memeriksa keanggotaan, radius, waktu, serta duplikat sebelum menyimpan presensi. Hasil yang sama dibaca pada riwayat pribadi dan rekap Pengurus, dengan pengelolaan file lokal dan notifikasi.

Keberhasilan solusi dibuktikan oleh hasil uji penerimaan, bukan hanya jumlah layar. Ukuran awal meliputi satu catatan per peserta/kegiatan, konsistensi riwayat/rekap/CSV, penolakan akses lintas UKM, serta kemampuan menyelesaikan alur saat izin atau jaringan bermasalah. Validasi manfaat bagi UKM dilakukan pada pilot dan dicatat tanpa mengada-adakan hasil.

## 1. Cakupan dan keputusan produk

### Keputusan yang sudah disepakati

- Layar Login menyediakan pilihan **Anggota** dan **UKM**. Pilihan UKM digunakan oleh Pengurus untuk mengelola UKM yang ditetapkan di server. Admin menjalankan tugas operasional langsung di server.
- Pilot berfokus pada UKM kampus. Registrasi publik hanya membuat akun Anggota dengan nama, username unik, NIM, dan kata sandi. Aplikasi tidak meminta email dan tidak mengirim email verifikasi, pemulihan, atau undangan. NIM merupakan data identitas kampus, bukan bukti kepemilikan akun untuk reset kata sandi.
- Tim internal menambahkan data UKM, menetapkan username login dan kata sandi awal, lalu mengaitkan akun dengan UKM yang dikelola. Akses Pengurus ditentukan oleh server berdasarkan keanggotaan UKM. Tidak ada interface Admin di aplikasi.
- Setiap UKM memiliki satu kode acak unik yang dibuat oleh server dan disimpan permanen. Kode dapat dipakai banyak akun, tidak kedaluwarsa, dan tidak berubah saat aplikasi dimulai ulang, Pengurus berganti, atau anggota bergabung. Tidak ada QR, tautan undangan, atau pergantian kode otomatis dalam cakupan revisi ini.
- Memasukkan kode membuat permintaan bergabung. Pengurus memeriksa identitas lalu menyetujui atau menolak. Kode tidak memberikan akses kegiatan, presensi, rekap, atau hak Pengurus secara langsung.
- Pemulihan kata sandi menggunakan kode pemulihan pribadi sekali pakai atau bantuan Admin internal setelah pemeriksaan identitas. Kode pemulihan berbeda dari kode UKM.
- Akun Pengurus dan Anggota dipisahkan. Akun Anggota dapat mengikuti lebih dari satu UKM; akun Pengurus dapat mengelola UKM yang ditetapkan Admin, tetapi tidak dapat bergabung atau melakukan presensi sebagai peserta. Orang yang ingin menjadi peserta harus memakai akun Anggota terpisah.
- Target proyek mencakup rilis Google Play. Android menjadi platform rilis pertama.

### Feature List & Prioritization (MoSCoW)

| Prioritas | Fitur dan alasan |
| --- | --- |
| Must Have | M1–M9 dan S4. Mencakup autentikasi, UKM, kegiatan, presensi, peta, riwayat/rekap/CSV, pengingat, penanganan error, dan sesi. M10 menjadi dukungan operasional akun Pengurus. Sembilan kategori minimal pedoman tetap harus didemonstrasikan. Alur tanpa email merupakan target M1/M2 yang sudah disepakati. |
| Should Have | S1 izin/sakit, S2 indikator lokasi palsu, dan S3 skor keaktifan sesuai cakupan proyek. Implementasi yang sudah tersedia dipertahankan dan diuji, dengan prioritas setelah alur inti. Privasi dan pemeriksaan akses tetap berlaku untuk semua fitur. |
| Could Have | Perluasan presentasi statistik dan kenyamanan tambahan yang tidak mengubah kelayakan alur inti, setelah seluruh Must Have lulus. Tidak mengurangi waktu penyelesaian fitur wajib. |
| Won't Have pada penilaian awal | SSO kampus, push notification, dashboard web, iOS, pengenalan wajah, export PDF, multi-sesi, leaderboard, dan dark mode. Publikasi Google Play bukan syarat eksplisit pedoman dan tetap menjadi target distribusi lanjutan proyek. |

Kriteria peta pedoman menyebut Google Maps. Setelah dosen menyetujui penggunaan OpenStreetMap (Indra Al Fauzan, 25 Desember 2026, "dipersilahkan"), implementasi kini memakai OpenStreetMap melalui `flutter_map` pada pemilih titik, detail, rekap, dan riwayat, tanpa kunci API. Pengalihan ini diperlukan karena Google Maps memerlukan akun billing prabayar, dan saldo Google Cloud sebesar Rp500.000 tidak dapat dipakai kembali untuk proyek ini. Bukti simpan/baca ulang koordinat di MySQL masih menunggu staging (IBN-04).

### Tahapan rilis proyek

| Prioritas | Cakupan |
| --- | --- |
| Inti pilot | M1–M7, M9, pemulihan sesi S4, dan jalur privasi serta penghapusan akun. M10 menjadi proses internal untuk menyiapkan UKM dan akun Pengurus di server. |
| Target v1 dari PRD sebelumnya | M8 notifikasi lokal tetap merupakan fitur wajib. S1 izin/sakit, S2 deteksi lokasi palsu, dan S3 skor keaktifan dikerjakan setelah alur inti terintegrasi. Tim menetapkan kelengkapan S1–S3 sebelum memilih build produksi. |
| Pengembangan berikutnya | SSO kampus, push notification, dashboard web, iOS, pengenalan wajah, export PDF, kegiatan multi-sesi, leaderboard, dan dark mode. |

Usulan teknis, PIC untuk pekerjaan baru, serta parameter pilot di bagian akhir menjadi bahan review tim. Pembagian fitur dari PRD sebelumnya tetap menjadi dasar.

## 2. Peran dan batas akses

| Aksi | Anggota | Pengurus UKM | Admin internal |
| --- | --- | --- | --- |
| Membuat data UKM dan menetapkan akun Pengurus | — | — | Secara manual di server |
| Meminta bergabung dengan kode UKM | Ya, setelah login | —, gunakan akun Anggota terpisah | — |
| Melihat kode UKM, menyetujui/menolak permintaan, dan mencabut akses anggota | — | UKM yang dia urus | Menangani eskalasi akses dan pergantian Pengurus |
| Memulihkan akun tanpa kode pemulihan pribadi | Mengajukan bantuan | Mengajukan bantuan, tanpa hak reset akun anggota | Memeriksa identitas dan menjalankan pemulihan melalui prosedur server |
| Membuat, mengubah, atau membatalkan kegiatan | — | UKM yang dia urus | — |
| Presensi, ajukan izin, dan lihat riwayat sendiri | Kegiatan yang berhak diikuti | —, gunakan akun Anggota terpisah | — |
| Memeriksa rekap, bukti selfie, dan titik presensi | Bukti presensi sendiri | Bukti peserta UKM yang dia urus | — secara default |
| Mengganti akses Pengurus atau menangguhkan UKM | — | — | Secara manual di server |
| Mengelola status akun | Profil dan penghapusan akun sendiri | Keanggotaan di UKM yang dia urus | Aktivasi atau penangguhan akun secara operasional |

Backend menyimpan hak Pengurus pada keanggotaan UKM. Registrasi publik membuat akun Anggota tanpa hak Pengurus. Pilihan Anggota atau UKM saat login menentukan alur masuk yang diminta. Server memakai status akun dan keanggotaan UKM untuk menentukan akses. Flutter memakai hasil pemeriksaan server untuk menampilkan menu. Admin menyiapkan dan memperbarui akses melalui prosedur internal di server.

Contoh penerimaan: Arif mengelola UKM A melalui akun Pengurus. Jika ingin mengikuti kegiatan UKM B, dia menggunakan akun Anggota terpisah dan mengikuti persetujuan keanggotaan. Akun Pengurus ditolak pada pilihan login Anggota, pengajuan bergabung, presensi, dan pengajuan izin, termasuk bila mempunyai data keanggotaan Anggota lama. Hak meninjau izin dan rekap UKM yang dikelola tetap berlaku.

## 3. Alur utama dan navigasi

### Akun dan sesi

1. Anggota membuat akun dengan nama, username unik, NIM, dan kata sandi. Setelah berhasil, akun dapat langsung login. Tidak ada tahap verifikasi email. Backend menetapkan aturan normalisasi username dan memastikan keunikannya di database.
2. Pada layar Login, pengguna memilih **Anggota** atau **UKM**, lalu memasukkan username dan kata sandi. Jalur UKM hanya tersedia bagi akun dengan hak Pengurus yang aktif. Server menentukan UKM mana saja yang dapat dikelola.
3. Splash memeriksa sesi saat aplikasi dibuka. Tanpa sesi sah, aplikasi membuka Login. Sesi sah membuka Beranda untuk Anggota atau Kelola UKM untuk Pengurus yang masuk melalui pilihan UKM. Kegagalan jaringan saat memvalidasi sesi memberi pilihan Coba Lagi.
4. Anggota tanpa keanggotaan aktif melihat aksi **Gabung UKM** dan status permintaan jika sudah mengajukan. Setelah disetujui, UKM muncul pada daftar keanggotaan aktif dan dapat dipilih dari Beranda atau Profil. Pengguna dapat mengganti kata sandi dan keluar dari akun.
5. Setelah pendaftaran atau penyiapan akun Pengurus, pengguna menyimpan kode pemulihan pribadi melalui tampilan khusus. Kode mentah hanya ditampilkan saat dibuat, tidak dicatat dalam log, dan disimpan sebagai hash di server. Pengguna yang masih login harus membuktikan kata sandi saat membuat pengganti. Kode lama menjadi tidak berlaku setelah diganti.

### Pemulihan kata sandi tanpa email

1. Pengguna membuka **Lupa Kata Sandi**, memasukkan username, kode pemulihan pribadi, dan kata sandi baru. Server membatasi percobaan dan memberi respons gagal yang tidak membocorkan keberadaan akun.
2. Pemulihan yang berhasil mengonsumsi kode secara atomik, mengganti kata sandi, dan mencabut seluruh sesi lama. Kode yang sudah dipakai tidak dapat digunakan lagi. Pengguna kembali ke Login dan mendapatkan pengganti kode setelah berhasil masuk.
3. Jika kata sandi dan kode pemulihan sama-sama hilang, pengguna menghubungi kanal dukungan. Admin memeriksa identitas dengan bukti dan data yang sudah dikenal, misalnya KTM serta keanggotaan UKM. Username atau NIM saja tidak cukup. Pengurus tidak memperoleh hak reset akun anggota.
4. Admin mencatat pelaku, alasan, dan waktu pemulihan melalui prosedur server, menerbitkan kode sementara sekali pakai dengan masa berlaku terbatas, dan menyerahkannya melalui kanal yang sudah diverifikasi. Pengguna menetapkan kata sandi sendiri. Tidak diperlukan halaman Admin di aplikasi.

### Penyiapan UKM di server

1. Admin menyiapkan nama dan data UKM serta menetapkan username login Pengurus. Server membuat kode UKM acak unik satu kali saat UKM disiapkan.
2. Admin membuat akun Pengurus dengan kata sandi awal dan mengaitkannya dengan UKM tersebut. Server menyimpan hash kata sandi. Pencatatan UKM, akun, dan akses awal dilakukan secara konsisten agar Pengurus dapat masuk setelah proses selesai.
3. Pengurus memilih **UKM** saat login, lalu membuka Kelola UKM. Perubahan atau pencabutan hak Pengurus dilakukan langsung di server oleh Admin dan berlaku pada pemeriksaan akses berikutnya.

### Bergabung menggunakan kode UKM permanen

1. Pengurus melihat dan menyalin kode UKM dari Kelola UKM, lalu membagikannya secara manual. Backend menghasilkan kode dengan generator acak yang aman dan batas unik di database. Tabrakan kode ditangani dengan membuat ulang sebelum menyimpan. Membuka halaman atau menekan Salin tidak membuat kode baru.
2. Anggota yang sudah login membuka **Gabung UKM** dan memasukkan kode. Aplikasi menampilkan nama UKM dan meminta konfirmasi sebelum mengirim permintaan.
3. Backend memeriksa akun aktif, kode yang cocok, status UKM, dan keanggotaan yang sudah ada. Permintaan sah berstatus `pending`, tanpa akses kegiatan UKM. Pengiriman ulang saat permintaan masih menunggu atau pengguna sudah menjadi anggota tidak membuat duplikat.
4. Pengurus UKM terkait memeriksa nama, username, NIM, dan bukti identitas yang diperlukan, lalu menyetujui atau menolak. Persetujuan membentuk atau mengaktifkan satu keanggotaan Anggota, tanpa menaikkan hak menjadi Pengurus. Keputusan berulang atau bersamaan tidak membuat keanggotaan ganda.
5. Permintaan menampilkan status menunggu, disetujui, atau ditolak. Pengajuan ulang setelah ditolak memperbarui permintaan yang sama dan tetap memerlukan keputusan Pengurus. Akun yang ditangguhkan atau anggota yang aksesnya dicabut tidak dapat memperoleh kembali akses hanya dengan memasukkan kode. Pemulihan akses tetap membutuhkan keputusan pihak yang berwenang.
6. Kode permanen dapat digunakan anggota lain setelah permintaan pertama disetujui dan tetap sama setelah waktu berlalu. UKM yang ditangguhkan atau dihapus tidak menerima permintaan baru meskipun kode diketahui. Terapkan pembatasan pencarian kode dan pengajuan agar tidak mudah disalahgunakan.
7. Pengurus dapat mencabut akses anggota di UKM yang dia urus. Perubahan berlaku pada permintaan API berikutnya. Aplikasi memperbarui daftar UKM, kegiatan, dan pengingat saat menyegarkan sesi.

### Kegiatan, presensi, dan hasil

1. Pengurus memilih UKM aktif dan membuat kegiatan dengan lokasi, radius, jadwal, dan jendela presensi.
2. Peserta membuka Detail Kegiatan → Hadir. Aplikasi meminta akses kamera dan lokasi pada saat dibutuhkan, mengambil GPS, mengecek jarak dan jendela waktu untuk memberi umpan balik awal, lalu membuka kamera selfie saat syarat awal terpenuhi.
3. Peserta melihat hasil foto dan dapat mengambil ulang. Setelah foto siap, aplikasi mengirim foto dan koordinat ke server. Publikasi status **Hadir** mengikuti hasil server.
4. Hasil muncul di riwayat pengguna dan rekap Pengurus. Notifikasi konfirmasi dipicu setelah server mengonfirmasi keberhasilan.

### Menu berdasarkan akses

| Kondisi | Arah dan menu |
| --- | --- |
| Belum masuk atau sesi berakhir | Splash → Login/Daftar |
| Anggota tanpa UKM aktif | Empat tab Anggota, aksi Gabung UKM, dan status permintaan. Kegiatan UKM belum tersedia. |
| Anggota dengan keanggotaan aktif | Beranda · Kegiatan · Riwayat · Profil. Beranda menampilkan UKM aktif dan kegiatan terdekat. |
| Pengurus masuk melalui pilihan UKM | Kelola UKM untuk UKM yang dikelola. Tersedia kode UKM, permintaan bergabung, anggota, kegiatan, izin, dan rekap. |

## 4. Pembagian tugas tim

PIC fitur mengerjakan alur dari tampilan sampai integrasi API dan menyertakan bukti pengujian. Affan memiliki infrastruktur dan kontrak keamanan bersama. PIC endpoint per fitur memiliki implementasi dan pengujian integrasi endpoint terkait.

| Anggota | Tanggung jawab dari pembagian awal | Tambahan usulan untuk revisi |
| --- | --- | --- |
| **Rifky Albuchori** | Kerangka proyek dan Clean Architecture, Splash, BottomNav, M4 Presensi, S2 deteksi lokasi palsu. | Pengarah halaman berdasarkan sesi dan akses, integrasi tombol Hadir dari detail kegiatan, build Android release dan koordinasi pengujian perangkat. |
| **Affan Salim Yuan Utomo** | M1 autentikasi, S4 sesi lokal, backend, MySQL, dan deploy HTTPS. | Username/NIM, pemulihan tanpa email, migrasi akun lama, penyiapan Pengurus di server (M10), otorisasi per UKM, serta penghapusan akun dan data. |
| **Ibnu Hafidz** | M3 Kegiatan dan M5 Peta. | Menyelaraskan kontrak lokasi, radius, dan jendela presensi dengan Rifky, serta menyediakan peta rekap dan detail riwayat bersama PIC terkait. |
| **Daniartha Wikus Nugroho** | Tema dan komponen bersama, M6 Riwayat, M9 penanganan error, S3 skor keaktifan. | Desain username/pemulihan, Gabung UKM dengan kode dan persetujuan, Kelola UKM, privasi, aksesibilitas, dan aset listing Google Play. |
| **Khalifa Fattan Ahmad** | M2 Kelompok, M7 Rekap, M8 Notifikasi, S1 Izin. | Daftar UKM, Kelola UKM, kode acak permanen, permintaan/persetujuan, dan pengelolaan anggota untuk UKM yang disiapkan di server. |

### Rifky Albuchori

- Pakai hasil login dan pemulihan sesi dari Affan untuk menentukan halaman awal. Tampilkan tab Beranda, Kegiatan, Riwayat, dan Profil untuk Anggota, serta Kelola UKM milik Khalifa untuk Pengurus dengan akses UKM aktif.
- Lepaskan gerbang Verifikasi Email. Hubungkan keadaan tanpa UKM dan pending dari Khalifa, lalu segarkan akses setelah persetujuan. Uji sesi/pengingat setelah reset kata sandi dan migrasi akun lama bersama Affan.
- Ganti jalur pratinjau dari Beranda dengan **Hadir** dari detail kegiatan. Terima ID kegiatan dan data lokasi bersama Ibnu.
- Lengkapi M4.1–M4.3 dan M4.5–M4.6. Hubungkan pemeriksaan izin, GPS, geofence, waktu, unggahan multipart, hasil API, dan pencegahan duplikat. Pakai kembali alur kamera M4.4 yang sudah tersedia.
- Implementasikan S2 melalui pemeriksaan `isMocked` dan pesan penolakan. Bersama Affan, cek validasi ulang di API dan akses ke file bukti.
- Kriteria serah terima: pengguna bisa mencatat satu presensi sah dari detail kegiatan, dan percobaan di luar radius, di luar waktu, lokasi palsu yang terdeteksi, atau presensi ganda mendapatkan hasil yang tepat. Uji kamera dan GPS di perangkat fisik.

### Affan Salim Yuan Utomo

- Siapkan Express, migrasi MySQL, HTTPS, konfigurasi lingkungan, dan penyimpanan file bukti privat. Lepaskan ketergantungan SMTP dari alur pilot.
- Hubungkan registrasi nama/username/NIM, login Anggota dan UKM, kode pemulihan pribadi, reset kata sandi, keluar, dan pemulihan sesi ke API. Gunakan SQLite untuk metadata sesi sesuai S4 dan penyimpanan aman Android untuk kredensial sesi. Server menyimpan hash kata sandi dan kode pemulihan.
- Dokumentasikan cara Admin menyiapkan UKM, username, kata sandi awal, dan hak Pengurus di server. Jelaskan kontrak `/auth/me` kepada Rifky dan Khalifa. Server memeriksa status akun dan hak Anggota atau Pengurus per UKM. Catat perubahan akses dan penangguhan. Migrasikan akun lama tanpa menghapus akun, riwayat, atau keanggotaan.
- Siapkan alur penghapusan akun dari aplikasi serta halaman publik dan proses penanganannya. Koordinasikan penghapusan file bukti dengan PIC fitur terkait.
- Kriteria serah terima mencakup pemulihan sesi, pencabutan akses sesi, penolakan login UKM untuk akun Anggota tanpa hak Pengurus, login Pengurus yang disiapkan manual, dan migrasi pada database kosong.

### Ibnu Hafidz

- Hubungkan daftar dan detail kegiatan ke UKM aktif. Sediakan form Pengurus untuk membuat, mengubah, dan membatalkan kegiatan, dengan validasi jadwal serta radius.
- Gunakan keanggotaan aktif hasil persetujuan. Permintaan pending/rejected belum memberi akses kegiatan atau titik UKM. Segarkan data setelah persetujuan dan pencabutan akses.
- Implementasikan pemilihan titik di peta OpenStreetMap (`flutter_map`), marker dan lingkaran radius, serta pengisian alamat hasil geocoding. Jika pencarian alamat gagal, tampilkan koordinat sebagai pengganti.
- Serahkan kontrak ID UKM/kegiatan, koordinat, radius meter, dan jadwal UTC ke Rifky. Bekerja dengan Khalifa pada peta rekap dan Daniartha pada peta detail riwayat.
- Kriteria serah terima: kegiatan test yang dibuat Pengurus tampil pada anggota UKM yang sama, data lokasi dapat dipakai oleh M4, dan Pengurus UKM lain gagal membaca atau mengubah kegiatan tersebut.

### Daniartha Wikus Nugroho

- Revisi Figma dan komponen bersama untuk login username, registrasi nama/username/NIM, penyimpanan dan penggunaan kode pemulihan, gabung lewat kode UKM, status permintaan, Kelola UKM, serta penolakan presensi. Keluarkan layar verifikasi email, kirim ulang, undangan email, Ajukan UKM, dan peninjauan Admin dari desain pilot.
- Hubungkan riwayat ke API. Tampilkan kegiatan, UKM, hari, jarak, dan status yang dikembalikan server. Detail menyediakan foto dan titik lokasi bagi pemilik rekamannya.
- Susun tampilan loading, error per kolom, offline, sesi kedaluwarsa, akses ditolak, dan layar kosong. Gunakan komponen yang sama pada fitur lain.
- Implementasikan S3 bersama Khalifa menggunakan sumber status kegiatan dan peserta yang sama dengan rekap. Siapkan screenshot toko dengan akun dan data demo.
- Kriteria serah terima: pengguna hanya melihat riwayat sendiri, tampilan ramah layar kecil dan teks besar, serta pesan error menyebutkan tindakan yang bisa dilakukan.

### Khalifa Fattan Ahmad

- Implementasikan M2 pada UKM yang sudah disiapkan tim internal. Buat kode acak permanen per UKM, form gabung, dan antrean persetujuan. Pakai middleware Affan untuk membatasi akses sesuai UKM yang dikelola.
- Buat Kelola UKM yang memuat kode dan aksi Salin, permintaan bergabung, keputusan setuju/tolak, anggota dan cabut akses, serta halaman UKM yang diikuti. Tambahkan rekap per kegiatan dan export CSV dengan daftar serta jumlah status peserta.
- Hubungkan izin/sakit S1 ke layanan backend, termasuk unggah bukti, keputusan Pengurus, dan status yang tampil pada riwayat serta rekap.
- Jadwalkan pengingat lokal kegiatan dan notifikasi konfirmasi presensi. Perbarui atau batalkan jadwal saat waktu kegiatan berubah, kegiatan dibatalkan, atau akses ke UKM dicabut.
- Kriteria serah terima mencakup kode yang tetap sama dan dapat dipakai beberapa akun, persetujuan tanpa duplikat atau peningkatan hak, pengelolaan anggota dalam UKM yang ditetapkan, rekap dan CSV sesuai data server, serta notifikasi yang mengikuti jadwal terbaru dari server.

## 5. Persyaratan fitur dan kriteria penerimaan

| ID | Perilaku yang dibutuhkan | Bukti selesai |
| --- | --- | --- |
| M1 | Registrasi nama/username/NIM, pilihan login Anggota atau UKM dengan username, pemulihan tanpa email, dan keluar. | Anggota baru langsung dapat login tanpa verifikasi email. Pengurus yang disiapkan di server mencapai Kelola UKM. Akun Anggota tanpa hak Pengurus gagal masuk melalui pilihan UKM. Kode pemulihan tidak dapat dipakai dua kali dan reset mencabut sesi lama. |
| M2 | Satu kode acak permanen per UKM, permintaan bergabung, persetujuan Pengurus, dan pengelolaan anggota. | Satu akun dapat menjadi anggota dua UKM. Kode tetap sama, tidak kedaluwarsa, dan bisa dipakai beberapa akun. Permintaan pending belum memberi akses. Kode salah/UKM nonaktif ditolak. Pengiriman dan persetujuan berulang tidak membuat duplikat. |
| M3 | Pengurus membuat dan mengelola kegiatan UKM dengan lokasi, jadwal, jendela presensi, serta radius minimal 30 meter. | Waktu tutup harus setelah waktu buka. Pengurus dari UKM berbeda ditolak. Pembatalan meminta konfirmasi dan memicu pembaruan jadwal notifikasi setelah sinkronisasi. |
| M4 | Presensi menggunakan GPS, jendela waktu, dan selfie. Server mencatat hasil sah. | Detail setiap subfitur tersedia di bawah tabel ini. |
| M5 | Peta kegiatan menampilkan titik dan radius. Peta Pengurus menampilkan titik presensi peserta dalam rekap. | Pin, radius, dan detail titik cocok dengan data server dan hak akses. |
| M6 | Riwayat pribadi dari yang terbaru dengan detail foto, koordinat, jarak, dan status yang tercatat. | Akses ID milik akun lain ditolak dan hasil server tampil setelah disegarkan. |
| M7 | Rekap per kegiatan, daftar peserta per status, dan export CSV. | Jumlah pada layar cocok dengan CSV dan menggunakan populasi peserta yang sama. Export memberi nama file dan aksi untuk membuka atau membagikannya. |
| M8 | Pengingat lokal sebelum kegiatan serta konfirmasi setelah presensi sah. | Perubahan jadwal atau pembatalan memperbarui pengingat pada sinkronisasi berikutnya. Penolakan izin notifikasi tetap mengizinkan presensi. |
| M9 | Tampilan loading, error, coba lagi, sesi berakhir, serta keadaan kosong. | Pengguna mendapat alasan saat gagal dan dapat melanjutkan alur. Permintaan ulang setelah timeout tidak menggandakan aksi. |
| M10 | Admin membuat data UKM dan akun Pengurus secara manual di server, serta mengurus perubahan akses, pemulihan manual, dan status UKM. | Pengurus yang disiapkan manual dapat masuk dengan username dan kata sandi, lalu hanya mengelola UKM yang ditetapkan. Pencabutan keanggotaan Pengurus berlaku pada permintaan berikutnya. Kode UKM dibuat satu kali. Pemulihan manual memiliki bukti pemeriksaan identitas dan catatan audit. |
| S1 | Anggota mengajukan izin/sakit dan bukti. Pengurus UKM memutuskan. | Status menunggu, disetujui, atau ditolak tampil di riwayat dan rekap. Bukti terlindungi sesuai akses. |
| S2 | Aplikasi memeriksa indikator lokasi palsu yang tersedia dan menolak hasil yang terdeteksi. | Pesan penolakan spesifik tampil. Flag dari perangkat diperlakukan sebagai sinyal, sedangkan validasi jarak dan waktu tetap berjalan di server. |
| S3 | Tampilkan skor kehadiran dari kegiatan yang pengguna berhak ikuti. | Skor menggunakan definisi pembilang dan penyebut yang sama dengan data rekap. Jika belum ada kegiatan yang bisa dihitung, tampilkan keadaan kosong. |
| S4 | Sesi dapat dipulihkan ketika aplikasi dibuka kembali. | Pengguna dengan sesi sah masuk ke halaman yang sesuai. Sesi berakhir atau akun ditangguhkan diarahkan melalui alur masuk yang relevan. |

### Rincian M4 untuk presensi dan selfie

| ID | Implementasi | Status dasar |
| --- | --- | --- |
| M4.1 | Masuk dari detail kegiatan, periksa izin perangkat dan status layanan lokasi. Tampilkan jalan keluar saat izin ditolak atau GPS mati. | Kode terintegrasi. Regresi izin dan akses revisi akun masih perlu diuji. |
| M4.2 | Ambil lokasi saat presensi, tampilkan akurasi, dan hitung jarak dalam meter dari titik kegiatan menggunakan Haversine. | Kode dan fallback GPS ada. HP saat Location Accuracy ditolak belum berhasil diverifikasi sampai selfie dengan koordinat sah. |
| M4.3 | Beri alasan terpisah untuk di luar radius dan di luar waktu. Tampilkan jarak dan radius yang berlaku atau jadwal presensi yang sah. Server menyimpan waktu UTC dan memakai waktunya sendiri untuk keputusan akhir. | Validasi klien/server tersedia. Pembuktian alur perangkat dengan database utama masih terbuka. |
| M4.4 | Ambil selfie langsung dari kamera dengan preferensi kamera depan, pratinjau, ambil ulang, selfie wajib, kompresi kualitas 60 dan maksimum 480 piksel pada tiap sisi, serta simpan sementara. | Alur kamera/pratinjau dan file diuji pada Samsung SM-F946B. Pengiriman ulang diuji dengan simulasi lokal. Batas bukti tersedia pada RIF-03. |
| M4.5 | Kirim file dan koordinat melalui HTTPS multipart. Server mengambil lokasi dan radius kegiatan, menghitung ulang jarak, memeriksa waktu dan keanggotaan, lalu menulis catatan MySQL dengan waktu server. | Klien dan rute backend tersedia. Uji perangkat sampai MySQL, riwayat/rekap, dan bukti privat masih perlu ditutup. |
| M4.6 | Cegah duplikat berdasarkan kombinasi peserta dan kegiatan. Jika kiriman berhasil tetapi respons terputus, klien membaca kembali hasil atau mengulang dengan kunci idempotensi yang sama. | Logika idempotensi dan batas unik tersedia. Regresi koneksi putus/duplikat pada lingkungan demo atau staging perlu bukti. |

Pada konfirmasi, tombol Kirim memberi indikator proses. Jika upload gagal, foto sementara bisa dipakai untuk mencoba lagi selama sesi presensi masih aktif. Setelah berhasil, dibatalkan, atau diganti, salinan sementara milik aplikasi dibersihkan sesuai alurnya. Pesan berhasil mengikuti hasil API.

## 6. Arsitektur, data, dan kontrak API

Aplikasi tetap memakai Flutter Android, `flutter_bloc` untuk state fitur, REST HTTPS, Express, dan MySQL. Pisahkan widget dan BLoC/Cubit di `presentation`, aturan dan kontrak repository di `domain`, serta akses platform, HTTP, dan penyimpanan di `data`. Aplikasi membaca dan menulis MySQL melalui API. Tiap PIC menyiapkan data uji untuk pengembangan dan satu integrasi dengan backend staging.

### Model data yang diusulkan

| Data | Kolom atau aturan utama |
| --- | --- |
| `users` dan `sessions` | Username unik setelah dinormalisasi, nama, NIM, hash kata sandi, status akun, sesi dan status pencabutan. NIM bukan kredensial dan tidak diasumsikan unik lintas kampus. Data email lama dapat dipertahankan sementara untuk migrasi, tanpa menjadi syarat login atau akses. |
| `account_recovery_codes` | ID pengguna, hash kode pribadi, status pemakaian/pencabutan, serta waktu pembuatan. Kode sementara dari pemulihan manual memiliki kedaluwarsa. Jangan menyimpan kode mentah. |
| `user_groups` | Nama, kampus, kontak resmi, status UKM, dan kode acak unik permanen yang disiapkan satu kali. Kode tidak memiliki kedaluwarsa dan tidak dikonsumsi ketika dipakai. |
| `memberships` dan `group_join_requests` | Pasangan `group_id` + `user_id` unik pada masing-masing tabel. Keanggotaan menyimpan peran dan status akses. Permintaan menyimpan status pending/approved/rejected, waktu pengajuan, peninjau, serta waktu keputusan. Permintaan pending tidak dianggap keanggotaan aktif. |
| `events` | UKM, judul, deskripsi, jadwal, waktu buka/tutup presensi, lat/lng, alamat, radius meter, status, dan pencipta. |
| `attendances` | ID kegiatan dan peserta unik untuk presensi sah, koordinat, jarak yang dihitung server, referensi file privat, indikator mock jika tersedia, dan waktu server. |
| `leave_requests` | Kegiatan, peserta, alasan, referensi bukti, status, peninjau, dan waktu keputusan. |

Status penolakan dapat ditampilkan saat percobaan berlangsung. Jika tim ingin menampilkannya di riwayat, simpan percobaan secara terpisah dari catatan Hadir yang unik. Gunakan periode data rekap dan skor yang konsisten, misalnya daftar anggota yang memenuhi syarat ketika jendela presensi dibuka. Tim mengesahkan definisi ini sebelum membangun rekap dan skor.

### Kontrak lintas fitur yang perlu disepakati sebelum integrasi

| API usulan | PIC | Hasil dan tanggung jawab |
| --- | --- | --- |
| `POST /auth/register`, `/auth/login`, `/auth/reset-password`, `/auth/recovery-code`, `/auth/refresh`, `/auth/logout` · `GET /auth/me` | Affan | Registrasi membuat akun Anggota dan menyediakan kode pemulihan awal. Login menggunakan username. Reset memerlukan username, kode pemulihan, dan kata sandi baru. Penerbitan kode pengganti memerlukan sesi sah dan pembuktian kata sandi. `/auth/me` menyediakan profil, status akun, keanggotaan aktif, dan hak per UKM tanpa gerbang verifikasi email. |
| `GET /groups` · `GET /groups/:id/members` · `GET /groups/:id/join-code` · `POST /groups/lookup-code` · `POST /group-join-requests` · `GET /me/group-join-requests` | Khalifa | Daftar keanggotaan aktif, pembacaan kode oleh Pengurus UKM, pratinjau nama UKM dari kode, pengajuan setelah konfirmasi, dan status permintaan sendiri. Lookup memerlukan login dan tidak membocorkan daftar anggota atau informasi privat. |
| `GET /groups/:id/join-requests` · `PATCH /groups/:id/join-requests/:requestId` · `PATCH /groups/:groupId/members/:userId` | Khalifa | Pengurus menyetujui/menolak permintaan dan mencabut akses anggota hanya di UKM yang dia kelola. Persetujuan keanggotaan dilakukan secara atomik. Admin mengubah hak Pengurus melalui prosedur internal di server. |
| `GET /groups/:id/events` · `POST /groups/:id/events` · `GET /events/:id` · `PATCH /events/:id` | Ibnu | Menyediakan ID, status, jadwal UTC, radius meter, dan koordinat. Pembatalan mengikuti aturan kegiatan. |
| `POST /events/:id/attendances` | Rifky | Multipart foto dan koordinat, keputusan server, proteksi ganda, dan hasil yang bisa dicek ulang. |
| `GET /attendances/me` · `GET /attendances/:id` | Daniartha | Riwayat dan detail pemilik. File bukti disajikan melalui akses yang diperiksa server. |
| `GET /events/:id/attendances` · `POST /events/:id/leaves` · `PATCH /leaves/:id` | Khalifa | Rekap kegiatan dan keputusan izin dengan cakupan UKM. Ibnu memakai data rekap untuk peta. |
| `POST /me/deletion-requests` dan formulir permintaan di web publik | Affan | Catat permintaan dari Profil atau web. Verifikasi bahwa pemohon memiliki akun sebelum memproses penghapusan. Daniartha membantu alur Profil. |

Nama rute dapat disesuaikan saat review kontrak. Tetapkan unit meter, waktu UTC berformat ISO 8601, format respons error dan pagination, serta kode error yang stabil. Contoh kode presensi `OUT_OF_RANGE`, `WINDOW_CLOSED`, `MOCKED_LOCATION`, dan `ALREADY_ATTENDED` diperlukan untuk menampilkan tindakan dan pesan yang tepat. Server membatasi ukuran dan tipe file, membersihkan file yang gagal dicatat, serta menyimpan bukti di penyimpanan privat.

## 7. Kualitas aplikasi dan privasi

- **Akses.** Uji dengan dua UKM, termasuk akses langsung ke ID kegiatan, rekap, dan foto. Simpan password dan kode pemulihan dalam bentuk hash di backend. Terapkan pembatasan percobaan login, pemulihan, pencarian kode UKM, dan permintaan bergabung. Pengguna pending belum memperoleh akses UKM. Simpan rahasia server dan kunci signing di penyimpanan yang khusus untuk tim rilis.
- **Foto dan lokasi.** Minta data perangkat saat pengguna memulai presensi. Tampilkan alasan izin dengan bahasa sederhana. Foto hanya tersedia untuk akun yang berhak. Hindari koordinat, foto, token, dan kata sandi dalam log, analitik, maupun screenshot listing.
- **Retensi.** Tim menetapkan masa simpan bukti selfie, lokasi, dan catatan perubahan akses sebelum pilot dengan data nyata. Terapkan penghapusan akun beserta data terkait, kelola pengecualian retensi yang sah jika diperlukan, dan jelaskan kebijakannya ke pengguna. Jalur permintaan tersedia di Profil dan melalui halaman web publik. [Persyaratan penghapusan akun Google Play](https://support.google.com/googleplay/android-developer/answer/13327111)
- **Aksesibilitas dan UX.** Gunakan tema bersama, label ikon untuk pembaca layar, kontras yang cukup, status yang terbaca melalui teks, dan tampilan yang dapat dipakai pada layar kecil serta ukuran teks yang diperbesar. Tunjukkan proses saat jaringan lambat. Simpan input yang masih relevan agar pengguna bisa mencoba ulang.
- **Operasional.** Sediakan lingkungan staging dan produksi, pemantauan error, backup database serta bukti, prosedur pemulihan, dan kontak dukungan yang dijaga tim. Gunakan data contoh pada demo dan akun review.

## 8. Persiapan Google Play

Bagian ini merupakan target distribusi tambahan proyek. Penilaian PPB tidak mewajibkan publikasi Google Play atau staging publik. Untuk demo kelas, backend Express dan MySQL di laptop dapat digunakan jika dapat dijangkau HP dan alur nyata berhasil. Ketentuan Play Console perlu diperiksa lagi pada saat pengajuan rilis, terpisah dari validasi pedoman kelas.

| Tahap | Hasil | Penanggung jawab usulan |
| --- | --- | --- |
| Identitas developer | Pemilik akun Play Console, akun cadangan dengan izin yang sesuai, application ID final, dan kontak dukungan. | Tim menunjuk pemilik akun. Rifky mengoordinasikan build. |
| Build release | AAB ditandatangani dengan upload key, Play App Signing disiapkan, version code naik per rilis, dan konfigurasi menggunakan HTTPS produksi. Target SDK minimal API 36 untuk aplikasi Android baru. Uji build release dan kompatibilitas pustaka native pada perangkat 16 KB. | Rifky dan Affan. [Rilis Android Flutter](https://docs.flutter.dev/deployment/android) · [Target API](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en) · [Kompatibilitas 16 KB](https://developer.android.com/guide/practices/page-sizes) |
| Listing dan App content | Deskripsi, ikon, screenshot, rating konten, deklarasi iklan, sasaran pengguna, kebijakan privasi publik, dan Data safety sesuai pengumpulan data sebenarnya. | Daniartha menyiapkan materi, Affan dan PIC fitur memverifikasi praktik data. [Persiapan review](https://support.google.com/googleplay/android-developer/answer/9859455) · [Data safety](https://support.google.com/googleplay/android-developer/answer/10787469) |
| Akses reviewer | Instruksi berbahasa Inggris di App access, kredensial demo yang dapat digunakan kembali, dan data contoh untuk jalur login Anggota dan UKM. Fitur terkait lokasi memerlukan skenario review yang dapat dijalankan dari luar lokasi kampus menggunakan data demo terisolasi. | Affan menyiapkan akun dan data demo, Rifky dan Khalifa menjalankan verifikasi. [Akses reviewer Google Play](https://support.google.com/googleplay/android-developer/answer/15748846) |
| Pilot dan produksi | Internal testing, perbaikan hasil uji, closed test sesuai jenis akun, lalu pengajuan akses produksi jika diwajibkan. Akun personal yang dibuat setelah 13 November 2023 perlu minimal 12 tester yang ikut terus selama 14 hari sebelum mengajukan akses produksi. | Semua PIC menguji fiturnya. Pemilik Play Console menangani pengajuan. [Persyaratan closed test](https://support.google.com/googleplay/android-developer/answer/14151465) |

## 9. Urutan kerja dan pengujian lintas tim

| Tahap | Pekerjaan paralel | Syarat tahap selesai |
| --- | --- | --- |
| 1. Kontrak dan desain | Affan membuat kontrak username/pemulihan dan penyiapan Pengurus di server. Khalifa mendefinisikan kode permanen, permintaan, dan persetujuan. Daniartha memperbarui Figma. Rifky dan Ibnu menyepakati data kegiatan untuk M4. | Tim dapat menjelaskan akses Anggota dan Pengurus per UKM serta membaca contoh payload untuk sesi, permintaan keanggotaan, kegiatan, dan presensi. |
| 2. Akun dan keanggotaan | Affan menghubungkan username dan pemulihan tanpa email, memigrasikan akun lama, serta menyiapkan akun Pengurus. Khalifa membangun kode UKM dan persetujuan. Rifky menghubungkan navigasi. | UKM A dan UKM B tersedia di staging. Pengurus masuk melalui pilihan UKM. Anggota dapat mendaftar tanpa SMTP, masuk, dan memperoleh akses setelah permintaan disetujui. |
| 3. Kegiatan dan presensi | Ibnu menyelesaikan detail dan lokasi kegiatan. Rifky menghubungkan GPS, selfie, dan API. Daniartha serta Khalifa menghubungkan riwayat dan rekap. | Pengurus membuat kegiatan, anggota presensi dari HP fisik, dan catatan yang sama muncul pada riwayat serta rekap. |
| 4. Stabilitas dan perangkat | Semua PIC menutup kasus error dan menguji akses. Khalifa menyelesaikan notifikasi. Tim menuntaskan fitur tambahan yang masuk cakupan rilis. | Kasus penerimaan kritis lulus pada build release staging dan data tes dapat dibersihkan. |
| 5. Pilot Google Play | Siapkan Play Console, build, akun demo, kebijakan privasi, Data safety, dan umpan balik tester. | Tidak ada masalah terbuka yang membuat pengguna kehilangan data, gagal menjalankan alur inti, atau melihat data di luar haknya. |

| Kasus penerimaan | Hasil yang diharapkan | PIC pengujian |
| --- | --- | --- |
| Siapkan UKM dan akun Pengurus secara manual, lalu masuk melalui pilihan UKM | Pengurus membuka Kelola UKM untuk UKM yang ditetapkan. | Affan dan Rifky |
| Daftar sebagai Anggota, lalu coba masuk melalui pilihan UKM | Registrasi memberikan akses Anggota. Login UKM ditolak untuk akun tanpa hak Pengurus. | Affan dan Rifky |
| Login dari sesi sah, sesi habis, dan akun ditangguhkan | Splash dan navigasi memberi arah yang benar. | Rifky dan Affan |
| Dua anggota memakai kode UKM yang sama setelah aplikasi/server dimulai ulang dan waktu berlalu | Kode tetap sama, dapat dipakai ulang, dan tidak kedaluwarsa. Masing-masing mendapat permintaan pending sendiri. | Khalifa |
| Kode salah, UKM ditangguhkan, atau pengajuan berulang | Pesan sesuai kondisi. Tidak ada akses atau permintaan ganda. | Khalifa |
| Anggota pending membuka kegiatan/presensi langsung atau Pengurus UKM lain mencoba menyetujui | API menolak. Persetujuan dari Pengurus yang tepat menghasilkan satu keanggotaan Anggota. | Khalifa, Ibnu, Rifky, dan Affan |
| Registrasi dan login saat SMTP tidak dikonfigurasi | Anggota dapat masuk tanpa email dan tanpa layar verifikasi. | Affan dan Rifky |
| Reset dengan kode pribadi salah, sudah dipakai, atau kode UKM | Ditolak. Kode pribadi sah hanya berhasil sekali, kata sandi berubah, dan semua sesi lama dicabut. | Affan dan Rifky |
| Migrasi akun lama dan undangan email yang belum diterima | Akun, riwayat, dan hak aktif tetap terhubung. Username tersedia tanpa tabrakan. Undangan lama tidak otomatis menjadi keanggotaan dan diarahkan ke kode UKM. | Affan dan Khalifa |
| Pengurus UKM A membuka rekap atau foto UKM B melalui URL langsung | API menolak akses dan tidak mengirim data UKM B. | Affan, Khalifa, dan Ibnu |
| GPS mati, lokasi di luar radius, jendela sudah tutup, kamera ditolak, atau lokasi palsu terdeteksi | Ada pesan yang sesuai. Percobaan tidak membentuk catatan Hadir. | Rifky dan Daniartha |
| Dua kiriman presensi atau koneksi putus setelah server mencatat | Server menyimpan satu catatan dan aplikasi dapat menemukan hasil yang sudah tercatat. | Rifky dan Affan |
| Pengurus membatalkan kegiatan atau mengubah jadwal | Daftar kegiatan diperbarui. Pengingat menyesuaikan saat sinkronisasi. | Ibnu dan Khalifa |
| Layar kecil, teks besar, jaringan lambat, dan aksesibilitas tombol | Pengguna dapat menyelesaikan alur dan membaca status. | Daniartha dan seluruh PIC |
| Permintaan hapus akun dari aplikasi maupun web | Permintaan tercatat dan tim dapat menjalankan penghapusan data sesuai kebijakan. | Affan dan Daniartha |

Setiap PR mencantumkan ID fitur, hasil uji, dan dampak terhadap kontrak API. Minimal satu anggota lain meninjau PR sebelum merge. Gunakan emulator untuk uji cepat serta perangkat fisik untuk kamera, lokasi, izin perangkat, notifikasi, dan build release. Simpan tes dan rekaman lokal sesuai pengaturan repo. Bagikan hasil pengujian yang diperlukan untuk review dengan data contoh.

## 10. Keputusan operasional sebelum pilot

- **Tim produk dan pemilik Play Console** menetapkan kampus serta UKM peserta, pemilik akun developer, Admin internal yang menyiapkan akun Pengurus, dan kanal dukungan.
- **Affan dan Khalifa** menetapkan format kode acak, kontrak permintaan/persetujuan, data penyiapan UKM, aturan penggantian Pengurus, serta penanganan UKM ditangguhkan. Kode UKM permanen dan tidak kedaluwarsa sudah menjadi keputusan produk, sehingga tidak perlu ditetapkan ulang.
- **Affan, Rifky, dan Daniartha** menetapkan retensi bukti dan waktu penanganan penghapusan akun. Kebijakan publik dan proses backend mengikuti keputusan yang sama.
- **Ibnu, Daniartha, dan Khalifa** menetapkan siapa yang dihitung sebagai peserta per kegiatan dan perlakuan izin dalam skor. Gunakan definisi itu pada masing-masing layar dan ekspor.
- **Rifky dan seluruh PIC** menyepakati perangkat uji serta fitur S1–S3 yang masuk build saat mengajukan rilis produksi.

## 11. Dampak revisi tanpa email dan urutan migrasi

| PIC | Dampak | Perubahan tugas |
| --- | --- | --- |
| Affan | Langsung, besar | AFF-02/03/04/05. Username, NIM, migrasi akun lama, pelepasan gerbang verifikasi/SMTP, kode pemulihan, prosedur bantuan Admin, dan pencabutan sesi setelah reset. |
| Khalifa | Langsung, besar | KHA-01/02/04. Ganti undangan email dengan satu kode permanen per UKM, daftar permintaan, persetujuan/penolakan, serta penyegaran keanggotaan dan pengingat. |
| Daniartha | Langsung | DAN-01/03/05. Revisi Figma dan komponen untuk username, kode pemulihan, kode UKM, antrean dan status permintaan. Perbarui pesan error, privasi, dan screenshot. |
| Rifky | Langsung pada integrasi | RIF-01 serta regresi RIF-02/04/05/06. Hapus tujuan Verifikasi Email, tangani anggota tanpa UKM/pending, perbarui sesi setelah reset/perubahan akses, dan uji ulang presensi serta build. |
| Ibnu | Integrasi dan regresi | IBN-01/03. Gunakan keanggotaan aktif setelah persetujuan untuk kegiatan dan peta. Pastikan pending/rejected tidak mendapat data UKM. Rumus lokasi, radius, dan jadwal tetap mengikuti kontrak sebelumnya. |

1. Affan menyiapkan migrasi username, NIM, pemulihan, dan kontrak sesi. Username akun lama dipetakan secara deterministik serta diperiksa tabrakannya. Tidak menghapus akun atau mengubah ID pengguna. Akun lama tanpa NIM mendapat alur melengkapi data, tanpa kehilangan hak yang sudah aktif.
2. Khalifa dan Affan menyiapkan kode satu kali untuk UKM lama dan baru, tabel permintaan, aturan unik, serta otorisasi. Undangan email yang masih menunggu dinonaktifkan dengan petunjuk meminta kode. Keanggotaan yang sudah aktif tetap berlaku. Migrasi dan penyiapan ulang tidak mengganti kode UKM yang sudah ada.
3. Affan melepaskan kewajiban email dan SMTP dari registrasi, login, reset, undangan, serta pemeriksaan kesiapan layanan. Kolom/token verifikasi lama dapat dipertahankan sementara untuk kompatibilitas data tetapi tidak menjadi syarat akses. Tidak mengatasi revisi dengan menandai semua email sebagai terverifikasi.
4. Daniartha menyerahkan desain. Affan dan Khalifa mengerjakan UI fitur masing-masing, Rifky mengintegrasikan Splash/navigasi, dan Ibnu menyesuaikan konteks kegiatan. Pembaruan kontrak API dan klien dirilis terkoordinasi agar build lama tidak salah membaca status sesi atau permintaan.
5. Semua PIC menguji dua UKM, akun baru/lama, pengajuan berulang, persetujuan bersamaan, penolakan lintas UKM, reset dan pencabutan sesi, lalu alur kegiatan → presensi → riwayat/rekap. Jalankan tanpa konfigurasi SMTP. Hasil tes lama perlu dilengkapi pengujian revisi ini, bukan dianggap bukti revisi sudah selesai.

Tidak ada perubahan implementasi aplikasi yang dinyatakan selesai hanya karena revisi dokumen ini. M3–M9, selfie, geofence, bukti privat, dan notifikasi lokal tetap wajib sesuai cakupan sebelumnya.

## 12. Progress pengembangan

Pembaruan 22 Desember 2026 berdasarkan inspeksi `main` pada [5eece34](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/commit/5eece34), riwayat Git, dan hasil pengujian yang sudah dicatat pada tiket/PR. Audit dokumentasi ini tidak menjalankan ulang seluruh suite atau demo perangkat. Status implementasi, status pengujian, dan keputusan produk dibedakan. Kotak tiket yang terbuka mencakup revisi serta penerimaan yang belum ditutup, bukan selalu berarti kode awal belum ada.

Pembaruan 24 Desember 2026 berdasarkan `main` pada [ddc3ebe](https://github.com/RifkyALB168/absenKuyUAS_SE-48-04/commit/ddc3ebe): PR #61 (gerbang `email_verified` dilepas) dan PR #64 (Google Maps) tergabung. PR #62, #63, #69, dan #70 terbuka menunggu Rifky; bukti yang tercatat adalah bukti lokal. Catatan 24 Desember ini merupakan riwayat. Provider aktif setelah PR #75 adalah OpenStreetMap yang disetujui dosen tanpa kunci API. Bukti simpan/baca ulang MySQL tetap perlu diuji bersama Affan.

| Fitur/pekerjaan | Status pada acuan audit | Bukti dan batas | Kendala dan langkah berikutnya | PIC |
| --- | --- | --- | --- | --- |
| Kerangka, Splash, BottomNav | Selesai untuk kerangka yang sudah digabung | Halaman dan navigasi tersedia, PR #2/#3/#52. Integrasi tujuan tanpa email belum termasuk. | Sesuaikan pengarah dengan kontrak akun dan permintaan baru. | Rifky |
| M1 autentikasi | Revisi selesai (26 Des 2026, `chore/env-example` @ `4712778`) | Username/NIM, kode pemulihan, reset, dan migrasi akun lama. Backend 182/182 di MySQL 8 dan MariaDB. Alur utama dan reset lulus di HP terhadap server HTTPS. | Uji sesi dari aplikasi versi lama di HP. | Affan |
| S4 pemulihan sesi | Selesai pada cakupan sembilan tes lokal yang tercatat, penerimaan server belum ditutup | SQLite, token aman dan pengingat Android asli, respons autentikasi disimulasikan. PR #56 dan RIF-01. | Uji migrasi sesi lama, reset/token dicabut pada server, serta perubahan keanggotaan. | Affan dan Rifky |
| M2 daftar UKM dan anggota | Revisi KHA-02 tergabung di `main` lewat PR #77 (`40dead7`, 25 Des 2026); diperbarui 2 Jan 2027 pada `dedb148` | Kode UKM permanen, lookup, permintaan pending/approved/rejected, antrean Setujui/Tolak, dan Salin kode. Undangan email dijawab `410 INVITATIONS_REPLACED`. Identitas pemohon username/NIM. Akun Pengurus ditolak saat pengajuan dan persetujuan (`ANGGOTA_REQUIRED`). Backend lokal 186 tes (176 lulus, 10 skip khusus MySQL, 0 gagal); Affan mencatat keputusan serentak lulus di MySQL. | Konfirmasi migrasi `010` dan backfill Kode UKM di server bersama Affan. | Khalifa |
| M3 kegiatan | Dalam proses verifikasi penerimaan. PR #61 tergabung di `main` (`4c4cc44`). | Form dan endpoint list/detail/create/update/cancel tersedia. PR #61 melepas gerbang `email_verified` (tes 29 lulus). PR #62 (`77f841d`, 9/9) menguji pending/rejected dan PR #63 (`5de0628`, backend 8/8, mobile 12/12) menguji persetujuan tanpa duplikat; perubahan tes keduanya tidak digabung ke main mengikuti pengaturan tes lokal dan bukan prasyarat perubahan produksi. bl-064: server active-only terverifikasi; G3 empty state selesai di PR #70 (16/16). | Uji simpan-baca ulang MySQL, dua UKM, dan konteks keanggotaan sesudah persetujuan. G1/G2/G5/G6/G7/G8 pada bl-064 terblokir menunggu Khalifa, Affan, dan Rifky. | Ibnu |
| M4 GPS dan selfie | Kamera selesai pada cakupan uji fisik, GPS dan integrasi lanjut masih terbuka | RIF-03 mencatat kamera/pratinjau pada HP. PR #54 memperbaiki klasifikasi GPS. | HP belum mendapat koordinat saat Location Accuracy ditolak. Uji perangkat lain dan lanjutkan sampai selfie. | Rifky |
| M4 submit dan anti-duplikat | Dalam proses verifikasi penerimaan | Multipart, rute server, idempotensi, dan unique key tersedia. | Buktikan satu catatan MySQL pada retry dan konsistensi hasil/foto di riwayat/rekap. | Rifky dan Affan |
| M5 peta | Provider OpenStreetMap terpasang, bukti server belum ditutup | `flutter_map` pada pemilih titik, detail, dan rekap/riwayat; tanpa kunci API. | IBN-04 menguji simpan/baca ulang lokasi di MySQL pada staging. | Ibnu |
| M6 riwayat | Selesai pada cakupan uji otomatis dan E2E MySQL lokal (23 Des 2026, `feat/DAN-02-detail-riwayat-api` @ `30760e6`); uji perangkat fisik/staging belum ditutup | Detail memuat `GET /attendances/:id` (PR #58), token foto disegarkan (`7ceb731`), retensi `NULL`/`404` (`c673bd1`) & filter `ditolak` selaras (`30760e6`). 31/31 tes Flutter, 7/7 tes Node, 4/4 E2E `server.mjs` + MySQL lokal (`absenkuy_db`) lulus (termasuk 403 lintas akun). | Uji ulang pada HP Android fisik, staging HTTPS, dan pasca migrasi akun tanpa email bersama Affan/Rifky. | Daniartha |
| M7 rekap dan CSV | Dalam proses verifikasi penerimaan | Endpoint, tampilan, ekspor, dan pembagian file lokal tersedia. | KHA-07 membandingkan catatan server, layar, file, serta akses Pengurus dua UKM. | Khalifa |
| M8 notifikasi | Dalam proses verifikasi penerimaan | Penjadwal Android dan konfirmasi sesudah hasil presensi tersedia. | Buktikan tampil di HP, perubahan jadwal, pembatalan, pencabutan akses, dan logout. | Khalifa |
| M9 UI/error | Komponen, pemetaan error tanpa email, & audit a11y selesai di sisi Daniartha (23 Des 2026, `feat/DAN-03-a11y-error-audit` @ `73fe1b0`); perbaikan layar PIC lain masih terbuka | `ErrorMapper` mencakup kode revisi tanpa email + `429` + reset non-leaking; `flutter test test/core/` 38/38 lulus (`EventDetailPage` 0 overflow pasca PR #64); temuan lintas PIC dicatat di `docs/generalNotes.md`. | Affan/Ibnu/Khalifa menutup temuan `generalNotes.md` dan memakai `ErrorMapper` pada layar revisi tanpa email; regresi akhir pada DAN-06. | Daniartha dan seluruh PIC |
| M10 penyiapan UKM/Pengurus | Revisi selesai (26 Des 2026, `chore/env-example` @ `4712778`) | Provisioning memakai username/NIM dan mencetak Kode UKM. Pergantian Pengurus dan penangguhan tercatat di `access_audit`. Dua UKM demo tersedia di server. | Sepakati aturan perubahan akses dengan Khalifa. | Affan dan Khalifa |
| S1 izin/sakit | Implementasi tersedia, penerimaan belum ditutup | API/UI pengajuan dan keputusan tersedia. | Uji bukti privat dan konsistensi status riwayat/rekap sesuai aturan peserta. | Khalifa dan Daniartha |
| S2 indikator lokasi palsu | Implementasi tersedia, penerimaan perangkat/server belum ditutup | Pemeriksaan flag dan penolakan klien/server ada. | RIF-05 memerlukan bukti penolakan tanpa membentuk catatan Hadir. | Rifky dan Affan |
| S3 skor keaktifan | Implementasi & uji otomatis/E2E MySQL lokal selesai (23 Des 2026, `feat/DAN-04-skor-keaktifan` @ `7494424`); menunggu pengesahan definisi tim | `GET /attendances/me/score` memakai `isParticipant` dari `recap.mjs`; `ActivityScoreCard` terpasang di Beranda (`MyGroupsPage`) + sinkron dengan `HistoryCubit`. `9/9` tes Node, `35/35` tes Flutter, & `4/4` E2E `server.mjs` + `absenkuy_db` cocok 100% dengan `GET /events/:id/attendances`. | Konfirmasi akhir definisi (`izin_disetujui` dikecualikan dari penyebut) bersama Ibnu/Khalifa dan uji pada perangkat fisik/staging. | Daniartha, Khalifa, dan Ibnu |
| Signing dan runtime 16 KB | Selesai pada cakupan uji lokal x86_64, produksi belum ditutup | PR #55 mencatat AAB bertanda tangan kunci uji dan runtime 16 KB emulator x86_64. | ARM64, URL HTTPS nyata, upload key resmi, serta jalur server masih menunggu. | Rifky dan Affan |
| Dokumentasi pedoman | Diperbarui pada revisi dokumen ini; Progress diperbarui 24 Desember 2026 (`ddc3ebe`) | Problem Statement, solusi, prioritas, progres, matriks, README, dan tiket audit ditambahkan. | Review tim, lampirkan bukti demo, konfirmasi jadwal kelas, dan terus perbarui progres. | Rifky dan seluruh PIC |

### Kendala lintas tim dan langkah penyelesaian

1. Affan menyerahkan kontrak akun username, migrasi, sesi/reset dan lingkungan MySQL yang dapat dipakai tim. Khalifa menyerahkan kode/permintaan/persetujuan. Selama belum tersedia, Rifky dan Ibnu dapat menyiapkan simulasi lokal dengan label yang jelas, tanpa menyatakan integrasi server lulus.
2. Peta sudah memakai OpenStreetMap melalui `flutter_map` tanpa kunci API, setelah dosen menghapus syarat Google Maps (25 Desember 2026). Ibnu menutup bukti simpan/baca ulang koordinat di MySQL melalui IBN-04 pada staging.
3. Bukti demo menyeluruh belum dilampirkan. Daniartha menyiapkan video yang dapat diakses dosen, Rifky mengoordinasikan build/perangkat dan urutan. Rekaman mentah dan file tes tetap lokal, ringkasan serta tautan bukti ditulis setelah tersedia.
4. AFF-07 sudah memisahkan kontrak domain autentikasi dari implementasi HTTP/JSON (26 Desember 2026). Regresi pengingat dan jaringan terputus di HP masih terbuka.
5. Jadwal pengumpulan, hasil validasi judul, kesamaan dengan kelompok lain, dan tanggal presentasi belum dibuktikan oleh kode. RIF-07 mencatat konfirmasi dari kelas/LMS sebelum menyatakan serah terima lengkap.

Setiap pembaruan Progress mencatat tanggal dan commit acuan, perubahan status, jenis pengujian, hasil lulus/gagal/skip, kendala, PIC, serta langkah berikutnya. Bukti lama tidak otomatis berlaku setelah perubahan kontrak. Hindari persentase selesai tanpa dasar pengukuran.

## 13. Pemetaan pedoman dan syarat serah terima

Pedoman acuan adalah Pedoman Project Akhir PPB 2026/2027 yang diberikan tim. Dokumen pedoman tidak disalin ke repository. Status validasi judul tetap mengikuti keputusan dosen, bukan persetujuan internal terhadap PRD.

| Ketentuan | Pemetaan implementasi atau bukti | Status dan penutup pekerjaan |
| --- | --- | --- |
| D.1 Navigation/Routing | Splash, Login, SessionPage, halaman Anggota/Pengurus dan detail | Kode tersedia. RIF-01/RIF-07 menguji urutan nyata dan sesi saat demo. |
| D.2 server-based database, bukan BaaS utama | Express menggunakan pool `mysql2`, MySQL sebagai sumber utama. SQLite hanya metadata sesi. | Sesuai rancangan/kode. AFF-08 membuktikan migrasi kosong dan operasi API pada MySQL. |
| D.3 API Integration | API autentikasi, UKM, kegiatan, presensi, riwayat, rekap, dan izin dipasang pada `server.mjs`. | Kode tersedia. Demo harus memakai API nyata yang dapat dijangkau HP. |
| D.4 local File Storage | File selfie sementara, pembersihan cache, ekspor dan bagikan CSV. | Kode tersedia dan cakupan kamera lokal tercatat. RIF-03/KHA-07 mendemokan file sebenarnya. |
| D.5 Camera | `image_picker`, kamera langsung, pratinjau, ambil ulang. | Uji fisik tercatat. RIF-07 mengulang pada build demo. |
| D.6 State Management | BLoC/Cubit pada login, selfie, UKM, riwayat, rekap, dan penghapusan akun. | Kode tersedia. Setiap PIC menjelaskan state dan tanggung jawabnya saat wawancara. |
| D.7 Error Handling | Komponen bersama, validasi, offline, timeout, kosong, dan sesi/akses. | Kode tersedia. DAN-03/DAN-06 menutup regresi lintas fitur. |
| D.8 Peta (Google Maps pada pedoman) | Koordinat disimpan melalui API; peta memakai OpenStreetMap melalui `flutter_map` tanpa kunci API. Dosen menyetujui penggantian ini pada 25 Desember 2026 karena Google Maps memerlukan akun billing prabayar. | Provider terpasang. Bukti simpan/baca ulang koordinat di MySQL menunggu staging (IBN-04). |
| D.9 Notification | Pengingat kegiatan dan konfirmasi presensi melalui plugin Android. | Kode tersedia. KHA-07 membuktikan tampil, penjadwalan, dan pembatalan. |
| C.3 PRD | Problem Statement, Proposed Solution, Feature List & Prioritization, dan Progress tersedia pada revisi ini. | Terus diperbarui oleh PIC dan diperiksa dosen sesuai mekanisme kelas. |
| C.4 GitHub/README | Nama repo sesuai pola, lima anggota, 207 commit dan 138 non-merge pada acuan audit. README memuat fitur, panduan dan skenario demo. | RIF-07 memeriksa kontribusi nyata, akses dosen dan bukti LMS. DAN-06 melampirkan tautan rekaman demo setelah tersedia. |
| C.1/H.2 teknologi, library dan arsitektur | Package dijelaskan pada README dan manifest. Pemisahan presentation/domain/data menjadi target. | AFF-07 menutup pencampuran HTTP/model data pada domain autentikasi. Semua PIC menjelaskan package dan kode sendiri. |
| B/C.2 orisinalitas dan kontribusi | Konsep UKM/geofence/selfie dan jejak perubahan tersedia. | Kesamaan judul, persetujuan dosen, dan kontribusi manusia tidak disimpulkan hanya dari jumlah commit. Masing-masing pemilik akun mengonfirmasi pemetaan identitas Git secara jujur. |
| E/F pengumpulan dan presentasi | Link repository, aplikasi siap jalan, sekitar 10 menit pemaparan/demo dan 5 menit tanya jawab. | Pengajuan judul minggu ke-5, pengumpulan minggu ke-6, batas commit H-1, dan hadir minimal 10 menit sebelumnya perlu dicocokkan dengan kalender kelas. RIF-07 mengoordinasikan, seluruh anggota wajib hadir. |

### Bukti minimum sebelum dinyatakan siap demo

- Build Android yang dapat dijalankan, server dan MySQL yang dapat dijangkau, serta data demo dua UKM dengan akun berizin berbeda.
- Demonstrasi sembilan kategori wajib, termasuk simpan dan baca ulang lokasi, kamera/file nyata, API dan catatan MySQL, serta notifikasi yang benar-benar tampil.
- Catatan hasil uji dengan tanggal, commit, perangkat, jenis database, dan batas pengujian. Mode simulasi tidak menggantikan bukti alur utama server.
- Penyelesaian kesesuaian peta, tautan demo yang dapat diakses dosen, PRD progres terbaru, dan konfirmasi mekanisme/jadwal pengumpulan.
- Pemahaman individu atas class, function, state management, arsitektur, library, dan kontribusi masing-masing. Seluruh anggota menyiapkan wawancara teknis serta hadir sesuai jadwal.

Backend demo lokal yang berjalan di laptop dapat memenuhi integrasi server bila HP mengakses API dan MySQL nyata. Uji HTTPS staging, ARM64 16 KB, serta kesiapan Play Console tetap menjadi syarat target rilis proyek, tetapi tidak dijadikan syarat tambahan yang seolah tertulis pada pedoman kelas.
