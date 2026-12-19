
-- Migration 003: Events dan Attendances

CREATE TABLE IF NOT EXISTS events (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    group_id BIGINT UNSIGNED NOT NULL,

    title VARCHAR(150) NOT NULL,
    address VARCHAR(255) NULL,

    lat DECIMAL(10, 7) NOT NULL,
    lng DECIMAL(10, 7) NOT NULL,
    radius_m INT UNSIGNED NOT NULL DEFAULT 100,

    window_open DATETIME NOT NULL,
    window_close DATETIME NOT NULL,

    status ENUM('draft', 'published', 'cancelled', 'completed')
        NOT NULL DEFAULT 'draft',

    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
        ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_events_group
        FOREIGN KEY (group_id)
        REFERENCES user_groups(id)
        ON DELETE CASCADE,

    INDEX idx_events_group_status (group_id, status),
    INDEX idx_events_window (window_open, window_close)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;


CREATE TABLE IF NOT EXISTS attendances (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    event_id BIGINT UNSIGNED NOT NULL,
    user_id BIGINT UNSIGNED NOT NULL,

    lat DECIMAL(10, 7) NOT NULL,
    lng DECIMAL(10, 7) NOT NULL,
    jarak_m DECIMAL(10, 2) NOT NULL,
    accuracy_m DECIMAL(10, 2) NOT NULL,

    photo_path VARCHAR(255) NOT NULL,
    is_mocked BOOLEAN NOT NULL DEFAULT FALSE,

    status ENUM(
        'hadir',
        'izin_pending',
        'izin_disetujui',
        'izin_ditolak',
        'ditolak'
    ) NOT NULL DEFAULT 'hadir',

    request_id CHAR(32) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_attendances_event
        FOREIGN KEY (event_id)
        REFERENCES events(id)
        ON DELETE CASCADE,

    CONSTRAINT fk_attendances_user
        FOREIGN KEY (user_id)
        REFERENCES users(id)
        ON DELETE CASCADE,

    UNIQUE KEY uq_attendance_event_user (event_id, user_id),
    UNIQUE KEY uq_attendance_request_id (request_id),

    INDEX idx_attendances_user_created (user_id, created_at),
    INDEX idx_attendances_event_status (event_id, status)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;
