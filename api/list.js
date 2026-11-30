const { rows, send, fail } = require('./_db');

const COLS = 'ts, raw_hex, atcid, tccode, shunt, callon, path_code, cleared, crc_ok, source';

module.exports = async (req, res) => {
  try {
    let q = (req.query && req.query.q) || '';
    if (Array.isArray(q)) q = q[0];
    q = String(q).trim().slice(0, 20);
    if (!q) return send(res, 200, await rows(`SELECT ${COLS} FROM atc_record ORDER BY ts DESC, id DESC LIMIT 200`));
    const like = '%' + q.replace(/\\/g, '\\\\').replace(/%/g, '\\%').replace(/_/g, '\\_') + '%';
    send(res, 200, await rows(
      `SELECT ${COLS} FROM atc_record WHERE raw_hex LIKE ? OR atcid LIKE ? OR tccode LIKE ? ORDER BY ts DESC, id DESC LIMIT 200`,
      [like, like, like]));
  } catch (e) { fail(res, e); }
};
