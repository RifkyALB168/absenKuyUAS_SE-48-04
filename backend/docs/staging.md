# Staging untuk uji di HP

PIC: Affan. Cara membuka backend di laptop ke internet lewat Cloudflare Quick Tunnel,
supaya aplikasi di HP fisik bisa diuji dengan HTTPS.

Ini hanya untuk **uji internal**. Alamat `*.trycloudflare.com` berubah setiap tunnel
dijalankan ulang, dan mati saat laptop tidur atau terminal ditutup. Untuk reviewer
Play Store, dibutuhkan server tetap dengan domain HTTPS permanen.

## Yang dibutuhkan

- Backend sudah bisa jalan lokal (lihat [README](../README.md)) dan semua migrasi
  sudah dijalankan.
- `cloudflared` terpasang. Di Windows biasanya ada di
  `C:\Program Files (x86)\cloudflared\cloudflared.exe`.
- Flutter dan HP Android dengan USB debugging aktif.

## Langkah

### 1. Nyalakan tunnel (terminal 1)

```bash
cloudflared tunnel --url http://localhost:3000
```

Di Git Bash, bila `cloudflared` tidak ada di PATH:

```bash
"/c/Program Files (x86)/cloudflared/cloudflared.exe" tunnel --url http://localhost:3000
```

Salin alamat `https://<acak>.trycloudflare.com` yang dicetak.

### 2. Atur `.env`

```
TRUST_PROXY=1
APP_URL=https://<acak>.trycloudflare.com
PUBLIC_BASE_URL=https://<acak>.trycloudflare.com
```

Tanpa garis miring di akhir.
- `APP_URL` dipakai untuk tautan di email. Bila masih `localhost`, tautan
  verifikasi, reset sandi, dan hapus akun tidak bisa dibuka dari HP.
- `TRUST_PROXY=1` membuat pembatasan laju membaca IP asli pengguna, bukan IP
  tunnel.

`.env` hanya dibaca saat server mulai. Restart server setiap kali `.env` diubah.

### 3. Jalankan server (terminal 2)

```bash
cd backend
NODE_ENV=production npm start
```

Di CMD: `set "NODE_ENV=production" && npm start` (tanda kutip mencegah spasi ikut masuk ke nilai).

`NODE_ENV=production` menjalankan Express dalam mode produksi (tanpa detail galat di
respons) dan mematikan `INVITATION_DEV_LOG`, sehingga token undangan tidak dicetak
ke terminal.

Cek dari browser HP:
- `<alamat>/health` → `"status":"success"`
- `<alamat>/health/db` → `"status":"success"`

`<alamat>/` membalas `Cannot GET /`. Itu wajar karena tidak ada rute di `/`.

### 4. Siapkan data uji (terminal 3)

Akun Pengurus dan UKM:

```bash
cd backend
node scripts/provision-ukm.mjs
```

Catat **ID UKM** yang dicetak. Pakai email dengan domain `@example.com` agar tidak
ada email yang terkirim ke orang sungguhan.

Akun Anggota: daftar dari aplikasi atau lewat `POST /auth/register`.

Kegiatan uji, dengan koordinat tempat uji (tekan lama di Google Maps untuk
menyalinnya):

```bash
npm run seed:test-event -- --group <ID_UKM> --user <email_anggota> --lat <lat> --lng <lng> --radius 100
```

- `--user` menandai email Anggota terverifikasi dan menjadikannya anggota aktif
  UKM itu.
- Jendela presensi dibuka 1 jam sebelum dan ditutup 3 jam sesudah skrip dijalankan.
- Radius minimal 30 m. 100 m memberi kelonggaran untuk GPS di dalam ruangan.

Untuk memindahkan lokasi kegiatan yang sudah ada:

```sql
UPDATE events SET lat = <lat>, lng = <lng> WHERE id = <ID_KEGIATAN>;
```

Lupa password akun uji: `npm run recovery:issue`, lalu pakai kodenya di Lupa Kata Sandi.

### 5. Jalankan aplikasi di HP

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=https://<acak>.trycloudflare.com
```

## Daftar uji

- [ ] Login Anggota (mode Anggota). Kegiatan uji muncul.
- [ ] Presensi dengan selfie berhasil, dan file baru muncul di
      `backend/uploads/attendance/`.
- [ ] `<alamat>/uploads/attendance/<nama file>` membalas 404 (foto tidak publik).
- [ ] Kirim presensi ulang ditolak `ALREADY_ATTENDED`.
- [ ] Riwayat Anggota menampilkan presensi dan fotonya.
- [ ] Login Pengurus (mode UKM). Rekap memuat Anggota, dan foto bukti terbuka.
- [ ] Pengurus UKM lain ditolak membuka rekap atau foto.
- [ ] Hapus akun dari Profil (akun uji terpisah) tampil sukses, dan tautan
      `Pratinjau email:` muncul di terminal server.

## Keamanan

- Selama tunnel menyala, laptop bisa diakses dari internet. Jangan taruh data asli,
  dan matikan tunnel serta server (Ctrl+C) setelah selesai.
- Jangan commit `.env`. Bagikan akun uji lewat kanal tim, bukan lewat repo.
- Jangan uji hapus akun dengan akun utama; penghapusan bersifat permanen.
