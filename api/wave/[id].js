const { getPool, send, fail } = require('../_db');

module.exports = async (req, res) => {
  try {
    const id = Number(req.query.id);
    if (!Number.isInteger(id) || id < 0) return send(res, 400, { error: 'bad id' }, 'no-store');
    const [r] = await getPool().query('SELECT x, y, y2 FROM audio_point WHERE wave_id=? ORDER BY i', [id]);
    const x = [], y = [], y2 = [];
    let has2 = false;
    for (const p of r) {
      x.push(Number(p.x)); y.push(Number(p.y));
      if (p.y2 === null) y2.push(null); else { has2 = true; y2.push(Number(p.y2)); }
    }
    // 波形資料不會變（同一個 id），可以快取久一點
    send(res, 200, { x, y, y2: has2 ? y2 : null }, 's-maxage=60, stale-while-revalidate=300');
  } catch (e) { fail(res, e); }
};
