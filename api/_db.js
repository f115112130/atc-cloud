// 共用：連雲端 MySQL（TiDB Cloud / Aiven / 任何 MySQL 8 相容、需 TLS）。帳密只放在 Vercel 環境變數，不會傳給瀏覽器。
const mysql = require('mysql2/promise');

let pool;
function getPool() {
  if (!pool) {
    pool = mysql.createPool({
      host: (process.env.DB_HOST || '').trim(),
      port: Number((process.env.DB_PORT || '3306').trim()),
      user: (process.env.DB_USER || '').trim(),
      password: (process.env.DB_PASSWORD || '').trim(),
      database: (process.env.DB_NAME || 'atc').trim(),
      ssl: { minVersion: 'TLSv1.2', rejectUnauthorized: true },
      waitForConnections: true,
      connectionLimit: 3,
      connectTimeout: 8000,
      dateStrings: true,
      supportBigNumbers: true,
      bigNumberStrings: true,
    });
  }
  return pool;
}

// 與原本本機版相同：欄位值一律用字串（網頁端已照這個格式處理）
function stringify(rows) {
  return rows.map((r) => {
    const o = {};
    for (const k of Object.keys(r)) o[k] = r[k] === null || r[k] === undefined ? null : String(r[k]);
    return o;
  });
}

async function rows(sql, params) {
  const [r] = await getPool().query(sql, params || []);
  return stringify(r);
}

function send(res, status, body, cache) {
  res.statusCode = status;
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  // 邊緣快取 2 秒：很多人同時看也只會打一次資料庫，仍然接近即時
  res.setHeader('Cache-Control', cache || 's-maxage=2, stale-while-revalidate=5');
  res.end(typeof body === 'string' ? body : JSON.stringify(body));
}

function fail(res, e) {
  console.error(e && e.message);
  send(res, 500, { error: '資料庫讀取失敗' }, 'no-store');
}

module.exports = { rows, getPool, send, fail };
