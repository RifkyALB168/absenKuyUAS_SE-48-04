# Kelola UKM, Pengurus, dan penangguhan (AFF-02, M10)

PIC: Affan. Tidak ada UI Admin. Semua langkah dijalankan di mesin server, dari folder `backend`, oleh orang yang memegang akses database. Butuh migrasi `013_access_audit.sql`.

## Menyiapkan UKM baru

`npm run provision:ukm` membuat UKM, akun Pengurus, dan Kode UKM dalam satu transaksi. Kata sandi disimpan sebagai hash. Kode pemulihan Pengurus tampil sekali, jadi serahkan langsung lewat kanal terverifikasi.

Setiap kali dijalankan, skrip ini membuat UKM **baru**. Untuk UKM yang sudah ada, pakai langkah di bawah. Kode UKM tidak pernah berubah.

## Mengubah akses

Jalankan `npm run access:manage`, pilih nomor, lalu isi operator, username atau ID UKM, dan alasan. Periksa nama yang ditampilkan sebelum mengetik `YA`.

| Pilihan | Akibat |
| --- | --- |
| Jadikan Pengurus UKM | Akun aktif menjadi Pengurus. Akun yang belum bergabung langsung menjadi anggota. |
| Cabut hak Pengurus | Akun tetap menjadi Anggota UKM. |
| Keluarkan dari UKM | Keanggotaan nonaktif. Riwayat dan rekap lama tetap ada. |
| Tangguhkan akun | Semua sesi dicabut dan login ditolak. |
| Aktifkan kembali akun | Akun bisa login lagi. Sesi lama tidak kembali. |
| Nonaktifkan UKM | Semua akses ke UKM ditutup dan permintaan bergabung ditolak. Keanggotaan tidak dihapus. |
| Aktifkan kembali UKM | Akses anggota kembali seperti sebelumnya. |

Perubahan berlaku pada permintaan API berikutnya, tanpa restart server.

### Mengganti Pengurus

1. Pengurus baru mendaftar lewat aplikasi.
2. Pilih **Jadikan Pengurus UKM** untuk akun baru.
3. Pastikan ia bisa masuk dengan pilihan **UKM**.
4. Pilih **Cabut hak Pengurus** atau **Keluarkan dari UKM** untuk Pengurus lama.

Pengurus aktif terakhir tidak bisa dicabut sebelum ada penggantinya. Penangguhan akun tetap bisa dilakukan kapan saja untuk keadaan darurat, jadi periksa apakah UKM-nya masih punya Pengurus lain.

## Catatan perubahan

Pelaku, alasan, dan waktu tersimpan di tabel `access_audit`, termasuk penyiapan UKM baru. Jangan menulis nomor identitas atau data pribadi di kolom alasan. Jangan mengubah hak langsung lewat SQL, karena perubahannya tidak tercatat.

```sql
SELECT a.created_at, a.actor_identifier, a.action, u.username, g.name AS ukm, a.reason
  FROM access_audit a
  LEFT JOIN users u ON u.id = a.user_id
  LEFT JOIN user_groups g ON g.id = a.group_id
 ORDER BY a.id DESC
 LIMIT 50;
```

Pencabutan anggota oleh Pengurus dari aplikasi tidak masuk ke tabel ini.
