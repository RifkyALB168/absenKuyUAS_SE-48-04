-- NIM bukan identitas login dan dapat sama pada kampus yang berbeda.
-- Pertahankan seluruh akun, sesi, riwayat, keanggotaan dan keunikan username.
-- Migrasi 011 yang sudah diterapkan tidak diubah agar checksum tetap valid.
ALTER TABLE users
    DROP INDEX uq_users_nim,
    ADD INDEX idx_users_nim (nim);
