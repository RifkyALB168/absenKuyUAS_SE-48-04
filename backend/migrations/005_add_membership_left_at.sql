-- Migration 005: waktu keluar anggota
-- Rekap membutuhkan ini supaya anggota yang sudah dicabut tetap terhitung pada
-- kegiatan yang berlangsung saat dia masih aktif.
ALTER TABLE memberships
    ADD COLUMN left_at DATETIME NULL AFTER joined_at;
