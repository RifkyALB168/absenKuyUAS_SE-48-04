# Autentikasi dan akun

PIC: Affan (tiket AFF-03, AFF-04, AFF-05). Kode: `src/auth/`.

Dokumen ini menjelaskan cara kerja login, sesi, kode pemulihan, reset kata sandi,
dan middleware akses yang dipakai fitur lain. Penghapusan akun ada di
[hapus-akun-dan-retensi.md](hapus-akun-dan-retensi.md).

## Ringkasan

- Registrasi publik hanya membuat akun **Anggota**. Hak Pengurus UKM tidak pernah
  berasal dari input klien; hak itu hanya ada di tabel `memberships`
  (`role = 'pengurus_ukm'`). Akun Pengurus dibuat dengan `scripts/provision-ukm.mjs`.
- Login menghasilkan JWT berumur 7 hari. Hash SHA-256 token disimpan di tabel
  `sessions`, dan **setiap permintaan** dicek ke database. Logout, reset kata sandi,
  penangguhan akun, dan penghapusan akun langsung berlaku tanpa menunggu token habis.
- Semua galat memakai format yang sama:

  ```json
  { "status": "error", "code": "SESSION_INVALID", "message": "..." }
  ```

  `code` stabil dan dipakai Flutter untuk memilih pesan atau aksi. `message` boleh
  berubah.

## Endpoint

Semua body berupa JSON. Endpoint bertanda 🔒 butuh header
`Authorization: Bearer <token>`.

| Metode | Rute | Keterangan |
|---|---|---|
| POST | `/auth/register` | Buat akun Anggota |
| POST | `/auth/login` | Masuk sebagai Anggota atau Pengurus UKM |
| GET 🔒 | `/auth/me` | Profil, keanggotaan, kebutuhan kode pemulihan |
| PATCH 🔒 | `/auth/me` | Lengkapi NIM akun lama |
| POST 🔒 | `/auth/refresh` | Tukar token dengan token baru |
| POST 🔒 | `/auth/logout` | Cabut token yang sedang dipakai |
| POST | `/auth/reset-password` | Reset kata sandi dengan kode pemulihan |
| POST 🔒 | `/auth/recovery-code` | Buat kode pemulihan pengganti |

### POST /auth/register

```json
{ "nama": "Budi", "username": "budi", "nim": "1202220001", "password": "minimal6" }
```

Nama kolomnya `nama`, bukan `name`. Nama maksimal 100 karakter, username 3-50
karakter (huruf, angka, `.`, `_`, `-`; disimpan huruf kecil), NIM 3–30
karakter (huruf, angka, `.`, `/`, `-`, tanpa spasi), password minimal 6 karakter.
NIM boleh sama pada akun berbeda; username tetap unik. Jalankan migrasi
`014_allow_shared_nim.sql` melalui `npm run migrate` sebelum memakai kontrak ini.

- `201`: `data = { user: { id, nama, username, nim, status }, recoveryCode }`.
  `recoveryCode` hanya muncul pada respons ini; aplikasi harus langsung
  menampilkannya. Akun langsung dapat login.
- `400 VALIDATION_ERROR`, `409 USERNAME_TAKEN`.

### POST /auth/login

```json
{ "username": "budi", "password": "...", "loginAs": "anggota" }
```

`loginAs` bernilai `anggota` (bawaan) atau `ukm`. Dengan `ukm`, login hanya berhasil
bila akun punya keanggotaan aktif sebagai Pengurus di UKM yang aktif.

Akun Pengurus dan Anggota harus terpisah. Akun yang mempunyai penetapan
`pengurus_ukm` pada keanggotaan tidak dapat memakai `loginAs = 'anggota'`,
termasuk jika hak kelolanya sudah dinonaktifkan. Penonaktifan tidak mengubahnya
menjadi akun peserta. Server mengirim `data.accountRole` (`anggota`/`pengurus`)
pada login dan `/auth/me`; Flutter memeriksanya saat login dan pemulihan sesi.
Sesi lama yang tersimpan pada jalur berbeda dicabut dan diarahkan masuk ulang.

Endpoint peserta memakai `requireAnggotaAccount`: Pengurus tidak bisa meminta
bergabung, mengirim Hadir, atau mengajukan izin di UKM mana pun. Akses meninjau
anggota, izin, dan rekap UKM yang dikelola tetap diperiksa per UKM.

Respons `200`:

```json
{
  "status": "success",
  "message": "Login berhasil.",
  "data": {
    "token": "<JWT>",
    "expiresAt": "2026-12-26T10:00:00.000Z",
    "loginAs": "anggota",
    "user": {
      "id": 1, "nama": "Budi", "username": "budi", "nim": "1202220001", "status": "active"
    },
    "memberships": [
      { "groupId": 3, "groupName": "coding", "role": "anggota", "joinedAt": "..." }
    ],
    "needsRecoveryCode": false
  }
}
```

`needsRecoveryCode` bernilai `true` bila akun belum punya kode pemulihan pribadi yang
aktif: akun lama, atau akun yang baru memakai kodenya untuk reset. Aplikasi lalu
mengarahkan pengguna membuat kode lewat `POST /auth/recovery-code`. Nilai ini tidak
membatasi akses fitur. `nim` bernilai `null` pada akun lama yang belum melengkapinya.

Galat:
- `400 VALIDATION_ERROR`: username atau password kosong, atau `loginAs` tidak dikenal.
- `401 INVALID_CREDENTIALS`: username tidak terdaftar atau password salah. Waktu
  respons dibuat sama untuk kedua kasus agar keberadaan akun tidak bocor.
- `403 ACCOUNT_INACTIVE`: akun `inactive`, `suspended`, atau `deleted`. Dicek setelah
  password benar.
- `403 NOT_PENGURUS`: `loginAs = 'ukm'` untuk akun tanpa hak Pengurus.
- `403 LOGIN_MODE_MISMATCH`: akun Pengurus mencoba pilihan Anggota.

### GET /auth/me

Sumber kebenaran navigasi Flutter. Dihitung ulang setiap kali dipanggil.

```json
{ "data": { "user": { ... }, "memberships": [ ... ], "canManage": true, "needsRecoveryCode": false } }
```

`role` di `memberships` sudah diterjemahkan: `user` menjadi `anggota`,
`pengurus_ukm` menjadi `pengurus`. `canManage` bernilai `true` bila minimal satu
keanggotaan berperan `pengurus`. Hanya keanggotaan `active` pada UKM `active` yang
ikut.

### POST /auth/refresh

Tanpa body. Menerbitkan sesi baru 7 hari (`data = { token, expiresAt }`), lalu
mencabut token lama. Klien wajib menyimpan token baru; token lama langsung ditolak.
Satu token hanya dapat ditukar sekali; percobaan kedua dibalas `401 SESSION_INVALID`.
Login, refresh, dan reset kata sandi mengunci baris akun yang sama, sehingga tidak ada
sesi yang lolos dari pencabutan saat permintaannya bersamaan.

### POST /auth/logout

Tanpa body. Mencabut token yang dipakai di header. Sesi di perangkat lain tetap
berlaku.

### Kode pemulihan dan reset kata sandi (AFF-04)

Setiap akun punya paling banyak satu kode aktif berbentuk `XXXX-XXXX-XXXX-XXXX`.
Kode ini berbeda dari Kode UKM (8 karakter). Server hanya menyimpan hash SHA-256;
kode mentah muncul sekali saat diterbitkan dan tidak dicatat di log. Masukan boleh
huruf kecil, memakai spasi, atau tanpa tanda hubung.

`POST /auth/reset-password`

```json
{ "username": "budi", "code": "AKY7-9M2P-4X8Q-H3VK", "password": "sandiBaru" }
```

- `200`: kata sandi berganti, kode terpakai, dan **semua sesi** akun dicabut dalam
  satu transaksi. Tidak ada token pada respons; aplikasi mengarahkan ke Login, lalu
  `needsRecoveryCode` bernilai `true`.
- `400 RECOVERY_INVALID`: respons yang sama untuk username tidak ada, akun tidak
  aktif, serta kode salah, terpakai, dibatalkan, atau kedaluwarsa.
- `400 VALIDATION_ERROR`: isian kosong atau password kurang dari 6 karakter. Kode
  tidak terpakai pada kasus ini.

`POST /auth/recovery-code` 🔒 (alias: `/auth/recovery-code/rotate`)

```json
{ "password": "kata sandi saat ini" }
```

- `200`: `data = { recoveryCode }`. Kode lama langsung batal.
- `401 INVALID_CREDENTIALS`: kata sandi salah; kode lama tetap berlaku. **Sesi masih
  sah**, jadi klien tidak boleh menghapus sesi hanya karena status `401` ini. Bedakan
  dengan `SESSION_INVALID`.

### Bantuan Admin

Dipakai saat pengguna kehilangan kata sandi dan kode pemulihan. Tidak ada UI Admin,
dan Pengurus UKM tidak berhak mereset akun anggota.

1. Pengguna menghubungi kanal dukungan tim.
2. Admin memeriksa bukti yang sudah dikenal, misalnya KTM **dan** keanggotaan UKM.
   Username atau NIM saja tidak cukup.
3. Di server, jalankan `npm run recovery:issue`. Cocokkan data yang ditampilkan, lalu
   isi bukti, kanal, dan alasan. Jangan menulis nomor identitas lengkap di isian itu.
4. Serahkan kode lewat kanal yang sudah diverifikasi. Kode berlaku **60 menit**,
   sekali pakai, dan membatalkan kode sebelumnya.
5. Pengguna memakai kode di Lupa Kata Sandi dan menetapkan sandinya sendiri. Admin
   tidak pernah menetapkan kata sandi.

Pelaku, alasan, dan waktu tersimpan di `account_recovery_audit`.

## Sesi

| Kolom `sessions` | Arti |
|---|---|
| `token_hash` | SHA-256 dari JWT. Token asli tidak pernah disimpan. |
| `expires_at` | Waktu habis, sama dengan `exp` di JWT (7 hari) |
| `revoked_at` | Diisi saat logout, refresh, atau reset kata sandi |

JWT berisi `sub` (ID pengguna) dan `jti` (UUID acak, agar dua login dalam detik yang
sama tetap menghasilkan token berbeda).

Urutan pemeriksaan `authenticate`:
1. Header `Bearer` tidak ada: `401 AUTH_REQUIRED`.
2. Tanda tangan atau `exp` JWT tidak sah: `401 SESSION_INVALID`.
3. Sesi tidak ada di database, sudah dicabut, atau lewat `expires_at`:
   `401 SESSION_INVALID`.
4. Status akun bukan `active`: `403 ACCOUNT_INACTIVE`.
5. Berhasil: `req.user = { id, nama, username, nim, status }`.

`JWT_SECRET` kosong menghasilkan `500 SERVER_MISCONFIGURED`.

### Di sisi Flutter (AFF-05)

Kode: `mobile/lib/features/auth/domain/services/session_service.dart`,
`mobile/lib/data/session/token_store.dart`, `mobile/lib/data/database/database_helper.dart`.

- Pilihan **Tetap masuk** menentukan persistensi login. Jika tidak dicentang,
  metadata dan token hanya berada di memori proses; membuka aplikasi setelah
  prosesnya ditutup meminta login ulang. Jika dicentang, token disimpan di
  `flutter_secure_storage` (`TokenStore`). Tabel SQLite `sessions`
  hanya menyimpan metadata (`expires_at`, data pengguna, mode login). Token dari build
  lama yang masih tersimpan di SQLite dipindahkan ke secure storage saat upgrade.
  `DatabaseHelper.getSession()` tetap mengembalikan kunci `token` agar kode lama
  berjalan. Logout dan penolakan sesi menunggu pembersihan pengingat selesai.
- Saat aplikasi dibuka, `SessionService.restore()`:
  - `expires_at` sudah lewat: sesi dihapus tanpa bertanya ke server.
  - Memanggil `/auth/me`. Bila dibalas `401` atau `403 ACCOUNT_INACTIVE`, sesi
    dihapus dan pengguna diarahkan ke Login.
  - Jaringan putus, timeout, `5xx`, atau `429`: sesi **dipertahankan** dengan status
    `unreachable`, agar pengguna tidak logout hanya karena offline.
  - Sesi akun lama (skema SQLite v3 ke bawah) tetap berlaku setelah pembaruan. Kolom
    email lokal dibuang; username dan NIM diisi dari `/auth/me`.
  - Sesi sah yang tersisa 2 hari atau kurang diperbarui otomatis lewat
    `/auth/refresh`.

- Saat aplikasi sedang dipakai, `ApiClient` menghapus sesi lokal dan pengingat begitu
  server membalas `SESSION_INVALID` atau `ACCOUNT_INACTIVE`. Token dibandingkan dulu
  agar jawaban lama tidak menghapus sesi dari login baru.

## Middleware untuk fitur lain

Impor dari `src/auth/auth.middleware.mjs`. Semuanya dipasang **setelah**
`authenticate`.

| Middleware | Syarat | Galat |
|---|---|---|
| `requireGroupMember(param = 'groupId')` | Anggota aktif UKM di `req.params[param]` | `400 INVALID_ID`, `403 GROUP_ACCESS_DENIED` |
| `requireGroupPengurus(param = 'groupId')` | Seperti di atas + berperan Pengurus | Sama, ditambah `403 PENGURUS_REQUIRED` |
| `requireObjectInGroup({ resource, idParam, pengurusOnly })` | Cari UKM pemilik objek, lalu cek seperti di atas | Ditambah `404 NOT_FOUND` |

Middleware grup mengisi `req.membership = { groupId, role: 'anggota' | 'pengurus' }`.
`requireObjectInGroup` juga mengisi `req.objectGroupId`.

Contoh:

```js
import {
  authenticate,
  requireGroupPengurus,
  requireObjectInGroup,
} from '../auth/auth.middleware.mjs';

router.get('/groups/:groupId/members', authenticate, requireGroupPengurus(), handler);
router.get('/events/:id/recap', authenticate,
  requireObjectInGroup({ resource: 'event', pengurusOnly: true }), handler);
```

Saat ini `requireObjectInGroup` hanya mengenal `resource: 'event'`. Tambahkan tabel
lain di `GROUP_SCOPED_RESOURCES` bila tabelnya punya `group_id`. Nama tabel dan
kolom sengaja tidak berasal dari input.

## Pembatasan laju

Disimpan di memori (`src/auth/auth.rate-limit.mjs`). Cukup untuk satu instance
server. Bila server dijalankan lebih dari satu instance, pindahkan ke Redis atau
database. Bila melewati batas: `429 RATE_LIMITED` dengan header `Retry-After` (detik).

| Rute | Batas |
|---|---|
| `/auth/register` | 20 per jam per IP |
| `/auth/login` | 30 per 15 menit per IP, 10 per 15 menit per username |
| `/auth/reset-password` | 30 per jam per IP, 5 per jam per username |
| `/auth/recovery-code` | 5 per jam per akun |

Di belakang tunnel atau reverse proxy, isi `TRUST_PROXY=1`. Tanpa itu, semua
pengguna terlihat dari satu IP (milik proxy) dan saling menghabiskan kuota.

## Kode galat

| HTTP | `code` | Kapan |
|---|---|---|
| 400 | `VALIDATION_ERROR` | Input kosong atau tidak valid |
| 400 | `INVALID_NIM` | Format NIM tidak valid saat melengkapi profil |
| 400 | `RECOVERY_INVALID` | Username atau kode pemulihan tidak valid |
| 400 | `INVALID_ID` | ID UKM atau objek di rute bukan angka |
| 401 | `AUTH_REQUIRED` | Header `Authorization` tidak ada |
| 401 | `SESSION_INVALID` | Token tidak sah, dicabut, atau kedaluwarsa |
| 401 | `INVALID_CREDENTIALS` | Username atau password salah |
| 403 | `ACCOUNT_INACTIVE` | Akun tidak `active` |
| 403 | `NOT_PENGURUS` | Login mode UKM tanpa hak Pengurus |
| 403 | `GROUP_ACCESS_DENIED` | Bukan anggota aktif UKM tersebut |
| 403 | `PENGURUS_REQUIRED` | Aksi khusus Pengurus UKM |
| 404 | `NOT_FOUND` | Objek tidak ada |
| 409 | `USERNAME_TAKEN` | Username sudah terdaftar |
| 409 | `NIM_ALREADY_SET` | NIM akun sudah terisi dan tidak dapat ditimpa |
| 429 | `RATE_LIMITED` | Terlalu banyak percobaan |
| 500 | `SERVER_ERROR` | Galat tak terduga (detailnya hanya di log server) |
| 500 | `SERVER_MISCONFIGURED` | `JWT_SECRET` belum diisi |

## Skrip

| Perintah | Kegunaan |
|---|---|
| `node scripts/provision-ukm.mjs` | Buat UKM baru beserta akun Pengurus-nya. Mencetak ID UKM, Kode UKM, dan kode pemulihan Pengurus. |
| `npm run access:manage` | Ganti Pengurus, keluarkan anggota, serta tangguhkan akun atau UKM. Lihat [kelola-akses.md](kelola-akses.md). |
| `npm run recovery:issue` | Terbitkan kode pemulihan sementara (Bantuan Admin). |

## Tabel terkait

- `users` (migrasi 001): `status` = `active` / `inactive` / `suspended` / `deleted`,
  `username` dan `nim` (011), `password_changed_at`.
- `sessions` (001).
- `memberships` (002): `role` = `user` / `pengurus_ukm`,
  `status` = `pending` / `active` / `inactive` / `rejected`.
- `account_recovery_codes` dan `account_recovery_audit` (012): hash kode pemulihan dan
  catatan penerbitan, penggantian, serta pemakaiannya.
- `auth_tokens` (006, diperluas 007): sisa alur email lama. Tidak dipakai lagi; barisnya
  hanya dibersihkan saat akun dihapus.
