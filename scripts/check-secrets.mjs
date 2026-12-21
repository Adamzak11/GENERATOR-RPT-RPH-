#!/usr/bin/env node
// Imbas repositori dan folder public/ untuk rahsia yang tersilap dimasukkan.
// Dijalankan setiap kali build (Netlify) dan dalam ujian. Build GAGAL jika rahsia dijumpai.

import { execFileSync } from 'node:child_process';
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join, relative } from 'node:path';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const MAX_BYTES = 2 * 1024 * 1024;

const RULES = [
  { name: 'Kunci secret Supabase (sb_secret_)', re: /sb_secret_[A-Za-z0-9_-]{10,}/g },
  { name: 'Kunci peribadi (private key)', re: /-----BEGIN (?:RSA |EC |DSA |OPENSSH |ENCRYPTED )?PRIVATE KEY-----/g },
  { name: 'Rahsia klien Google OAuth', re: /GOCSPX-[A-Za-z0-9_-]{20,}/g },
  { name: 'Token GitHub', re: /\bgh[pousr]_[A-Za-z0-9]{30,}\b/g },
  {
    name: 'Nilai rahsia ditetapkan terus',
    // Contoh: SUPABASE_SERVICE_ROLE_KEY=abc...  atau  BCL_WEBHOOK_SECRET: "abc..."
    re: /\b[A-Z0-9_]*(?:SERVICE_ROLE|SECRET|PRIVATE_KEY|API_KEY|PASSWORD)[A-Z0-9_]*\s*[=:]\s*["']?([A-Za-z0-9_\-+/.]{16,})/g,
  },
];

const JWT_RE = /\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b/g;

/** Kembalikan senarai penemuan dalam satu teks. */
export function scanText(text) {
  const findings = [];
  const lines = text.split(/\r?\n/);
  lines.forEach((line, i) => {
    for (const rule of RULES) {
      rule.re.lastIndex = 0;
      if (rule.re.test(line)) findings.push({ line: i + 1, rule: rule.name });
    }
    JWT_RE.lastIndex = 0;
    for (const m of line.matchAll(JWT_RE)) {
      try {
        const payload = JSON.parse(Buffer.from(m[0].split('.')[1], 'base64url').toString('utf8'));
        if (payload && payload.role && payload.role !== 'anon') {
          findings.push({ line: i + 1, rule: `JWT dengan role "${payload.role}"` });
        }
      } catch {
        /* bukan JWT sebenar */
      }
    }
  });
  return findings;
}

function listFiles() {
  const files = new Set();
  try {
    const out = execFileSync('git', ['ls-files', '-co', '--exclude-standard', '-z'], { cwd: ROOT, encoding: 'utf8' });
    out.split('\0').filter(Boolean).forEach((f) => files.add(f));
  } catch {
    /* bukan repo git — teruskan dengan public/ sahaja */
  }
  // Semua fail dalam public/ akan diterbitkan, termasuk fail yang di-ignore (contoh config.js).
  const walk = (dir) => {
    for (const name of readdirSync(join(ROOT, dir))) {
      const rel = join(dir, name);
      const st = statSync(join(ROOT, rel));
      if (st.isDirectory()) walk(rel);
      else files.add(rel);
    }
  };
  walk('public');
  return [...files].filter((f) => !f.startsWith('node_modules/'));
}

function main() {
  let total = 0;
  for (const file of listFiles()) {
    const abs = join(ROOT, file);
    let st;
    try {
      st = statSync(abs);
    } catch {
      continue; // fail telah dipadam
    }
    if (!st.isFile() || st.size > MAX_BYTES) continue;
    const text = readFileSync(abs, 'utf8');
    if (text.includes('\0')) continue; // fail binari
    for (const f of scanText(text)) {
      total++;
      console.error(`✖ ${relative(ROOT, abs)}:${f.line} — ${f.rule}`);
    }
  }
  if (total) {
    console.error(`\n${total} kemungkinan rahsia dijumpai. Buang rahsia tersebut sebelum commit/deploy.`);
    process.exit(1);
  }
  console.log('✔ Tiada rahsia dijumpai.');
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) main();
