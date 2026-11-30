const { rows, send, fail } = require('./_db');

module.exports = async (req, res) => {
  try {
    let r;
    try {
      r = await rows('SELECT id, created, source, src_file, kind, sample_rate, n, x_label, y_label FROM audio_wave ORDER BY created DESC, id DESC LIMIT 60');
    } catch (e) {
      if (e && e.code === 'ER_NO_SUCH_TABLE') r = [];   // 還沒上傳過波形
      else throw e;
    }
    send(res, 200, r);
  } catch (e) { fail(res, e); }
};
