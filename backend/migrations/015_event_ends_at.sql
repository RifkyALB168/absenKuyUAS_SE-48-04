-- Jam selesai kegiatan terpisah dari batas waktu presensi.
-- Data lama tidak diisi dengan perkiraan karena jam aslinya tidak tersimpan.
ALTER TABLE events ADD COLUMN ends_at DATETIME NULL AFTER schedule;
