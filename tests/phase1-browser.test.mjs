// Ujian pelayar (Playwright): halaman dimuat tanpa ralat konsol / pelanggaran CSP.
// Dilangkau secara automatik jika Playwright tiada dalam persekitaran.
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { createDevServer } from '../scripts/dev-server.mjs';

const require = createRequire(import.meta.url);
let playwright = null;
try {
  playwright = require('playwright');
} catch {
  /* tiada Playwright */
}

const skip = playwright ? false : 'Playwright tiada — ujian pelayar dilangkau';
let server;
let base;
let browser;

before(async () => {
  if (skip) return;
  server = createDevServer();
  await new Promise((res) => server.listen(0, '127.0.0.1', res));
  base = `http://127.0.0.1:${server.address().port}`;
  browser = await playwright.chromium.launch();
});

after(async () => {
  await browser?.close();
  server?.close();
});

test('laman utama dimuat tanpa ralat konsol atau pelanggaran CSP', { skip }, async () => {
  const page = await browser.newPage();
  const errors = [];
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', (e) => errors.push(e.message));
  await page.goto(base + '/', { waitUntil: 'load' });
  await page.waitForFunction(() => document.readyState === 'complete');
  assert.equal(await page.locator('h1').count(), 1);
  assert.deepEqual(errors, []);
  await page.close();
});

test('banner dipaparkan mengikut status konfigurasi', { skip }, async () => {
  const { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY } = await import('../public/js/config.js');
  const page = await browser.newPage();
  await page.goto(base + '/');
  const banner = page.locator('#status-banner');
  if (!SUPABASE_URL && !SUPABASE_PUBLISHABLE_KEY) {
    await banner.waitFor({ state: 'visible' });
    assert.match(await banner.textContent(), /belum dikonfigurasi/);
  } else {
    await page.waitForLoadState('load');
    assert.equal(await banner.isHidden(), true, await banner.textContent());
  }
  await page.close();
});
