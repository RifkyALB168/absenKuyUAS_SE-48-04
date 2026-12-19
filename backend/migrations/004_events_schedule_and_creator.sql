-- Migration 004: kolom schedule dan creator pada events
-- Additive, forward-only. MySQL 8 / InnoDB. No destructive statements.
-- Melengkapi tabel `events` dari migrasi 003 dengan kolom yang dipakai
-- endpoint events: `description`, `schedule`, dan `creator_id`.
ALTER TABLE events
    ADD COLUMN description TEXT NULL AFTER title,
    ADD COLUMN schedule DATETIME NOT NULL AFTER description,
    ADD COLUMN creator_id BIGINT UNSIGNED NOT NULL AFTER schedule,
    ADD CONSTRAINT fk_events_creator
        FOREIGN KEY (creator_id)
        REFERENCES users(id)
        ON DELETE CASCADE,
    ADD INDEX idx_events_creator (creator_id, schedule);
