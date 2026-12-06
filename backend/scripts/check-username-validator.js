/**
 * Verifikasi cepat validator username (tanpa dependensi test runner).
 * Jalankan: node scripts/check-username-validator.js
 */
const assert = require('assert');
const { validateUsername, normalizeUsername } = require('../src/utils/validators');

const cases = [
  // [input, harapan valid?]
  ['penyelenggara', true],
  ['event.jakarta_01', true],
  ['abc', true],
  ['EventJKT', true],
  ['12345a', true],
  ['', false],
  ['   ', false],
  ['ab', false],
  ['a'.repeat(41), false],
  ['nama penyelenggara', false],
  ['user@email', false],
  ['emoji😀', false],
  ['nama/tim', false],
  ['12345', false],
  [null, false],
  [123, false],
];

let failed = 0;
for (const [input, expected] of cases) {
  const error = validateUsername(input);
  const valid = error === null;
  try {
    assert.strictEqual(valid, expected, `input=${JSON.stringify(input)} → ${error}`);
  } catch (e) {
    failed += 1;
    console.error(`FAIL ${e.message}`);
  }
}

assert.strictEqual(normalizeUsername('  EventJKT '), 'eventjkt');

if (failed > 0) {
  console.error(`${failed} kasus gagal.`);
  process.exit(1);
}
console.log(`OK — ${cases.length} kasus validator username lulus.`);
