#!/usr/bin/env node
// Jana public/js/config.js daripada pembolehubah persekitaran.
//
// Hanya nilai AWAM dibenarkan: URL projek Supabase dan kunci anon/publishable.
// Skrip ini MENOLAK kunci service_role / secret supaya ia tidak terdedah
// kepada pelayar walaupun tersilap tetapan di Netlify.

import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const OUTPUT = join(ROOT, 'public', 'js', 'config.js');

/** Baca fail .env ringkas (KEY=nilai). Nilai sedia ada dalam process.env diutamakan. */
export function loadDotEnv(path = join(ROOT, '.env')) {
  const out = {};
  if (!existsSync(path)) return out;
  for (const raw of readFileSync(path, 'utf8').split(/\r?\n/)) {
    const line = raw.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq < 1) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) {
      value = value.slice(1, -1);
    }
    out[key] = value;
  }
  return out;
}

function decodeJwtPayload(token) {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  try {
    return JSON.parse(Buffer.from(parts[1], 'base64url').toString('utf8'));
  } catch {
    return null;
  }
}

/**
 * Sahkan kunci Supabase yang akan dihantar ke pelayar.
 * Pulangkan mesej ralat (string) atau null jika selamat.
 */
export function validatePublicKey(key) {
  if (!key) return 'SUPABASE_ANON_KEY kosong.';
  if (key.startsWith('sb_secret_')) {
    return 'BAHAYA: Ini kunci SECRET Supabase. Guna kunci "publishable" / "anon" sahaja.';
  }
  if (key.startsWith('sb_publishable_')) {
    return /^sb_publishable_[A-Za-z0-9_-]{10,}$/.test(key) ? null : 'Format kunci publishable tidak sah.';
  }
  const payload = decodeJwtPayload(key);
  if (!payload) return 'Format SUPABASE_ANON_KEY tidak dikenali (bukan JWT atau sb_publishable_).';
  if (payload.role !== 'anon') {
    return `BAHAYA: Kunci ini mempunyai role "${payload.role}". Hanya role "anon" dibenarkan di frontend.`;
  }
  return null;
}

/** Sahkan URL projek Supabase. Pulangkan mesej ralat atau null. */
export function validateSupabaseUrl(url) {
  if (!url) return 'SUPABASE_URL kosong.';
  let u;
  try {
    u = new URL(url);
  } catch {
    return 'SUPABASE_URL bukan URL yang sah.';
  }
  const isLocal = u.protocol === 'http:' && (u.hostname === '127.0.0.1' || u.hostname === 'localhost');
  const isCloud = u.protocol === 'https:' && /^[a-z0-9]{20}\.supabase\.co$/.test(u.hostname);
  if (!isLocal && !isCloud) {
    return 'SUPABASE_URL mesti https://<ref>.supabase.co (atau http://127.0.0.1 untuk pembangunan setempat).';
  }
  if (u.pathname !== '/' || u.search || u.hash) return 'SUPABASE_URL tidak boleh mengandungi path/query.';
  return null;
}

/** Hasilkan kandungan config.js. JSON di-escape supaya selamat. */
export function renderConfig(cfg) {
  const json = JSON.stringify(cfg, null, 2).replace(/</g, '\\u003c');
  return `// FAIL DIJANA AUTOMATIK oleh scripts/build-config.mjs — jangan edit secara manual.\n` +
    `// Mengandungi nilai AWAM sahaja.\n` +
    `window.RPT_CONFIG = Object.freeze(${json});\n`;
}

export function buildConfig(env) {
  const url = (env.SUPABASE_URL || '').trim().replace(/\/+$/, '');
  const key = (env.SUPABASE_ANON_KEY || '').trim();
  const isProductionBuild = env.CONTEXT === 'production' || env.CONTEXT === 'deploy-preview' || env.CONTEXT === 'branch-deploy';

  // Jika tiada nilai langsung semasa pembangunan setempat: benarkan, tetapi tandakan belum dikonfigurasi.
  if (!url && !key && !isProductionBuild) {
    return { ok: true, warning: 'Supabase belum dikonfigurasi (SUPABASE_URL / SUPABASE_ANON_KEY kosong).', config: { configured: false, supabaseUrl: '', supabaseAnonKey: '' } };
  }

  const errors = [validateSupabaseUrl(url), validatePublicKey(key)].filter(Boolean);
  if (errors.length) return { ok: false, errors };
  return { ok: true, config: { configured: true, supabaseUrl: url, supabaseAnonKey: key } };
}

function main() {
  const env = { ...loadDotEnv(), ...process.env };
  const result = buildConfig(env);
  if (!result.ok) {
    for (const e of result.errors) console.error(`✖ ${e}`);
    console.error('Build dihentikan. Betulkan pembolehubah persekitaran dan cuba lagi.');
    process.exit(1);
  }
  if (result.warning) console.warn(`⚠ ${result.warning}`);
  writeFileSync(OUTPUT, renderConfig(result.config));
  console.log(`✔ ${OUTPUT.replace(ROOT + '/', '')} dijana.`);
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) main();
