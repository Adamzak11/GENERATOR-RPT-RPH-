#!/usr/bin/env node
// Pelayan pembangunan setempat untuk folder public/.
// Menggunakan pengepala keselamatan yang SAMA seperti Netlify (dibaca dari public/_headers).
// Tiada kebergantungan luar.

import { createServer } from 'node:http';
import { readFile, stat } from 'node:fs/promises';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join, normalize, extname, sep } from 'node:path';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
export const PUBLIC_DIR = join(ROOT, 'public');

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.ico': 'image/x-icon',
  '.woff2': 'font/woff2',
  '.txt': 'text/plain; charset=utf-8',
};

/** Baca blok "/*" daripada fail _headers format Netlify. */
export function parseGlobalHeaders(text) {
  const headers = {};
  let inGlobal = false;
  for (const raw of text.split(/\r?\n/)) {
    if (!raw.trim() || raw.trim().startsWith('#')) continue;
    if (!/^\s/.test(raw)) {
      inGlobal = raw.trim() === '/*';
      continue;
    }
    if (!inGlobal) continue;
    const idx = raw.indexOf(':');
    if (idx > 0) headers[raw.slice(0, idx).trim()] = raw.slice(idx + 1).trim();
  }
  return headers;
}

function devHeaders() {
  const h = parseGlobalHeaders(readFileSync(join(PUBLIC_DIR, '_headers'), 'utf8'));
  // Pembangunan setempat: benarkan Supabase setempat & buang arahan khusus HTTPS.
  if (h['Content-Security-Policy']) {
    h['Content-Security-Policy'] = h['Content-Security-Policy']
      .replace("connect-src 'self'", "connect-src 'self' http://127.0.0.1:54321 ws://127.0.0.1:54321")
      .replace(/;\s*upgrade-insecure-requests/, '');
  }
  delete h['Strict-Transport-Security'];
  return h;
}

/**
 * Tukar path URL kepada fail dalam public/. Pulangkan null jika cuba keluar
 * dari folder public/ (serangan path traversal) atau path tidak sah.
 */
export function resolveSafePath(urlPath) {
  let decoded;
  try {
    decoded = decodeURIComponent(urlPath.split('?')[0].split('#')[0]);
  } catch {
    return null;
  }
  if (decoded.includes('\0')) return null;
  if (decoded.endsWith('/')) decoded += 'index.html';
  const full = normalize(join(PUBLIC_DIR, decoded));
  if (full !== PUBLIC_DIR && !full.startsWith(PUBLIC_DIR + sep)) return null;
  // Jangan hidangkan fail konfigurasi Netlify.
  if (full === join(PUBLIC_DIR, '_headers') || full === join(PUBLIC_DIR, '_redirects')) return null;
  return full;
}

/**
 * @param {{ configJs?: string }} [opts] configJs: kandungan ganti untuk /js/config.js
 *   (digunakan oleh ujian hujung-ke-hujung supaya aplikasi bersambung ke tumpukan setempat).
 */
export function createDevServer(opts = {}) {
  const headers = devHeaders();
  return createServer(async (req, res) => {
    for (const [k, v] of Object.entries(headers)) res.setHeader(k, v);
    if (req.method !== 'GET' && req.method !== 'HEAD') {
      res.writeHead(405, { Allow: 'GET, HEAD' }).end();
      return;
    }
    if (opts.configJs && (req.url || '').split('?')[0] === '/js/config.js') {
      res.writeHead(200, { 'Content-Type': MIME['.js'], 'Cache-Control': 'no-cache' }).end(opts.configJs);
      return;
    }
    const send404 = async () => {
      const body = await readFile(join(PUBLIC_DIR, '404.html')).catch(() => Buffer.from('404'));
      res.writeHead(404, { 'Content-Type': MIME['.html'] }).end(req.method === 'HEAD' ? undefined : body);
    };
    let file = resolveSafePath(req.url || '/');
    if (!file) return send404();
    try {
      let st = await stat(file);
      if (st.isDirectory()) {
        file = join(file, 'index.html');
        st = await stat(file);
      }
      const body = await readFile(file);
      res.writeHead(200, { 'Content-Type': MIME[extname(file)] || 'application/octet-stream' });
      res.end(req.method === 'HEAD' ? undefined : body);
    } catch {
      return send404();
    }
  });
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const port = Number(process.env.PORT) || 8888;
  createDevServer().listen(port, '127.0.0.1', () => {
    console.log(`✔ Pelayan pembangunan berjalan di http://127.0.0.1:${port}  (Ctrl+C untuk berhenti)`);
  });
}
