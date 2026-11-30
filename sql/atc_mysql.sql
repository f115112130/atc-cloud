-- ============================================================================
--  ATC 電報資料庫（MySQL 8.x）
--  用法：在 MySQL Workbench 開這個檔案，一段一段（選取後按閃電）執行。
--  路徑請改成你自己的，Windows 路徑要用正斜線，例如 C:/atc/xxx.csv
--  注意：這份腳本我沒有在 MySQL 上實際執行過，欄位公式已用老師的解碼檔驗證
--        （11,933 行的 ATCID、TCCode、Shunt、Callon、PathCode、ClearedSections 全部相符）。
-- ============================================================================

-- ---------- 0. 建資料庫 ----------
CREATE DATABASE IF NOT EXISTS atc DEFAULT CHARACTER SET utf8mb4;
USE atc;

-- ---------- 1. 資料表 ----------
-- 解碼後的電報（每個人各自的庫、最後共用的庫，都用這一張）
CREATE TABLE IF NOT EXISTS atc_record (
  id         BIGINT AUTO_INCREMENT PRIMARY KEY,
  ts         DATETIME     NOT NULL,       -- 電報出現的時間
  raw_hex    CHAR(8)      NOT NULL,       -- 32 位元電報（16 進位）
  level      TINYINT,                     -- 0x數值（0～100，推測是訊號強度）
  channel    TINYINT,                     -- 1 / 2（推測是 L / R）
  atcid      VARCHAR(8),                  -- 例如 5537
  tccode     VARCHAR(16),                 -- 查表得到，查不到是 ????
  shunt      TINYINT,
  callon     TINYINT,
  path_code  TINYINT,
  cleared    TINYINT,                     -- ClearedSections
  crc_ok     TINYINT,                     -- 1 = CRC-7 通過
  source     VARCHAR(32)  NOT NULL,       -- 誰的資料：teacher / 你的名字，合併時靠這欄區分
  src_file   VARCHAR(128),                -- 來自哪個檔案
  KEY idx_ts (ts),
  KEY idx_atcid (atcid),
  KEY idx_src (source, ts, raw_hex)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ATCID -> TCCode 查表（152 筆，檔案：tc_table.csv）
CREATE TABLE IF NOT EXISTS tc_table (
  atcid  VARCHAR(8) PRIMARY KEY,
  tccode VARCHAR(16)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 老師數值檔的暫存表（一行：2025-05-09 00:34:02=DD29105E,0x3D,2）
CREATE TABLE IF NOT EXISTS atc_raw (
  ts        DATETIME,
  raw_hex   CHAR(8),
  level_raw VARCHAR(8),
  channel   TINYINT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ---------- 2. 允許 LOAD DATA LOCAL ----------
-- MySQL Workbench：連線設定 → Advanced → Others 加一行  OPT_LOCAL_INFILE=1
-- 伺服器端也要開：
SET GLOBAL local_infile = 1;

-- ---------- 3. 匯入查表 ----------
LOAD DATA LOCAL INFILE 'C:/atc/tc_table.csv'
INTO TABLE tc_table
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES
(atcid, tccode);

-- ---------- 4A. 匯入「C# 程式匯出的 CSV」 ----------
-- C# 的「ATC 電報解碼」視窗 → 匯出 CSV（MySQL）…，欄位順序已經和 atc_record 一致
LOAD DATA LOCAL INFILE 'C:/atc/20250509.csv'
INTO TABLE atc_record
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\r\n'
IGNORE 1 LINES
(ts, raw_hex, level, channel, atcid, tccode, shunt, callon, path_code, cleared, crc_ok, source, src_file);

-- ---------- 4B. 匯入「老師的數值檔」並用 SQL 解碼 ----------
TRUNCATE TABLE atc_raw;

LOAD DATA LOCAL INFILE 'C:/atc/20250509.txt'
INTO TABLE atc_raw
FIELDS TERMINATED BY ','
LINES TERMINATED BY '\r\n'
(@a, level_raw, channel)
SET ts      = STR_TO_DATE(SUBSTRING_INDEX(@a, '=', 1), '%Y-%m-%d %H:%i:%s'),
    raw_hex = SUBSTRING_INDEX(@a, '=', -1);

-- 位元切法：bit31~26 + bit25~19 = ATCID，bit18 Shunt，bit17 Callon，bit16~12 PathCode，bit11~7 ClearedSections，bit6~0 CRC
-- ATCID 前 6 位元與後 7 位元各自補成 2 位數字（不能用 LPAD，LPAD 會把 3 位數截斷）
INSERT INTO atc_record (ts, raw_hex, level, channel, atcid, tccode, shunt, callon, path_code, cleared, crc_ok, source, src_file)
SELECT s.ts,
       s.raw_hex,
       CONV(SUBSTRING(s.level_raw, 3), 16, 10),
       s.channel,
       s.atcid,
       COALESCE(t.tccode, '????'),
       (s.v >> 18) & 1,
       (s.v >> 17) & 1,
       (s.v >> 12) & 31,
       (s.v >> 7)  & 31,
       NULL,                                   -- 老師檔沒有 CRC 結果；CRC 用 C# 程式驗證過全部通過
       'teacher',
       '20250509.txt'
FROM (
  SELECT s0.*,
         CONCAT(IF(((s0.v >> 26) & 63)  < 10, '0', ''), ((s0.v >> 26) & 63),
                IF(((s0.v >> 19) & 127) < 10, '0', ''), ((s0.v >> 19) & 127)) AS atcid
  FROM (SELECT ts, raw_hex, level_raw, channel, CONV(raw_hex, 16, 10) + 0 AS v FROM atc_raw) s0
) s
LEFT JOIN tc_table t ON t.atcid = s.atcid;

-- ---------- 5. 驗證 ----------
SELECT source, COUNT(*) AS 筆數, MIN(ts) AS 最早, MAX(ts) AS 最晚 FROM atc_record GROUP BY source;

-- ---------- 6. 比對：老師的 vs 我們解的 ----------
-- 6-1 兩邊都有、但內容不同的
SELECT t.ts, t.raw_hex, t.atcid AS 老師_atcid, o.atcid AS 我們_atcid,
       t.path_code AS 老師_path, o.path_code AS 我們_path
FROM atc_record t
JOIN atc_record o ON o.ts = t.ts AND o.raw_hex = t.raw_hex
WHERE t.source = 'teacher' AND o.source <> 'teacher'
  AND (t.atcid <> o.atcid OR t.path_code <> o.path_code OR t.cleared <> o.cleared
       OR t.shunt <> o.shunt OR t.callon <> o.callon);

-- 6-2 老師有、我們沒解出來的（漏掉的）
SELECT t.ts, t.raw_hex, t.atcid
FROM atc_record t
LEFT JOIN atc_record o ON o.ts = t.ts AND o.raw_hex = t.raw_hex AND o.source <> 'teacher'
WHERE t.source = 'teacher' AND o.id IS NULL
ORDER BY t.ts;

-- ---------- 7. 把資料做有效運用（範例查詢） ----------
-- 7-1 每個 ATCID（列車）出現幾次
SELECT atcid, COUNT(*) AS 次數, MIN(ts) AS 第一次, MAX(ts) AS 最後一次
FROM atc_record WHERE source = 'teacher' GROUP BY atcid ORDER BY 次數 DESC;

-- 7-2 每個軌道電路（TCCode）的電報數量
SELECT tccode, COUNT(*) AS 次數 FROM atc_record WHERE source = 'teacher' GROUP BY tccode ORDER BY 次數 DESC;

-- 7-3 每小時電報量
SELECT DATE_FORMAT(ts, '%Y-%m-%d %H:00') AS 小時, COUNT(*) AS 筆數
FROM atc_record WHERE source = 'teacher' GROUP BY 小時 ORDER BY 小時;

-- 7-4 某一個 ATCID 的時間序列（看列車走過哪些軌道電路）
SELECT ts, tccode, path_code, cleared, level
FROM atc_record WHERE atcid = '5537' AND source = 'teacher' ORDER BY ts;

-- 7-5 CRC 錯誤的比例（我們解的資料）
SELECT source, SUM(crc_ok = 0) AS CRC錯誤, COUNT(*) AS 全部,
       ROUND(100 * SUM(crc_ok = 0) / COUNT(*), 2) AS 百分比
FROM atc_record WHERE crc_ok IS NOT NULL GROUP BY source;

-- ---------- 8. 合併到「共用的 MySQL」 ----------
-- 做法 A（建議）：各自匯出自己的資料，再匯入共用主機
--   命令列（自己的電腦）：
--     mysqldump -u root -p --no-create-info --skip-add-drop-table --complete-insert --skip-extended-insert ^
--               --where="source='你的名字'" atc atc_record > mine.sql
--   把 mine.sql 交給管理共用主機的人，在主機上：
--     mysql -u root -p atc < mine.sql
--   （--no-create-info 沒帶 id，匯入時 id 會自動重新編號，不會撞到別人的資料）
--
-- 做法 B：直接用 CSV 搬運（最簡單，也適合上傳到雲端磁碟後讓管理者匯入）
--   C# 匯出的 CSV 裡已經有 source、src_file 欄位，管理者直接用第 4A 段的 LOAD DATA 匯入即可。
--
-- 做法 C：共用主機開放連線（之後選一台電腦當主機時）
--   CREATE USER 'team'@'%' IDENTIFIED BY '請改密碼';
--   GRANT SELECT, INSERT ON atc.* TO 'team'@'%';
--   同時主機的防火牆要開 3306，並用 VPN 或校內網路連線，不要直接曝露在網際網路。


-- ============================================================
-- 波形與頻譜的數值：程式「送到資料庫分析」時會自動建立這兩張表並上傳（不再傳圖片）
-- ============================================================
CREATE TABLE IF NOT EXISTS audio_wave (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    created     DATETIME     NOT NULL,
    source      VARCHAR(64)  NOT NULL,
    src_file    VARCHAR(255) NOT NULL,
    kind        VARCHAR(32)  NOT NULL,      -- spectrum（頻譜）/ waveform（波形）
    sample_rate INT          NOT NULL,
    n           INT          NOT NULL,      -- 點數
    x_label     VARCHAR(16),
    y_label     VARCHAR(16),
    INDEX (source, src_file, kind)
) DEFAULT CHARSET=utf8mb4;
CREATE TABLE IF NOT EXISTS audio_point (
    wave_id INT    NOT NULL,
    i       INT    NOT NULL,
    x       DOUBLE NOT NULL,                -- 頻譜：Hz；波形：秒
    y       DOUBLE NOT NULL,                -- 頻譜：dBFS；波形：該段最大值
    y2      DOUBLE NULL,                    -- 波形：該段最小值
    PRIMARY KEY (wave_id, i)
) DEFAULT CHARSET=utf8mb4;
