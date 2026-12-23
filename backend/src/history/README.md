# Integrasi API Riwayat Kehadiran (M6)

Daftarkan `registerHistoryRoutes(router, { authenticate, pool, photoStore, publicBaseUrl })` pada router API HTTPS utama setelah setup Express + MySQL tersedia.

- `authenticate` memverifikasi sesi Bearer token dan mengisi `req.user.id`.
- `pool` menggunakan MySQL2 Promise pool dengan skema tabel yang sama seperti `backend/src/attendance/README.md`:
  - `attendances(id, event_id, user_id, lat, lng, jarak_m, accuracy_m, photo_path, status, created_at)`
  - `events(id, group_id, title, lat, lng, radius_m, address)`
  - `user_groups(id, name)`
- `photoStore.get(key)` membaca file dari penyimpanan privat dan mengembalikan `{ buffer, mimeType }` (atau `null` jika tidak ada).

## Endpoint

| Method & Path | Keterangan | Respons |
| --- | --- | --- |
| `GET /attendances/me` | Daftar riwayat milik `req.user.id` terurut terbaru (`created_at DESC`). Mendukung query opsional `?status=hadir\|izin\|ditolak`. | `200 { "data": [...] }`, `400 INVALID_STATUS`, `401 UNAUTHENTICATED` |
| `GET /attendances/me/score` | Ringkasan skor keaktifan (S3) milik `req.user.id`. Opsional `?group_id=<id>` untuk UKM aktif di Beranda. | `200 { "data": {...} }`, `400 INVALID_REQUEST`, `401 UNAUTHENTICATED`, `403 FORBIDDEN` |
| `GET /attendances/:id` | Detail satu catatan riwayat. Wajib milik `req.user.id`. | `200 { "data": {...} }`, `400 INVALID_REQUEST`, `401 UNAUTHENTICATED`, `403 FORBIDDEN`, `404 NOT_FOUND` |
| `GET /attendances/:id/photo` | Mengirim biner foto bukti privat (`image/jpeg`, `image/png`, `image/webp`) dengan `Cache-Control: private, no-store` setelah cek kepemilikan. | `200 <binary>`, `401`, `403 FORBIDDEN`, `404 NOT_FOUND` / `PHOTO_NOT_FOUND` |

## Aturan Status & Retensi (PRD v1.2 Bagian 6)

- **Status penolakan:** Percobaan presensi yang gagal (`OUT_OF_RANGE`, `WINDOW_CLOSED`, `MOCKED_LOCATION`) ditolak langsung saat submit dan tidak membuat baris di tabel `attendances`. Filter `?status=ditolak` (dan chip `Ditolak` di mobile) mencakup `izin_ditolak` serta `ditolak`; filter `?status=izin` mencakup `izin_pending` dan `izin_disetujui`.
- **Izin yang berubah menjadi Hadir:** Jika peserta sempat mengajukan izin lalu hadir langsung, `attendances.status` menjadi `'hadir'`. Serialisasi hanya mengisi `leave_type` dan `reason` bila `status` berawalan `'izin_'`.
- **Retensi bukti (180 hari):** Saat `photo_path`, `lat`, `lng`, `jarak_m`, dan `accuracy_m` bernilai `NULL`, `GET /attendances/me` dan `GET /attendances/:id` tetap mengembalikan `200` dengan `photo_url: null`, sedangkan `GET /attendances/:id/photo` mengembalikan `404 PHOTO_NOT_FOUND`.

## Spesifikasi Skor Keaktifan (S3, DAN-04)

Skor keaktifan memakai sumber populasi dan status yang sama dengan rekap M7 ([`isParticipant`](../recap/recap.mjs)) serta aturan kegiatan M3 ([`events/DECISION.md`](../events/DECISION.md)), untuk disahkan bersama PIC M3 (Ibnu) dan M7 (Khalifa):

- **Peserta yang berhak:** Menggunakan `isParticipant(row, event)` dari `backend/src/recap/recap.mjs` — anggota (termasuk Pengurus) dengan akun `active` yang sudah aktif saat `window_open` (atau dicabut sesudah `window_open` via `memberships.left_at`), ditambah siapa pun yang sudah punya catatan di `attendances`.
- **Periode & cakupan kegiatan:** Semua kegiatan berstatus `published` atau `completed` (kegiatan `draft` dan `cancelled` dikecualikan) pada UKM terkait (`?group_id=<id>`, atau seluruh UKM yang diikuti bila tanpa `group_id`) yang lolos `isParticipant` **dan** (`window_close <= now` **atau** sudah memiliki catatan `attendances`). Kegiatan yang jendela presensinya belum tutup tanpa catatan (`belum_presensi`) tidak ikut menjatuhkan skor.
- **Pembilang, penyebut, & perlakuan izin:**
  - `hadir`: jumlah kegiatan terhitung dengan `status = 'hadir'`.
  - `izin_disetujui`: dikecualikan dari penyebut efektif agar izin sah tidak menghukum skor keaktifan.
  - `izin_pending`, `izin_ditolak`, `ditolak`, dan `tidak_hadir`: tetap masuk penyebut efektif (`counted_events = eligible_events - izin_disetujui`).
  - `score_percent = counted_events > 0 ? Number(((hadir / counted_events) * 100).toFixed(1)) : null`.
- **Keadaan kosong:** Saat `counted_events === 0` (belum ada kegiatan yang dapat dihitung), `score_percent` bernilai `null` dan klien menampilkan keadaan kosong.
- **Batas akses:** Bila `?group_id` diisi, pengguna harus memiliki keanggotaan aktif atau riwayat di UKM tersebut; UKM lain atau tidak ada ditolak `403 FORBIDDEN`.

Contoh respons `GET /attendances/me/score?group_id=1`:

```json
{
  "data": {
    "group_id": 1,
    "eligible_events": 13,
    "counted_events": 12,
    "hadir": 11,
    "izin_disetujui": 1,
    "izin_pending": 0,
    "izin_ditolak": 0,
    "ditolak": 0,
    "tidak_hadir": 1,
    "score_percent": 91.7
  }
}
```

## Uji lokal (Node.js bawaan, tanpa dependensi)

```bash
node --test backend/src/history/route.test.mjs
```
