-- Migration 012: kode pemulihan akun pribadi dan auditnya (AFF-04)

-- Hanya hash SHA-256 yang disimpan. Kode 'temporary' diterbitkan Admin setelah
-- pemeriksaan identitas dan selalu memiliki expires_at.
CREATE TABLE IF NOT EXISTS account_recovery_codes (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,

    code_hash CHAR(64) NOT NULL,
    code_type ENUM('personal', 'temporary') NOT NULL DEFAULT 'personal',

    expires_at DATETIME NULL,
    used_at DATETIME NULL,
    revoked_at DATETIME NULL,

    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_recovery_codes_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    UNIQUE KEY uq_recovery_codes_hash (code_hash),
    INDEX idx_recovery_codes_user (user_id),
    INDEX idx_recovery_codes_expiry (expires_at)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

-- Catatan pelaku, alasan, dan waktu. Kode mentah tidak pernah dicatat.
CREATE TABLE IF NOT EXISTS account_recovery_audit (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NULL,

    actor_type ENUM('user', 'admin') NOT NULL,
    actor_identifier VARCHAR(100) NOT NULL,
    action VARCHAR(32) NOT NULL,
    reason VARCHAR(500) NULL,

    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_recovery_audit_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE SET NULL,

    INDEX idx_recovery_audit_user (user_id),
    INDEX idx_recovery_audit_created (created_at)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;
