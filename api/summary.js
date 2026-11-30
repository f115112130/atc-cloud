const { rows, send, fail } = require('./_db');

module.exports = async (req, res) => {
  try {
    const [total, bySource, daily, hourly, top, path] = await Promise.all([
      rows('SELECT COUNT(*) AS total, COUNT(DISTINCT raw_hex) AS telegrams, COUNT(DISTINCT atcid) AS atcids, ' +
           'COUNT(DISTINCT DATE(ts)) AS days, MIN(ts) AS first_ts, MAX(ts) AS last_ts, ' +
           'SUM(crc_ok=1) AS crc_pass, SUM(callon=1) AS callon, SUM(shunt=1) AS shunt FROM atc_record'),
      rows('SELECT source, COUNT(*) AS n FROM atc_record GROUP BY source ORDER BY n DESC'),
      rows('SELECT DATE(ts) AS d, COUNT(*) AS n FROM atc_record GROUP BY DATE(ts) ORDER BY d DESC LIMIT 30'),
      rows('SELECT HOUR(ts) AS h, COUNT(*) AS n FROM atc_record GROUP BY HOUR(ts) ORDER BY h'),
      rows('SELECT atcid, tccode, COUNT(*) AS n FROM atc_record GROUP BY atcid, tccode ORDER BY n DESC LIMIT 20'),
      rows('SELECT path_code, COUNT(*) AS n FROM atc_record GROUP BY path_code ORDER BY path_code'),
    ]);
    const now = new Date().toLocaleString('sv-SE', { timeZone: 'Asia/Taipei' });
    send(res, 200, { total, bySource, daily, hourly, top, path, now });
  } catch (e) { fail(res, e); }
};
