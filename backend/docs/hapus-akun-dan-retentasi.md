# Penghapusan akun dan retensi data

PIC backend: Affan (tiket AFF-06). Kode: `src/privacy/`, `scripts/run-retention.mjs`,
migrasi `007_account_deletion.sql`. Layar Hapus akun di Flutter dikerjakan Daniartha
(`mobile/lib/features/profile/`).

Fitur ini memenuhi syarat Google Play: pengguna bisa menghapus akun **dari dalam
aplikasi** dan **dari halaman web** tanpa memasang aplikasi.

## Kebijakan

| Hal | Nilai | Konstanta di `deletion.service.mjs` |
|---|---|---|
| Tautan konfirmasi di email berlaku | 60 menit | `CONFIRM_TTL_MINUTES` |
| Masa tunggu setelah konfirmasi | 7 hari | `DELETION_GRACE_DAYS` |
| Foto selfie dan koordinat presensi disimpan | 180 hari | `EVIDENCE_RETENTION_DAYS` |

Bila nilai ini diubah, perbarui juga kebijakan privasi, isian Data safety di Play
Console, dan teks di aplikasi.

## Alur

```
Permintaan (aplikasi atau /hapus-akun)
   └─ email konfirmasi ke pemilik akun (berlaku 60 menit)
        └─ pemilik membuka tautan → status "scheduled", execute_after = sekarang + 7 hari
             ├─ email berisi tautan pembatalan (berlaku 7 hari)
             ├─ bisa dibatalkan dari aplikasi atau tautan email
             └─ run-retention.mjs setelah execute_after → akun dianonimkan
```

Status di tabel `account_deletion_requests`:
`pending_confirmation` → `scheduled` → `completed`, atau `cancelled` kapan saja sebelum
`completed`.

Konfirmasi lewat email diwajibkan agar orang yang memegang HP yang tidak terkunci,
atau yang tahu email orang lain, tidak bisa langsung menghapus akun.

## API untuk aplikasi

Dipasang di `/me`. Semua butuh `Authorization: Bearer <token>`.

### POST /me/deletion-requests

Tanpa body. Field `reason` dari aplikasi **diabaikan dengan sengaja**; alasan tidak
disimpan.

| Kondisi | HTTP | `data` |
|---|---|---|
| Permintaan baru, atau permintaan yang belum dikonfirmasi (email dikirim ulang) | `201` | `{ "status": "pending_confirmation" }` |
| Sudah dijadwalkan (email tidak dikirim) | `200` | `{ "status": "scheduled", "executeAfter": "<ISO>" }` |
| SMTP atau `APP_URL` belum diisi | `503 EMAIL_SERVICE_UNAVAILABLE` | |
| Lebih dari 5 permintaan per jam per pengguna | `429 RATE_LIMITED` | |

Catatan: dulu permintaan baru dibalas `202`. Layar Flutter hanya menerima `200` dan
`201`, sehingga statusnya diubah menjadi `201`.

### GET /me/deletion-requests

`200` dengan `data.status` = `none`, `pending_confirmation`, atau `scheduled`
(ditambah `executeAfter` bila sudah dijadwalkan).

### DELETE /me/deletion-requests

Membatalkan permintaan yang masih terbuka dan mencabut tautan email yang belum dipakai.
`200`, atau `404 NOT_FOUND` bila tidak ada permintaan aktif.

## Halaman web publik

Untuk kolom "URL penghapusan akun" di Play Console: `<APP_URL>/hapus-akun`.

| Rute | Isi |
|---|---|
| `GET/POST /hapus-akun` | Form email. Selalu membalas "Jika email itu terdaftar, kami telah mengirim tautan…" agar keberadaan akun tidak bocor. |
| `GET/POST /hapus-akun/konfirmasi?token=...` | Konfirmasi penghapusan, lalu jadwalkan 7 hari |
| `GET/POST /hapus-akun/batal?token=...` | Batalkan penghapusan |

Seperti halaman verifikasi email, GET hanya menampilkan tombol dan token baru dipakai
saat form dikirim (POST), agar pemindai tautan di klien email tidak memicu aksi.
Batas laju untuk form email: 30 per jam per IP dan 5 per jam per email. Halaman
tautan: 30 per jam per IP.

## Yang terjadi saat akun dihapus

Dijalankan oleh `executeDueDeletions` untuk permintaan `scheduled` yang
`execute_after`-nya sudah lewat. Setiap langkah aman diulang, jadi proses yang
terputus bisa dijalankan lagi.

1. File foto selfie milik pengguna dihapus dari `uploads/attendance/`.
2. Di `attendances`: `photo_path`, `lat`, `lng`, `jarak_m`, `accuracy_m` dikosongkan.
   **Baris presensi tetap ada** (status dan waktu) agar rekap UKM tidak berubah.
3. Semua `sessions` dan `auth_tokens` pengguna dihapus, jadi pengguna langsung
   logout di semua perangkat.
4. Keanggotaan `active` dan `pending` menjadi `inactive`.
5. Undangan UKM ke email itu dihapus, dan `invited_by` yang menunjuk pengguna
   dikosongkan.
6. Baris `users` dianonimkan: nama `Akun dihapus`, email
   `deleted-<id>@deleted.invalid`, `password_hash = '!'` (bukan hash bcrypt, jadi tidak
   bisa login), `status = 'deleted'`.

Baris `account_deletion_requests` disimpan sebagai catatan bahwa penghapusan
terjadi, tanpa data pribadi. Bila satu akun gagal dihapus, permintaannya tetap
`scheduled` dan dicoba lagi pada putaran berikutnya.

## Retensi bukti presensi

`purgeExpiredEvidence` mengosongkan foto dan koordinat presensi yang `created_at`-nya
lebih tua dari 180 hari, untuk semua pengguna. Baris presensinya tetap ada.
Prosesnya dibagi per 500 baris, maksimal 20 batch per putaran.

**Akibat untuk fitur lain:** sejak migrasi 007, kolom `lat`, `lng`, `jarak_m`,
`accuracy_m`, dan `photo_path` di `attendances` boleh `NULL`. Rekap, ekspor CSV,
riwayat, dan layar Flutter harus siap menerima `NULL`.

## Menjalankan pekerjaan berkala

```bash
node scripts/run-retention.mjs
```

Skrip ini menjalankan penghapusan akun yang jatuh tempo, lalu pembersihan bukti.
Keluarannya berupa jumlah yang berhasil dan gagal; exit code `1` bila ada yang gagal.

Di server staging atau produksi, jadwalkan sekali sehari, misalnya pukul 03.00:

```
0 3 * * * cd /path/ke/backend && node scripts/run-retention.mjs >> retention.log 2>&1
```

## Menguji secara manual

Pakai akun uji dengan domain `@example.com`, **jangan** akun utama. Penghapusan
bersifat permanen.

1. Login akun uji di aplikasi, lalu minta hapus akun dari Profil. Atau buka
   `<APP_URL>/hapus-akun`.
2. Buka tautan `Pratinjau email:` yang muncul di terminal server (SMTP Ethereal),
   lalu konfirmasi.
3. Majukan jadwal di MySQL:

   ```sql
   UPDATE account_deletion_requests
   SET execute_after = NOW() - INTERVAL 1 MINUTE
   WHERE status = 'scheduled';
   ```

4. Jalankan `node scripts/run-retention.mjs`.
5. Periksa hasilnya:

   ```sql
   SELECT id, name, email, status FROM users ORDER BY id;
   SELECT id, user_id, status, execute_after, completed_at
   FROM account_deletion_requests ORDER BY id;
   ```

   Akun uji harus menjadi `Akun dihapus` dengan status `deleted`, dan login dengan
   email lamanya harus gagal dengan `INVALID_CREDENTIALS`.

Tes otomatis: `src/privacy/deletion.routes.test.mjs` (status 201 dan 200).
Pembersihan bukti 180 hari belum diuji dengan MySQL sungguhan.
