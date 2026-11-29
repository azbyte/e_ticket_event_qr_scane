const fs = require('node:fs');
const path = require('node:path');

const root = path.resolve(__dirname, '..');
const extensions = new Set(['.js', '.json']);
// `.venv`/`venv`/`__pycache__` adalah environment Python lokal (alat validasi
// e-tiket), bukan sumber proyek: di dalamnya ada berkas JS milik paket pihak
// ketiga yang tidak boleh ikut diperiksa.
const excludedDirs = new Set(['node_modules', '.git', '.venv', 'venv', '__pycache__']);
const failures = [];

function collectFiles(directory) {
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    if (entry.isDirectory() && excludedDirs.has(entry.name)) continue;
    const fullPath = path.join(directory, entry.name);
    if (entry.isDirectory()) collectFiles(fullPath);
    else if (entry.isFile() && extensions.has(path.extname(entry.name))) checkFile(fullPath);
  }
}

function checkPath(target) {
  const fullPath = path.resolve(root, target);
  if (!fs.existsSync(fullPath)) {
    failures.push(`${target}: path not found`);
    return;
  }
  if (fs.statSync(fullPath).isDirectory()) {
    collectFiles(fullPath);
    return;
  }
  if (extensions.has(path.extname(fullPath))) checkFile(fullPath);
}

function checkFile(file) {
  const relative = path.relative(root, file);
  const content = fs.readFileSync(file, 'utf8');
  const lines = content.split(/\r?\n/);
  lines.forEach((line, index) => {
    if (/[\t ]+$/.test(line)) failures.push(`${relative}:${index + 1}: trailing whitespace`);
  });

  if (path.extname(file) === '.json') {
    try {
      JSON.parse(content);
    } catch (error) {
      failures.push(`${relative}: invalid JSON (${error.message})`);
    }
  }
}

// Mode targeted: `node scripts/check-format.js src/controllers/authController.js`
// hanya memeriksa path yang diberikan. Tanpa argumen, seluruh `backend/` diperiksa
// seperti di CI.
const targets = process.argv.slice(2).filter((argument) => !argument.startsWith('-'));

if (targets.length) for (const target of targets) checkPath(target);
else collectFiles(root);

if (failures.length) {
  console.error(failures.map((failure) => `- ${failure}`).join('\n'));
  process.exit(1);
}

console.log(
  targets.length
    ? `Formatting check passed for ${targets.length} path(s).`
    : 'Formatting check passed (trailing whitespace and JSON syntax).',
);