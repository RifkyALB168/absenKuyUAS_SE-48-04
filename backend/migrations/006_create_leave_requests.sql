-- Migration 006: Pengajuan izin dan sakit (S1)
-- Semua waktu disimpan dalam UTC dan diisi oleh aplikasi.

-- Pengajuan izin memakai satu baris attendances (status izin_*) supaya langsung
-- terbaca oleh riwayat dan rekap, tetapi tidak punya data lokasi.
ALTER TABLE attendances
    MODIFY lat DECIMAL(10, 7) NULL,
    MODIFY lng DECIMAL(10, 7) NULL,
    MODIFY jarak_m DECIMAL(10, 2) NULL,
    MODIFY accuracy_m DECIMAL(10, 2) NULL;

CREATE TABLE IF NOT EXISTS leave_requests (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    attendance_id BIGINT UNSIGNED NOT NULL,

    type ENUM('sakit', 'izin') NOT NULL,
    reason VARCHAR(200) NOT NULL,
    evidence_path VARCHAR(255) NOT NULL,
    created_at DATETIME NOT NULL,

    decided_by BIGINT UNSIGNED NULL,
    decided_at DATETIME NULL,

    CONSTRAINT fk_leave_requests_attendance
        FOREIGN KEY (attendance_id)
        REFERENCES attendances(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_leave_requests_decider
        FOREIGN KEY (decided_by)
        REFERENCES users(id)
        ON DELETE SET NULL,

    UNIQUE KEY uq_leave_requests_attendance (attendance_id)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;
