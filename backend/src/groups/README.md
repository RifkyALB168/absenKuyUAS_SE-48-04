# UKM dan keanggotaan (M2, KHA-01)

`server.mjs` memasang `createGroupsRouter({ authenticate, pool })` pada `/groups`. Semua endpoint memerlukan sesi Bearer token.

| Method & Path | Akses | Respons |
| --- | --- | --- |
| `GET /groups` | Pemilik sesi | `200 { "data": [{ id, name, description, role, joined_at, member_count }] }`. Hanya UKM dan keanggotaan aktif. Daftar kosong berarti belum punya UKM. |
| `GET /groups/:groupId/members` | Pengurus UKM tersebut | `200 { "data": [{ user_id, name, username, nim, role, joined_at }] }`. Hanya anggota aktif. |
| `PATCH /groups/:groupId/members/:userId` | Pengurus UKM tersebut | Body `{ "status": "inactive" }` mencabut akses Anggota. `200 { "data": { user_id, status } }`, aman diulang. |

- `role` bernilai `user` (Anggota) atau `pengurus_ukm`, sama dengan kolom `memberships.role`.
- Kode error: `400 INVALID_REQUEST` / `INVALID_STATUS`, `403 FORBIDDEN`, `404 NOT_FOUND`, `500 SERVER_ERROR`. Middleware sesi menjawab `401`.
- UKM yang tidak ada dan UKM tanpa hak akses sama-sama dijawab `403`.
- Akses Pengurus tidak dapat dicabut di sini. Admin mengubahnya langsung di server.

## Kode UKM permanen dan permintaan bergabung (KHA-02)

`server.mjs` memasang `createJoinRequestsRouter({ authenticate, pool })` dari `join-requests.mjs` pada root, sebelum router `/groups`. Butuh migrasi `010_group_join_codes_and_requests.sql`. Tidak ada ketergantungan SMTP.

| Method & Path | Akses | Respons |
| --- | --- | --- |
| `GET /groups/:groupId/join-code` | Pengurus UKM tersebut | `200 { "data": { group_id, join_code, display_code } }`. `display_code` berbentuk `ABCD-EFGH`. Kode dibuat sekali jika belum ada, lalu tidak pernah berubah. |
| `POST /groups/lookup-code` | Pemilik sesi | Body `{ "code" }`. `200 { "data": { group_id, group_name, description, is_member, request_status } }`. Tidak membuat permintaan dan tidak mengirim data anggota. |
| `POST /group-join-requests` | Pemilik sesi | Body `{ "code" }`. `201` saat permintaan baru dibuat atau diajukan ulang setelah ditolak/dicabut, `200` jika masih menunggu. `{ "data": { id, group_id, group_name, status, requested_at, decided_at } }`. |
| `GET /me/group-join-requests` | Pemilik sesi | Semua permintaan milik sendiri, terbaru lebih dulu, bentuk sama dengan di atas. |
| `GET /groups/:groupId/join-requests?status=pending` | Pengurus UKM tersebut | `status` bawaan `pending`, bisa `approved`/`rejected`. `{ "data": [{ id, user_id, name, username, nim, status, requested_at, decided_at }] }`. |
| `PATCH /groups/:groupId/join-requests/:requestId` | Pengurus UKM tersebut | Body `{ "status": "approved" \| "rejected" }`. Persetujuan mengaktifkan satu keanggotaan Anggota secara atomik. Keputusan yang sama aman diulang. |

Aturan:

- Satu kode acak per UKM: 8 karakter dari `ABCDEFGHJKMNPQRSTUVWXYZ23456789` lewat `crypto.randomInt`, unik di database (`uq_user_groups_join_code`). Tabrakan dicoba ulang. Masukan pengguna boleh huruf kecil, spasi, atau `-`.
- Kode tidak kedaluwarsa, bisa dipakai banyak akun, dan tetap sama setelah server dimulai ulang. Isi UKM lama satu kali dengan `npm run backfill:join-code`; `npm run provision:ukm` langsung membuat kode untuk UKM baru. Keduanya tidak mengganti kode yang sudah ada.
- Satu baris per pasangan pengguna/UKM (`uq_group_join_requests_group_user`). Pengajuan ulang setelah ditolak, atau setelah akses dicabut, memakai baris yang sama dan kembali `pending`. Mengetahui kode tidak pernah memberi akses tanpa persetujuan.
- Status `pending`/`rejected` tidak membuat baris `memberships`, jadi kegiatan, presensi, rekap, dan pengingat UKM tetap tertutup.
- Persetujuan memberi peran `user` (Anggota), termasuk bagi mantan Pengurus. Hak Pengurus tetap diubah Admin di server.
- Lookup dan pengajuan dibatasi 20 percobaan per akun per 15 menit (`joinAttemptsPerWindow`).
- Anggota, pemohon, izin, dan rekap memakai `name`, `username`, dan `nim`. `nim` bernilai `null` untuk akun lama yang belum melengkapinya. Email tidak dikirim.

| Kode | Status | Arti |
| --- | --- | --- |
| `INVALID_STATUS` / `INVALID_REQUEST` | 400 | Keputusan, filter, atau ID tidak valid |
| `GROUP_INACTIVE` | 403 | UKM nonaktif, tidak menerima permintaan |
| `FORBIDDEN` | 403 | Bukan Pengurus aktif UKM tersebut |
| `ACCOUNT_INACTIVE` | 403 / 409 | Akun sendiri ditangguhkan (403, dari middleware) atau akun pemohon ditangguhkan saat disetujui (409) |
| `INVALID_JOIN_CODE` | 404 | Kode tidak dikenal atau bentuknya salah, detail di `errors.code` |
| `NOT_FOUND` | 404 | Permintaan tidak ada di UKM ini |
| `ALREADY_MEMBER` | 409 | Sudah anggota aktif UKM tersebut |
| `REQUEST_ALREADY_DECIDED` | 409 | Permintaan sudah diputuskan berbeda oleh Pengurus lain |
| `RATE_LIMIT_EXCEEDED` | 429 | Terlalu banyak percobaan kode |

Endpoint undangan email lama (`/groups/:groupId/invitations*`, `/invitations/preview`, `/invitations/accept`) kini dijawab `410 INVITATIONS_REPLACED` oleh `src/invitations/retired.mjs`. Migrasi 010 mencabut undangan yang belum diterima, sedangkan keanggotaan yang sudah aktif tetap berlaku.

Route lain yang butuh hak Pengurus dapat memakai `createRequirePengurus({ pool })` dari `access.mjs` setelah `authenticate`, dengan parameter route bernama `groupId`.

## Uji

Secara bawaan tes memakai SQLite di memori bawaan Node.js (22.13 ke atas) dengan skema ringkas. Sebelum merge, jalankan juga dengan MySQL: tes menerapkan migrasi asli pada database `absenkuy_test_*` miliknya sendiri, lalu menghapusnya. Akun MySQL harus boleh membuat dan menghapus database.

```bash
cd backend
npm test
TEST_DB_HOST=127.0.0.1 TEST_DB_USER=root TEST_DB_PASSWORD=... npm test
```
