CREATE DATABASE IF NOT EXISTS atc DEFAULT CHARACTER SET utf8mb4;
USE atc;
CREATE TABLE IF NOT EXISTS atc_record (
  id BIGINT AUTO_INCREMENT PRIMARY KEY,
  ts DATETIME NOT NULL,
  raw_hex CHAR(8) NOT NULL,
  level TINYINT,
  channel TINYINT,
  atcid VARCHAR(8),
  tccode VARCHAR(16),
  shunt TINYINT,
  callon TINYINT,
  path_code TINYINT,
  cleared TINYINT,
  crc_ok TINYINT,
  source VARCHAR(32) NOT NULL,
  src_file VARCHAR(128),
  KEY idx_ts (ts),
  KEY idx_atcid (atcid),
  KEY idx_src (source, ts, raw_hex)
) DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS tc_table (
  atcid VARCHAR(8) PRIMARY KEY,
  tccode VARCHAR(16)
) DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS audio_wave (
  id INT AUTO_INCREMENT PRIMARY KEY,
  created DATETIME NOT NULL,
  source VARCHAR(64) NOT NULL,
  src_file VARCHAR(255) NOT NULL,
  kind VARCHAR(32) NOT NULL,
  sample_rate INT NOT NULL,
  n INT NOT NULL,
  x_label VARCHAR(16),
  y_label VARCHAR(16),
  INDEX (source, src_file, kind)
) DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS audio_point (
  wave_id INT NOT NULL,
  i INT NOT NULL,
  x DOUBLE NOT NULL,
  y DOUBLE NOT NULL,
  y2 DOUBLE NULL,
  PRIMARY KEY (wave_id, i)
) DEFAULT CHARSET=utf8mb4;
SHOW TABLES;
