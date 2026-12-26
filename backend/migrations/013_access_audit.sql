-- Migration 013: catatan perubahan akses oleh Admin (AFF-02, M10)
-- Pelaku, alasan, dan waktu untuk hak Pengurus, status akun, dan status UKM.

CREATE TABLE IF NOT EXISTS access_audit (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NULL,
    group_id BIGINT UNSIGNED NULL,

    actor_identifier VARCHAR(100) NOT NULL,
    action VARCHAR(32) NOT NULL,
    reason VARCHAR(500) NOT NULL,

    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_access_audit_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE SET NULL,

    CONSTRAINT fk_access_audit_group
        FOREIGN KEY (group_id)
        REFERENCES user_groups(id)
        ON DELETE SET NULL,

    INDEX idx_access_audit_created (created_at)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;
