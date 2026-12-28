# Penghapusan akun dan retensi data

PIC backend: Affan (tiket AFF-06). Kode: `src/privacy/`, `scripts/run-retention.mjs`,
migrasi `007_account_deletion.sql`. Layar Hapus akun di Flutter dikerjakan Daniartha
(`mobile/lib/features/profile/`).

Fitur ini memenuhi syarat Google Play: pengguna bisa menghapus akun **dari dalam
aplikasi** dan **dari halaman web** tanpa memasang aplikasi.

## Kebijakan

| Hal | Nilai | Konstanta di `deletion.service.mjs` |
|---|---|---|
| Masa tunggu setelah kode diverifikasi | 7 hari | `DELETION_GRACE_DAYS` |
| Foto selfie, bukti izin, dan koordinat presensi disimpan | 180 hari | `EVIDENCE_RETENTION_DAYS` |

Bila nilai ini diubah, perbarui juga kebijakan privasi, isian Data safety di Play
Console, dan teks di aplikasi.

## Alur

```
Permintaan (aplikasi atau /hapus-akun) + kode pemulihan
   └─ kode benar → status "scheduled", execute_after = sekarang + 7 hari
        ├─ bisa dibatalkan dari Profil di aplikasi
        └─ run-retention.mjs setelah execute_after → akun dianonimkan
```

Status di tabel `account_deletion_requests`: `scheduled` → `completed`, atau
`cancelled` sebelum itu. `pending_confirmation` hanya sisa alur email lama; permintaan
seperti itu ikut dijadwalkan saat pemiliknya memasukkan kode.

Kode pemulihan diwajibkan agar orang yang memegang HP yang tidak terkunci tidak bisa
menghapus akun. Kode langsung terpakai, jadi pengguna yang membatalkan perlu membuat
kode baru dari Profil. Pengguna tanpa kode membuatnya dulu di Profil, atau meminta kode
sementara lewat [Bantuan Admin](auth.md#bantuan-admin).

## API untuk aplikasi

Dipasang di `/me`. Semua butuh `Authorization: Bearer <token>`.

### POST /me/deletion-requests

Body: `{ "code": "XXXX-XXXX-XXXX-XXXX" }`.

| Kondisi | HTTP | `data` / `code` |
|---|---|---|
| Kode benar. Jadwal yang sudah ada tidak berubah. | `201` | `{ "status": "scheduled", "executeAfter": "<ISO>" }` |
| Kode salah, terpakai, dibatalkan, atau kedaluwarsa | `400` | `INVALID_RECOVERY_CODE` |
| Lebih dari 5 permintaan per jam per pengguna | `429` | `RATE_LIMITED` |

### GET /me/deletion-requests

`200` dengan `data.status` = `none`, `pending_confirmation`, atau `scheduled`
(ditambah `executeAfter` bila sudah dijadwalkan).

### DELETE /me/deletion-requests

Membatalkan permintaan yang masih terbuka.
`200`, atau `404 NOT_FOUND` bila tidak ada permintaan aktif.

## Halaman web publik

Untuk kolom "URL penghapusan akun" di Play Console: `<alamat server>/hapus-akun`.

`GET /hapus-akun` menampilkan form username dan kode pemulihan. `POST /hapus-akun`
langsung menjadwalkan penghapusan bila keduanya cocok. Username tidak dikenal, akun
nonaktif, dan kode salah mendapat jawaban yang sama agar keberadaan akun tidak bocor.
Batas laju: 30 per jam per IP dan 5 per jam per username (dihitung bersama reset kata
sandi). Pembatalan hanya tersedia dari aplikasi.

## Yang terjadi saat akun dihapus

Dijalankan oleh `executeDueDeletions` untuk permintaan `scheduled` yang
`execute_after`-nya sudah lewat. Setiap langkah aman diulang, jadi proses yang
terputus bisa dijalankan lagi.

1. File foto selfie dan bukti izin milik pengguna dihapus dari `uploads/attendance/`.
2. Di `attendances`: `photo_path`, `lat`, `lng`, `jarak_m`, `accuracy_m` dikosongkan.
   **Baris presensi tetap ada** (status dan waktu) agar rekap UKM tidak berubah.
3. Di `leave_requests`: alasan dan bukti izin dikosongkan, dan `decided_by` yang
   menunjuk pengguna dikosongkan. Jenis izin dan keputusannya tetap ada.
4. Semua `sessions`, `auth_tokens`, dan `account_recovery_codes` pengguna dihapus, jadi
   pengguna langsung logout di semua perangkat. Audit pemulihan tetap ada tanpa
   identitas pelaku dan alasannya.
5. Keanggotaan `active` dan `pending` menjadi `inactive`. Permintaan bergabung dihapus.
6. Undangan UKM ke email lama dihapus, dan `invited_by` yang menunjuk pengguna
   dikosongkan.
7. Baris `users` dianonimkan: nama `Akun dihapus`; username, NIM, dan email `NULL`;
   `password_hash = '!'` (bukan hash bcrypt, jadi tidak bisa login);
   `status = 'deleted'`.

Baris `account_deletion_requests` disimpan sebagai catatan bahwa penghapusan
terjadi, tanpa data pribadi. Bila satu akun gagal dihapus, permintaannya tetap
`scheduled` dan dicoba lagi pada putaran berikutnya.

## Retensi bukti presensi

`purgeExpiredEvidence` menghapus foto selfie, foto bukti izin, dan koordinat presensi yang
`created_at`-nya lebih tua dari 180 hari, untuk semua pengguna. Baris presensi dan alasan
izin tetap ada.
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

Pakai akun uji, **jangan** akun utama. Penghapusan
bersifat permanen.

1. Login akun uji di aplikasi, lalu minta hapus akun dari Profil. Atau buka
   `<alamat server>/hapus-akun`.
2. Masukkan kode pemulihan akun itu. Layar menampilkan tanggal penghapusan.
3. Majukan jadwal di MySQL:

   ```sql
   UPDATE account_deletion_requests
   SET execute_after = NOW() - INTERVAL 1 MINUTE
   WHERE status = 'scheduled';
   ```

4. Jalankan `node scripts/run-retention.mjs`.
5. Periksa hasilnya:

   ```sql
   SELECT id, name, username, nim, email, status FROM users ORDER BY id;
   SELECT id, user_id, status, execute_after, completed_at
   FROM account_deletion_requests ORDER BY id;
   ```

   Akun uji harus menjadi `Akun dihapus` dengan status `deleted`, dan login dengan
   username lamanya harus gagal dengan `INVALID_CREDENTIALS`.

Tes otomatis: `src/privacy/*.test.mjs`. Set `TEST_DB_HOST` untuk menjalankannya di MySQL.
