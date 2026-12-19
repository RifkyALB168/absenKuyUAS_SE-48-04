
-- Migration 004: Undangan anggota per email (M2)
-- Semua waktu disimpan dalam UTC dan diisi oleh aplikasi.

CREATE TABLE IF NOT EXISTS group_invitations (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    group_id BIGINT UNSIGNED NOT NULL,
    email VARCHAR(191) NOT NULL,

    token_hash CHAR(64) NOT NULL,
    expires_at DATETIME NOT NULL,
    accepted_at DATETIME NULL,
    revoked_at DATETIME NULL,

    invited_by BIGINT UNSIGNED NULL,
    created_at DATETIME NOT NULL,

    CONSTRAINT fk_group_invitations_group
        FOREIGN KEY (group_id)
        REFERENCES user_groups(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_group_invitations_inviter
        FOREIGN KEY (invited_by)
        REFERENCES users(id)
        ON DELETE SET NULL,

    UNIQUE KEY uq_group_invitations_token_hash (token_hash),
    INDEX idx_group_invitations_group_email (group_id, email),
    INDEX idx_group_invitations_group_created (group_id, created_at)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;
