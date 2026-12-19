# UKM dan keanggotaan (M2, KHA-01)

`server.mjs` memasang `createGroupsRouter({ authenticate, pool })` pada `/groups`. Semua endpoint memerlukan sesi Bearer token.

| Method & Path | Akses | Respons |
| --- | --- | --- |
| `GET /groups` | Pemilik sesi | `200 { "data": [{ id, name, description, role, joined_at, member_count }] }`. Hanya UKM dan keanggotaan aktif. Daftar kosong berarti belum punya UKM. |
| `GET /groups/:groupId/members` | Pengurus UKM tersebut | `200 { "data": [{ user_id, name, email, role, joined_at }] }`. Hanya anggota aktif. |
| `PATCH /groups/:groupId/members/:userId` | Pengurus UKM tersebut | Body `{ "status": "inactive" }` mencabut akses Anggota. `200 { "data": { user_id, status } }`, aman diulang. |

- `role` bernilai `user` (Anggota) atau `pengurus_ukm`, sama dengan kolom `memberships.role`.
- Kode error: `400 INVALID_REQUEST` / `INVALID_STATUS`, `403 FORBIDDEN`, `404 NOT_FOUND`, `500 SERVER_ERROR`. Middleware sesi menjawab `401`.
- UKM yang tidak ada dan UKM tanpa hak akses sama-sama dijawab `403`.
- Akses Pengurus tidak dapat dicabut di sini. Admin mengubahnya langsung di server.

Route lain yang butuh hak Pengurus dapat memakai `createRequirePengurus({ pool })` dari `access.mjs` setelah `authenticate`, dengan parameter route bernama `groupId`.

## Uji

Secara bawaan tes memakai SQLite di memori bawaan Node.js (22.13 ke atas) dengan skema ringkas. Sebelum merge, jalankan juga dengan MySQL: tes menerapkan migrasi asli pada database `absenkuy_test_*` miliknya sendiri, lalu menghapusnya. Akun MySQL harus boleh membuat dan menghapus database.

```bash
cd backend
npm test
TEST_DB_HOST=127.0.0.1 TEST_DB_USER=root TEST_DB_PASSWORD=... npm test
```
