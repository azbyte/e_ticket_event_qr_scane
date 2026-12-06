/**
 * Simple utility validators
 */

const validateEmail = (email) => {
  const re = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
  return re.test(email);
};

const validatePassword = (password) => {
  return password && password.length >= 6;
};

/**
 * Format kode tiket yang sah:
 *  - `ETK-XXXXXX` : ID publik ringkas (format saat ini, alfabet Crockford),
 *  - `TKT-<32 hex>`: kode lama buatan RPC database (tiket yang belum dirapikan).
 */
const TICKET_CODE_PATTERN = /^(ETK-[0-9A-HJKMNP-TV-Z]{6}|TKT-[0-9a-fA-F]{32})$/;

const validateTicketCode = (code) => TICKET_CODE_PATTERN.test(String(code ?? '').trim());

/**
 * Username akun: 3–40 karakter, huruf kecil/angka serta `.`, `_`, `-`.
 * Huruf besar dinormalkan menjadi huruf kecil oleh pemanggil, sehingga pola ini
 * hanya memeriksa bentuk akhir yang disimpan.
 */
const USERNAME_PATTERN = /^[a-z0-9._-]{3,40}$/;

/** Username tidak boleh seluruhnya angka agar tidak tertukar dengan ID. */
const isDigitsOnly = (username) => /^[0-9]+$/.test(username);

const normalizeUsername = (username) => String(username ?? '').trim().toLowerCase();

/**
 * @returns {string|null} pesan kesalahan, atau `null` bila username sah.
 */
const validateUsername = (username) => {
  if (typeof username !== 'string') return 'Username harus berupa teks.';
  const normalized = normalizeUsername(username);
  if (!normalized) return 'Username wajib diisi.';
  if (!USERNAME_PATTERN.test(normalized)) {
    return 'Username 3–40 karakter dan hanya boleh berisi huruf, angka, titik, garis bawah, atau tanda hubung.';
  }
  if (isDigitsOnly(normalized)) return 'Username tidak boleh hanya berisi angka.';
  return null;
};

module.exports = {
  validateEmail,
  validatePassword,
  validateTicketCode,
  validateUsername,
  normalizeUsername,
  USERNAME_PATTERN,
};