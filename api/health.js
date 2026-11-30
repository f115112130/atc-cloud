const { rows, send } = require('./_db');

// 用來檢查「Vercel ↔ 雲端資料庫」是否接通：打開 /api/health
module.exports = async (req, res) => {
  try {
    const r = await rows('SELECT 1 AS ok, VERSION() AS version');
    send(res, 200, { db: 'ok', version: r[0].version }, 'no-store');
  } catch (e) {
    send(res, 500, { db: 'error', code: e.code || null, hint: '檢查 DB_HOST、DB_USER、DB_PASSWORD 環境變數，以及資料庫是否允許連線' }, 'no-store');
  }
};
