# Undangan anggota per email (M2, KHA-02) — tidak dipakai lagi

> **Diganti Kode UKM permanen.** Sesuai PRD revisi tanpa email, `server.mjs` tidak lagi memasang `createInvitationsRouter`. Semua endpoint di bawah dijawab `410 INVITATIONS_REPLACED` oleh `retired.mjs`, dan migrasi `010` mencabut undangan yang belum diterima. Lihat bagian Kode UKM di `src/groups/README.md`. Dokumentasi di bawah disimpan sebagai catatan alur lama.

Butuh migrasi `008_create_group_invitations.sql`. Semua endpoint memerlukan sesi Bearer token.

| Method & Path | Akses | Keterangan |
| --- | --- | --- |
| `GET /groups/:groupId/invitations` | Pengurus UKM tersebut | 100 undangan terbaru: `{ id, email, status, expires_at, created_at }`. `status`: `pending`, `accepted`, `revoked`, `expired`. |
| `POST /groups/:groupId/invitations` | Pengurus UKM tersebut | Body `{ "email" }`. `201` setelah email terkirim. Undangan lama untuk email yang sama otomatis dicabut. |
| `DELETE /groups/:groupId/invitations/:invitationId` | Pengurus UKM tersebut | Mencabut undangan yang belum dipakai. Aman diulang. |
| `POST /invitations/preview` | Penerima | Body `{ "token" }`. Mengembalikan nama UKM untuk konfirmasi, tanpa mengubah data. |
| `POST /invitations/accept` | Penerima | Body `{ "token" }`. Membentuk satu keanggotaan Anggota aktif. |

Penerima harus masuk dengan email yang diundang dan email itu sudah terverifikasi. Undangan berlaku 7 hari (`invitationDays`) dan dibatasi 50 per UKM per jam (`maxInvitationsPerHour`). Database hanya menyimpan hash token. Waktu disimpan dan dikirim dalam UTC.

| Kode | Status | Arti |
| --- | --- | --- |
| `VALIDATION_ERROR` | 400 | Email tidak valid, detail di `errors.email` |
| `INVITATION_WRONG_ACCOUNT` / `EMAIL_NOT_VERIFIED` / `GROUP_INACTIVE` | 403 | Akun salah, belum terverifikasi, atau UKM nonaktif |
| `INVITATION_NOT_FOUND` | 404 | Token tidak dikenal |
| `ALREADY_MEMBER` / `INVITATION_USED` | 409 | Sudah anggota, atau undangan yang akan dicabut sudah diterima |
| `INVITATION_USED` / `INVITATION_REVOKED` / `INVITATION_EXPIRED` | 410 | Undangan tidak berlaku lagi |
| `TOO_MANY_INVITATIONS` | 429 | Batas per jam tercapai |
| `EMAIL_UNAVAILABLE` | 503 | Email gagal terkirim, undangan tidak dibuat |

## Layanan email

`mailer.mjs` mengirim lewat `src/email/email.service.mjs`, jadi butuh `SMTP_*` dan `APP_URL` di `.env`. Jika belum lengkap, undangan dijawab `503` dan tidak dibuat. Penerima menempelkan tautan dari email di aplikasi, karena tautan belum membuka aplikasi langsung. Untuk pengembangan lokal, isi `INVITATION_DEV_LOG=true` supaya token tercetak di konsol server tanpa mengirim email.

## Uji

Lihat `src/groups/README.md`. Tes penerimaan serentak hanya berjalan di MySQL.
