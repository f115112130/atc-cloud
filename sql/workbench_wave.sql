-- ============================================================================
--  在 MySQL Workbench 看「波形／頻譜數值」與自動找出的峰值（需要 MySQL 8.0 以上）
--  先在程式按「送到資料庫分析」上傳過至少一個音檔。一段一段選取後按閃電執行。
--  Workbench 本身不會畫曲線，數值與峰值看這裡；畫出來的圖看即時網頁。
-- ============================================================================
USE atc;

-- 1. 有哪些波形／頻譜（記下 id）
SELECT id, created, source, src_file, kind, sample_rate, n AS 點數
FROM audio_wave ORDER BY id DESC;

-- 2. 建立「頻譜峰值」檢視：自動找出所有局部最大值，rnk=1 是最強的
CREATE OR REPLACE VIEW v_spectrum_peaks AS
SELECT w.id AS wave_id, w.source, w.src_file,
       ROUND(p.x, 2) AS 頻率_Hz, ROUND(p.y, 1) AS 強度_dBFS,
       RANK() OVER (PARTITION BY p.wave_id ORDER BY p.y DESC) AS rnk
FROM (SELECT wave_id, i, x, y,
             LAG(y)  OVER (PARTITION BY wave_id ORDER BY i) AS y_prev,
             LEAD(y) OVER (PARTITION BY wave_id ORDER BY i) AS y_next
      FROM audio_point) p
JOIN audio_wave w ON w.id = p.wave_id AND w.kind = 'spectrum'
WHERE p.y >= p.y_prev AND p.y > p.y_next;

-- 3. 某一個頻譜最強的 10 個峰值（把 1 改成你的 wave_id；最新的頻譜用下一段）
SELECT * FROM v_spectrum_peaks WHERE wave_id = 1 AND rnk <= 10 ORDER BY rnk;

-- 3b. 最新一份頻譜的前 10 個峰值
SELECT * FROM v_spectrum_peaks
WHERE wave_id = (SELECT MAX(id) FROM audio_wave WHERE kind = 'spectrum') AND rnk <= 10 ORDER BY rnk;

-- 4. 老師指定的 583 ± 8 Hz 範圍內的頻譜數值（看載波附近的形狀）
SELECT ROUND(x, 2) AS 頻率_Hz, ROUND(y, 1) AS 強度_dBFS
FROM audio_point
WHERE wave_id = (SELECT MAX(id) FROM audio_wave WHERE kind = 'spectrum')
  AND x BETWEEN 575 AND 591 ORDER BY x;

-- 5. 波形：最大振幅出現的時間點（前 10 名）
SELECT ROUND(x, 3) AS 時間_秒, ROUND(y, 4) AS 最大值, ROUND(y2, 4) AS 最小值
FROM audio_point
WHERE wave_id = (SELECT MAX(id) FROM audio_wave WHERE kind = 'waveform')
ORDER BY y DESC LIMIT 10;

-- 6. 波形全部數值（可在結果表格上按右鍵／Export 匯出成 CSV 用 Excel 畫圖）
SELECT ROUND(x, 4) AS 時間_秒, y AS 最大值, y2 AS 最小值
FROM audio_point
WHERE wave_id = (SELECT MAX(id) FROM audio_wave WHERE kind = 'waveform')
ORDER BY i;

-- 7. 原始取樣表（位置／位址／Hex／十進位／二進位），和網頁上的「原始取樣表」一樣
--    十進位＝數值 × 32768 取整數；Hex、二進位是這個 16 位元整數的補數表示
SELECT CAST(x AS UNSIGNED)                                                   AS 位置,
       CONCAT('0x', LPAD(HEX(CAST(x AS UNSIGNED) * 2), 6, '0'))             AS 位址,
       CONCAT('0x', LPAD(HEX(CAST(ROUND(y * 32768) AS SIGNED) & 65535), 4, '0')) AS Hex,
       CAST(ROUND(y * 32768) AS SIGNED)                                      AS 十進位,
       LPAD(BIN(CAST(ROUND(y * 32768) AS SIGNED) & 65535), 16, '0')          AS 二進位_16bit,
       ROUND(y, 6)                                                           AS 數值
FROM audio_point
WHERE wave_id = (SELECT MAX(id) FROM audio_wave WHERE kind = 'samples')
ORDER BY i;
