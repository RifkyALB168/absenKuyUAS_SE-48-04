# Autentikasi dan akun

PIC: Affan (tiket AFF-03, AFF-04, AFF-05). Kode: `src/auth/`.

Dokumen ini menjelaskan cara kerja login, sesi, verifikasi email, reset kata sandi,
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
| GET 🔒 | `/auth/me` | Profil, status verifikasi, keanggotaan |
| POST 🔒 | `/auth/refresh` | Tukar token dengan token baru |
| POST 🔒 | `/auth/logout` | Cabut token yang sedang dipakai |
| POST | `/auth/verify-email` | Pakai token verifikasi email |
| POST | `/auth/resend-verification` | Kirim ulang email verifikasi |
| POST | `/auth/forgot-password` | Kirim email reset kata sandi |
| POST | `/auth/reset-password` | Pakai token reset kata sandi |

### POST /auth/register

```json
{ "nama": "Budi", "email": "budi@example.com", "password": "minimal6" }
```

Nama kolomnya `nama`, bukan `name`. Nama maksimal 100 karakter, password minimal
6 karakter, email disimpan huruf kecil.

- `201`: `data = { id, nama, email }`. Email verifikasi dikirim di latar belakang
  bila SMTP terpasang; gagal kirim tidak membatalkan registrasi.
- `400 VALIDATION_ERROR`, `409 EMAIL_TAKEN`.

### POST /auth/login

```json
{ "email": "budi@example.com", "password": "...", "loginAs": "anggota" }
```

`loginAs` bernilai `anggota` (bawaan) atau `ukm`. Dengan `ukm`, login hanya berhasil
bila akun punya keanggotaan aktif sebagai Pengurus di UKM yang aktif.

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
      "id": 1, "nama": "Budi", "email": "budi@example.com", "status": "active",
      "emailVerified": true, "emailVerifiedAt": "2026-12-19T09:00:00.000Z"
    },
    "memberships": [
      { "groupId": 3, "groupName": "coding", "role": "anggota", "joinedAt": "..." }
    ]
  }
}
```

Galat:
- `400 VALIDATION_ERROR`: email atau password kosong, atau `loginAs` tidak dikenal.
- `401 INVALID_CREDENTIALS`: email tidak terdaftar atau password salah. Waktu
  respons dibuat sama untuk kedua kasus agar keberadaan akun tidak bocor.
- `403 ACCOUNT_INACTIVE`: akun `inactive`, `suspended`, atau `deleted`. Dicek setelah
  password benar.
- `403 NOT_PENGURUS`: `loginAs = 'ukm'` untuk akun tanpa hak Pengurus.

### GET /auth/me

Sumber kebenaran navigasi Flutter. Dihitung ulang setiap kali dipanggil.

```json
{ "data": { "user": { ... }, "memberships": [ ... ], "canManage": true } }
```

`role` di `memberships` sudah diterjemahkan: `user` menjadi `anggota`,
`pengurus_ukm` menjadi `pengurus`. `canManage` bernilai `true` bila minimal satu
keanggotaan berperan `pengurus`. Hanya keanggotaan `active` pada UKM `active` yang
ikut.

### POST /auth/refresh

Tanpa body. Menerbitkan sesi baru 7 hari (`data = { token, expiresAt }`), lalu
mencabut token lama. Klien wajib menyimpan token baru; token lama langsung ditolak.

### POST /auth/logout

Tanpa body. Mencabut token yang dipakai di header. Sesi di perangkat lain tetap
berlaku.

### Verifikasi email dan reset kata sandi

| Rute | Body | Hasil |
|---|---|---|
| `/auth/verify-email` | `{ token }` | `200`, atau `400 TOKEN_INVALID` |
| `/auth/resend-verification` | `{ email }` | Selalu `200` dengan pesan yang sama |
| `/auth/forgot-password` | `{ email }` | Selalu `200` dengan pesan yang sama |
| `/auth/reset-password` | `{ token, password }` | `200`, atau `400 TOKEN_INVALID` |

- `resend-verification` dan `forgot-password` membalas sama untuk email terdaftar
  maupun tidak, agar daftar akun tidak bisa ditebak. Email hanya dikirim ke akun
  `active` (dan, untuk verifikasi, yang belum terverifikasi).
- Keduanya membalas `503 EMAIL_SERVICE_UNAVAILABLE` bila SMTP atau `APP_URL` belum
  diisi.
- Token verifikasi dan token reset berlaku **30 menit** dan hanya bisa dipakai sekali.
  Meminta token baru mencabut token lama yang belum dipakai.
- Password baru divalidasi (minimal 6 karakter) **sebelum** token dipakai, supaya
  tautan tidak hangus karena salah ketik.
- Reset kata sandi berhasil akan **mencabut semua sesi** akun itu. Pengguna harus
  login ulang di semua perangkat.

## Halaman dari email

Tautan di email membuka halaman HTML dari server, bukan aplikasi. Alamatnya dibentuk
dari `APP_URL`.

| Rute | Isi |
|---|---|
| `GET/POST /verify-email?token=...` | Tombol konfirmasi verifikasi email |
| `GET/POST /reset-password?token=...` | Form kata sandi baru |

GET hanya menampilkan form, sedangkan token baru dipakai saat form dikirim (POST).
Dengan begitu, pemindai tautan di klien email tidak menghabiskan token. Halaman
dikirim dengan `Cache-Control: no-store`, `Referrer-Policy: no-referrer`, dan
Content-Security-Policy yang ketat.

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
5. Berhasil: `req.user = { id, nama, email, status, emailVerified, emailVerifiedAt }`.

`JWT_SECRET` kosong menghasilkan `500 SERVER_MISCONFIGURED`.

### Di sisi Flutter (AFF-05)

Kode: `mobile/lib/features/auth/domain/services/session_service.dart`,
`mobile/lib/data/session/token_store.dart`, `mobile/lib/data/database/database_helper.dart`.

- Token disimpan di `flutter_secure_storage` (`TokenStore`). Tabel SQLite `sessions`
  hanya menyimpan metadata (`expires_at`, data pengguna, mode login). Token dari build
  lama yang masih tersimpan di SQLite dipindahkan ke secure storage saat upgrade.
  `DatabaseHelper.getSession()` tetap mengembalikan kunci `token` agar kode lama
  berjalan.
- Saat aplikasi dibuka, `SessionService.restore()`:
  - `expires_at` sudah lewat: sesi dihapus tanpa bertanya ke server.
  - Memanggil `/auth/me`. Bila dibalas `401` atau `403 ACCOUNT_INACTIVE`, sesi
    dihapus dan pengguna diarahkan ke Login.
  - Jaringan putus, timeout, `5xx`, atau `429`: sesi **dipertahankan** dengan status
    `unreachable`, agar pengguna tidak logout hanya karena offline.
  - Sesi sah yang tersisa 2 hari atau kurang diperbarui otomatis lewat
    `/auth/refresh`.

## Middleware untuk fitur lain

Impor dari `src/auth/auth.middleware.mjs`. Semuanya dipasang **setelah**
`authenticate`.

| Middleware | Syarat | Galat |
|---|---|---|
| `requireVerified` | Email terverifikasi | `403 EMAIL_NOT_VERIFIED` |
| `requireGroupMember(param = 'groupId')` | Terverifikasi + anggota aktif UKM di `req.params[param]` | `400 INVALID_ID`, `403 EMAIL_NOT_VERIFIED`, `403 GROUP_ACCESS_DENIED` |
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
| `/auth/login` | 30 per 15 menit per IP, 10 per 15 menit per email |
| `/auth/resend-verification` | 30 per jam per IP; per email 1 per menit dan 5 per jam |
| `/auth/forgot-password` | 30 per jam per IP, 5 per jam per email |
| `/auth/verify-email`, `/auth/reset-password`, dan halaman tautannya | 30 per jam per IP |

Di belakang tunnel atau reverse proxy, isi `TRUST_PROXY=1`. Tanpa itu, semua
pengguna terlihat dari satu IP (milik proxy) dan saling menghabiskan kuota.

## Kode galat

| HTTP | `code` | Kapan |
|---|---|---|
| 400 | `VALIDATION_ERROR` | Input kosong atau tidak valid |
| 400 | `TOKEN_INVALID` | Token email salah, sudah dipakai, atau kedaluwarsa |
| 400 | `INVALID_ID` | ID UKM atau objek di rute bukan angka |
| 401 | `AUTH_REQUIRED` | Header `Authorization` tidak ada |
| 401 | `SESSION_INVALID` | Token tidak sah, dicabut, atau kedaluwarsa |
| 401 | `INVALID_CREDENTIALS` | Email atau password salah |
| 403 | `ACCOUNT_INACTIVE` | Akun tidak `active` |
| 403 | `NOT_PENGURUS` | Login mode UKM tanpa hak Pengurus |
| 403 | `EMAIL_NOT_VERIFIED` | Fitur butuh email terverifikasi |
| 403 | `GROUP_ACCESS_DENIED` | Bukan anggota aktif UKM tersebut |
| 403 | `PENGURUS_REQUIRED` | Aksi khusus Pengurus UKM |
| 404 | `NOT_FOUND` | Objek tidak ada |
| 409 | `EMAIL_TAKEN` | Email sudah terdaftar |
| 429 | `RATE_LIMITED` | Terlalu banyak percobaan |
| 500 | `SERVER_ERROR` | Galat tak terduga (detailnya hanya di log server) |
| 500 | `SERVER_MISCONFIGURED` | `JWT_SECRET` belum diisi |
| 503 | `EMAIL_SERVICE_UNAVAILABLE` | SMTP atau `APP_URL` belum diisi |

## Skrip

| Perintah | Kegunaan |
|---|---|
| `node scripts/provision-ukm.mjs` | Buat UKM baru beserta akun Pengurus-nya (langsung terverifikasi). Mencetak ID UKM. |
| `node scripts/reset-user-password.mjs` | Ganti password akun aktif mana pun tanpa email (untuk pengembangan). |

## Tabel terkait

- `users` (migrasi 001): `status` = `active` / `inactive` / `suspended` / `deleted`,
  `email_verified_at`, `password_changed_at`.
- `sessions` (001).
- `memberships` (002): `role` = `user` / `pengurus_ukm`,
  `status` = `pending` / `active` / `inactive` / `rejected`.
- `auth_tokens` (006, diperluas 007): token sekali pakai untuk verifikasi email,
  reset kata sandi, dan hapus akun. Hanya hash-nya yang disimpan.
