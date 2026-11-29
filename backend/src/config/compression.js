const compression = require('compression');

/**
 * Opsi middleware kompresi respons (`compression`).
 *
 * Respons JSON terbesar aplikasi ini adalah daftar peserta/order dan ringkasan
 * dashboard. Tanpa kompresi, daftar peserta 500 baris mengirim ± 267 KB; dengan
 * gzip ± 13 KB (hemat ± 95%). Browser Flutter Web dan `package:http` mengirim
 * `Accept-Encoding: gzip` secara default, sehingga kontrak API tidak berubah —
 * hanya transfer yang lebih kecil.
 *
 * Dikecualikan:
 * - `/media/**` : gambar desain tiket (PNG/JPEG) sudah terkompresi.
 * - `application/pdf` : PDF hasil render sudah padat; meng-gzip ulang hanya
 *   membuang CPU pada proses yang memang CPU-bound.
 * Ambang bawaan `compression` (1 KB) membiarkan respons kecil (mis. `/health`)
 * apa adanya.
 *
 * Dipisahkan dari `app.js` agar perilaku filter dapat diverifikasi langsung.
 */
const compressionOptions = {
  filter: (req, res) => {
    if (req.path.startsWith('/media')) return false;
    const contentType = res.getHeader('Content-Type');
    if (typeof contentType === 'string' && contentType.startsWith('application/pdf')) {
      return false;
    }
    return compression.filter(req, res);
  },
};

module.exports = { compressionOptions };
