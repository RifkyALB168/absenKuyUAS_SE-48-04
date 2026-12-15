-- 0001_events.sql — additive schema for the events slice (Ibnu, M3).
-- Forward-only, additive. MySQL 8 / InnoDB. No destructive statements.

CREATE TABLE IF NOT EXISTS users (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  email VARCHAR(255) NOT NULL UNIQUE,
  email_verified_at DATETIME NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'active'
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS user_groups (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'active'
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS memberships (
  group_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  role ENUM('anggota', 'pengurus') NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'active',
  PRIMARY KEY (group_id, user_id)
) ENGINE = InnoDB;

CREATE TABLE IF NOT EXISTS events (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  group_id BIGINT UNSIGNED NOT NULL,
  title VARCHAR(255) NOT NULL,
  description TEXT NULL,
  schedule DATETIME NOT NULL,
  window_open DATETIME NOT NULL,
  window_close DATETIME NOT NULL,
  lat DOUBLE NOT NULL,
  lng DOUBLE NOT NULL,
  address VARCHAR(255) NULL,
  radius_m INT NOT NULL,
  status ENUM('published', 'cancelled') NOT NULL DEFAULT 'published',
  creator_id BIGINT UNSIGNED NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (group_id) REFERENCES user_groups(id),
  FOREIGN KEY (creator_id) REFERENCES users(id)
) ENGINE = InnoDB;
