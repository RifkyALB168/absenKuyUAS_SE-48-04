-- Migration 011: PRD v1.2 - Identity
-- Pertahankan email lama sebagai data migrasi, bukan identitas login.
-- ID, password, sesi, riwayat, dan keanggotaan akun tidak diubah.

ALTER TABLE users
    MODIFY email VARCHAR(191) NULL,
    ADD COLUMN username VARCHAR(50) NULL AFTER name,
    ADD COLUMN nim VARCHAR(30) NULL AFTER username,
    ADD UNIQUE KEY uq_users_username (username),
    ADD UNIQUE KEY uq_users_nim (nim);

-- Username akun lama dibentuk deterministik dari email dan ID.
-- Suffix ID menjamin setiap username hasil migrasi berbeda.
UPDATE users
SET username = CASE
    WHEN CHAR_LENGTH(
        REGEXP_REPLACE(
            LOWER(SUBSTRING_INDEX(email, '@', 1)),
            '[^a-z0-9._-]',
            '_'
        )
    ) < 3
    THEN CONCAT('legacy_', id)
    ELSE CONCAT(
        LEFT(
            REGEXP_REPLACE(
                LOWER(SUBSTRING_INDEX(email, '@', 1)),
                '[^a-z0-9._-]',
                '_'
            ),
            29
        ),
        '_',
        id
    )
END
WHERE username IS NULL;
