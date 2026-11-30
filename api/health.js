const { rows, send } = require('./_db');

// 用來檢查「Vercel ↔ 雲端資料庫」是否接通：打開 /api/health（不會顯示任何密碼）
function redact(m) {
  let t = String(m || '');
  for (const k of ['DB_HOST', 'DB_USER', 'DB_PASSWORD']) {
    const v = (process.env[k] || '').trim();
    if (v) t = t.split(v).join('***');
  }
  return t;
}

module.exports = async (req, res) => {
  const env = {};
  for (const k of ['DB_HOST', 'DB_PORT', 'DB_USER', 'DB_PASSWORD', 'DB_NAME']) env[k] = process.env[k] ? 'set' : 'MISSING';
  try {
    const r = await rows('SELECT 1 AS ok, VERSION() AS version');
    send(res, 200, { db: 'ok', version: r[0].version, env }, 'no-store');
  } catch (e) {
    send(res, 500, {
      db: 'error',
      code: e.code || null,
      errno: e.errno || null,
      sqlState: e.sqlState || null,
      message: redact(e.message),
      userLen: (process.env.DB_USER || '').length,
      passLen: (process.env.DB_PASSWORD || '').trim().length,
      passHasSpace: /\s/.test(process.env.DB_PASSWORD || ''),
      deploy: (process.env.VERCEL_GIT_COMMIT_SHA || '').slice(0, 7),
      env,
      hint: Object.values(env).includes('MISSING')
        ? '有環境變數沒設定（MISSING）：到 Vercel Settings → Environment Variables 補上，再 Redeploy'
        : '變數都有設定：檢查帳號/密碼是否正確，以及 TiDB 的 IP 允許名單',
    }, 'no-store');
  }
};
