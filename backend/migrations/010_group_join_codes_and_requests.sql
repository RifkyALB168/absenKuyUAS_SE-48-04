-- Migration 010: Kode UKM permanen dan permintaan bergabung (KHA-02)
-- Menggantikan undangan email. Semua waktu disimpan dalam UTC dan diisi oleh
-- aplikasi.
--
-- Kode UKM dibuat aplikasi dengan generator acak aman (lihat
-- src/groups/join-code.mjs), bukan di SQL. Isi kode untuk UKM lama satu kali
-- dengan `npm run backfill:join-code`. Skrip dan endpoint hanya mengisi baris
-- yang kodenya masih NULL, jadi kode yang sudah ada tidak pernah diganti.

ALTER TABLE user_groups
    ADD COLUMN join_code CHAR(8) NULL AFTER description,
    ADD UNIQUE KEY uq_user_groups_join_code (join_code);


-- Satu baris per pasangan pengguna/UKM. Pengajuan ulang setelah ditolak atau
-- setelah akses dicabut memakai baris yang sama dan kembali ke 'pending'.
CREATE TABLE IF NOT EXISTS group_join_requests (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    group_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,

    status ENUM('pending', 'approved', 'rejected')
        NOT NULL DEFAULT 'pending',

    requested_at DATETIME NOT NULL,
    decided_at DATETIME NULL,
    decided_by BIGINT UNSIGNED NULL,

    CONSTRAINT fk_group_join_requests_group
        FOREIGN KEY (group_id)
        REFERENCES user_groups(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_group_join_requests_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_group_join_requests_decider
        FOREIGN KEY (decided_by)
        REFERENCES users(id)
        ON DELETE SET NULL,

    UNIQUE KEY uq_group_join_requests_group_user (group_id, user_id),
    INDEX idx_group_join_requests_group_status (group_id, status, requested_at),
    INDEX idx_group_join_requests_user (user_id)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;


-- Undangan email lama yang belum diterima tidak lagi berlaku. Keanggotaan
-- yang sudah aktif tidak diubah.
UPDATE group_invitations
   SET revoked_at = UTC_TIMESTAMP()
 WHERE accepted_at IS NULL
   AND revoked_at IS NULL;
