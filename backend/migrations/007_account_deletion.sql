-- Migration 007: penghapusan akun dan retensi bukti (AFF-06)

-- Token konfirmasi penghapusan dan token pembatalan memakai tabel auth_tokens.
ALTER TABLE auth_tokens
    MODIFY token_type ENUM(
        'email_verification',
        'password_reset',
        'account_deletion',
        'account_deletion_cancel'
    ) NOT NULL;

-- Satu baris per permintaan penghapusan. Baris disimpan setelah selesai
-- sebagai catatan bahwa penghapusan terjadi (tanpa data pribadi).
CREATE TABLE IF NOT EXISTS account_deletion_requests (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT UNSIGNED NOT NULL,

    status ENUM('pending_confirmation', 'scheduled', 'cancelled', 'completed')
        NOT NULL DEFAULT 'pending_confirmation',

    requested_at DATETIME NOT NULL,
    confirmed_at DATETIME NULL,
    execute_after DATETIME NULL,
    completed_at DATETIME NULL,
    cancelled_at DATETIME NULL,

    CONSTRAINT fk_deletion_requests_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    INDEX idx_deletion_requests_user_status (user_id, status),
    INDEX idx_deletion_requests_due (status, execute_after)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

-- Foto dan koordinat dapat dikosongkan: saat akun dihapus dan saat masa
-- retensi bukti (180 hari) habis. Baris presensi tetap ada untuk rekap UKM.
-- Kode yang membaca kolom ini harus menerima NULL.
ALTER TABLE attendances
    MODIFY lat DECIMAL(10, 7) NULL,
    MODIFY lng DECIMAL(10, 7) NULL,
    MODIFY jarak_m DECIMAL(10, 2) NULL,
    MODIFY accuracy_m DECIMAL(10, 2) NULL,
    MODIFY photo_path VARCHAR(255) NULL;
