// Ujian Fasa 1: struktur projek, keselamatan konfigurasi, pengimbas rahsia dan pelayan dev.
import { test, describe, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync, readdirSync } from 'node:fs';
import { execFileSync, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

import { checkConfig, validatePublicKey, validateSupabaseUrl } from '../public/js/core/config-guard.js';
import * as publicConfig from '../public/js/config.js';
import { scanText } from '../scripts/check-secrets.mjs';
import { createDevServer, resolveSafePath, parseGlobalHeaders, PUBLIC_DIR } from '../scripts/dev-server.mjs';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const read = (p) => readFileSync(join(ROOT, p), 'utf8');

// Bina JWT palsu (tidak bertandatangan sah) untuk ujian sahaja.
const fakeJwt = (payload) =>
  ['eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9', Buffer.from(JSON.stringify(payload)).toString('base64url'), 'c2lnbmF0dXJlLXBhbHN1LXVqaWFu'].join('.');
const VALID_URL = 'https://abcdefghijklmnopqrst.supabase.co';

describe('Struktur projek', () => {
  const required = [
    'package.json', '.gitignore', '.env.example', 'README.md',
    'docs/ARKITEKTUR.md', 'supabase/config.jsonc',
    'public/index.html', 'public/404.html', 'public/_headers', 'public/css/main.css', 'public/js/app.js',
    'public/js/config.js', 'public/js/core/config-guard.js',
    'scripts/check-secrets.mjs', 'scripts/dev-server.mjs',
    'docs/PANGKALAN-DATA.md', 'docs/PELAN-PEMBANGUNAN.md', 'docs/AKAUN-DAN-KONFIGURASI.md',
  ];
  for (const f of required) {
    test(`fail wujud: ${f}`, () => assert.ok(existsSync(join(ROOT, f)), `${f} tiada`));
  }

  test('.gitignore melindungi rahsia dan fail dijana', () => {
    const gi = read('.gitignore');
    for (const p of ['.env', 'supabase/functions/.env', 'node_modules/']) {
      assert.ok(gi.includes(p), `.gitignore tiada ${p}`);
    }
  });

  test('.env tidak dijejak oleh git', () => {
    const tracked = execFileSync('git', ['ls-files'], { cwd: ROOT, encoding: 'utf8' }).split('\n');
    assert.ok(!tracked.some((f) => /(^|\/)\.env$/.test(f)), '.env dijejak oleh git!');
  });

  test('tiada langkah build (deployment ZIP manual folder public/)', () => {
    const pkg = JSON.parse(read('package.json'));
    assert.equal(pkg.scripts.build, undefined, 'skrip build tidak dibenarkan');
    assert.ok(!existsSync(join(ROOT, 'netlify.toml')), 'netlify.toml tidak digunakan untuk deployment manual');
    assert.ok(!pkg.dependencies, 'frontend tidak boleh bergantung pada pakej npm');
  });
});

describe('Halaman HTML mematuhi CSP dan aksesibiliti asas', () => {
  const htmlFiles = readdirSync(PUBLIC_DIR).filter((f) => f.endsWith('.html'));
  for (const f of htmlFiles) {
    const html = readFileSync(join(PUBLIC_DIR, f), 'utf8');
    test(`${f}: lang="ms", viewport dan title`, () => {
      assert.match(html, /<html lang="ms">/);
      assert.match(html, /<meta name="viewport"/);
      assert.match(html, /<title>[^<]+<\/title>/);
    });
    test(`${f}: tiada skrip/gaya inline (CSP)`, () => {
      assert.doesNotMatch(html, /<script(?![^>]*\bsrc=)[^>]*>/i, 'skrip inline dijumpai');
      assert.doesNotMatch(html, /\son[a-z]+\s*=/i, 'pengendali acara inline dijumpai');
      assert.doesNotMatch(html, /\sstyle\s*=/i, 'atribut style inline dijumpai');
      assert.doesNotMatch(html, /<style[\s>]/i, 'tag <style> inline dijumpai');
    });
    test(`${f}: tiada sumber pihak ketiga`, () => {
      assert.doesNotMatch(html, /(src|href)="https?:\/\//i);
    });
  }
});

describe('Pengepala keselamatan (public/_headers)', () => {
  const h = parseGlobalHeaders(read('public/_headers'));
  test('CSP ketat', () => {
    const csp = h['Content-Security-Policy'];
    assert.ok(csp, 'CSP tiada');
    assert.match(csp, /default-src 'self'/);
    assert.match(csp, /script-src 'self'(;|$)/);
    assert.match(csp, /frame-ancestors 'none'/);
    assert.match(csp, /object-src 'none'/);
    assert.doesNotMatch(csp, /unsafe-inline|unsafe-eval/);
  });
  test('pengepala lain wujud', () => {
    assert.equal(h['X-Frame-Options'], 'DENY');
    assert.equal(h['X-Content-Type-Options'], 'nosniff');
    assert.ok(h['Referrer-Policy']);
    assert.ok(h['Permissions-Policy']);
    assert.match(h['Strict-Transport-Security'] || '', /max-age=\d{7,}/);
  });
});

describe('config-guard: hanya kunci AWAM dibenarkan ke pelayar', () => {
  test('menolak kunci secret baharu (sb_secret_)', () => {
    assert.match(validatePublicKey('sb_secret_' + 'x'.repeat(30)), /SECRET/);
  });
  test('menolak JWT service_role', () => {
    assert.match(validatePublicKey(fakeJwt({ role: 'service_role' })), /service_role/);
  });
  test('menerima JWT anon dan kunci publishable', () => {
    assert.equal(validatePublicKey(fakeJwt({ role: 'anon' })), null);
    assert.equal(validatePublicKey('sb_publishable_' + 'A'.repeat(20)), null);
  });
  test('menolak kunci tidak dikenali', () => {
    assert.ok(validatePublicKey('bukan-kunci'));
  });
  test('mengesahkan URL Supabase', () => {
    assert.equal(validateSupabaseUrl(VALID_URL), null);
    assert.equal(validateSupabaseUrl('http://127.0.0.1:54321'), null);
    assert.ok(validateSupabaseUrl('http://abcdefghijklmnopqrst.supabase.co'), 'http awam mesti ditolak');
    assert.ok(validateSupabaseUrl('https://evil.example.com'));
    assert.ok(validateSupabaseUrl(VALID_URL + '/rest/v1'));
  });
  test('konfigurasi kosong = mod pembangunan (bukan ralat)', () => {
    const r = checkConfig({ url: '', key: '' });
    assert.equal(r.configured, false);
    assert.deepEqual(r.errors, []);
  });
  test('kunci service_role menyebabkan aplikasi TIDAK bersambung', () => {
    const r = checkConfig({ url: VALID_URL, key: fakeJwt({ role: 'service_role' }) });
    assert.equal(r.configured, false);
    assert.equal(r.errors.length, 1);
  });
  test('konfigurasi sah diterima dan dibersihkan', () => {
    const r = checkConfig({ url: VALID_URL + '/', key: fakeJwt({ role: 'anon' }) });
    assert.equal(r.configured, true);
    assert.equal(r.supabaseUrl, VALID_URL);
  });
  test('public/js/config.js semasa tidak mengandungi kunci rahsia', () => {
    const r = checkConfig({ url: publicConfig.SUPABASE_URL, key: publicConfig.SUPABASE_PUBLISHABLE_KEY });
    assert.deepEqual(r.errors, [], r.errors.join(' '));
  });
});

describe('Pengimbas rahsia', () => {
  test('mengesan rahsia yang ditanam', () => {
    const samples = [
      'const k = "sb_secret_' + 'a'.repeat(32) + '";',
      '-----BEGIN ' + 'PRIVATE KEY-----',
      'GOCSPX-' + 'b'.repeat(28),
      'BCL_WEBHOOK_' + 'SECRET=' + 'c'.repeat(24),
      'key: ' + fakeJwt({ role: 'service_role' }),
    ];
    for (const s of samples) assert.ok(scanText(s).length > 0, `tidak dikesan: ${s.slice(0, 20)}…`);
  });
  test('tidak memberi amaran palsu untuk JWT anon dan rujukan env()', () => {
    assert.equal(scanText('anon: ' + fakeJwt({ role: 'anon' })).length, 0);
    assert.equal(scanText('"secret": "env(SUPABASE_AUTH_EXTERNAL_GOOGLE_SECRET)"').length, 0);
    assert.equal(scanText('const s = Deno.env.get("BCL_WEBHOOK_SECRET");').length, 0);
  });
  test('repositori semasa bersih daripada rahsia', () => {
    const r = spawnSync(process.execPath, [join(ROOT, 'scripts/check-secrets.mjs')], { cwd: ROOT, encoding: 'utf8' });
    assert.equal(r.status, 0, r.stderr);
  });
});

describe('Pelayan pembangunan', () => {
  let server;
  let base;
  before(async () => {
    server = createDevServer();
    await new Promise((res) => server.listen(0, '127.0.0.1', res));
    base = `http://127.0.0.1:${server.address().port}`;
  });
  after(() => server.close());

  test('resolveSafePath menyekat path traversal', () => {
    assert.equal(resolveSafePath('/../package.json'), null);
    assert.equal(resolveSafePath('/%2e%2e/%2e%2e/etc/passwd'), null);
    assert.equal(resolveSafePath('/..%2fpackage.json'), null);
    assert.equal(resolveSafePath('/%00'), null);
    assert.equal(resolveSafePath('/_headers'), null);
    assert.equal(resolveSafePath('/'), join(PUBLIC_DIR, 'index.html'));
  });

  test('menghidangkan index.html dengan pengepala keselamatan', async () => {
    const r = await fetch(base + '/');
    assert.equal(r.status, 200);
    assert.match(r.headers.get('content-type'), /text\/html/);
    assert.match(r.headers.get('content-security-policy'), /default-src 'self'/);
    assert.equal(r.headers.get('x-frame-options'), 'DENY');
    assert.match(await r.text(), /RPT &amp; RPH Generator 2027/);
  });

  test('404 untuk fail tiada dan traversal', async () => {
    assert.equal((await fetch(base + '/tiada.html')).status, 404);
    assert.equal((await fetch(base + '/..%2fpackage.json')).status, 404);
    assert.equal((await fetch(base + '/_headers')).status, 404);
  });

  test('kaedah selain GET/HEAD ditolak', async () => {
    assert.equal((await fetch(base + '/', { method: 'POST' })).status, 405);
  });
});
