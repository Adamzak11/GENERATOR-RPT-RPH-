// Ujian hujung-ke-hujung (E2E): pelayar Chromium sebenar + PostgreSQL (migrasi & RLS sebenar) + PostgREST
// + Edge Functions sebenar (Deno) + Auth/BCL tiruan. Dilangkau jika alat tidak tersedia.
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { readFileSync, mkdtempSync, rmSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const require = createRequire(import.meta.url);
let playwright = null;
try { playwright = require('playwright'); } catch { /* tiada */ }
const { toolsSupported } = await import('../scripts/tools.mjs');
const { postgresAvailable } = await import('../scripts/db-local.mjs');

const skip = !playwright ? 'Playwright tiada' : !toolsSupported() ? 'Alat (Deno/PostgREST) tidak disokong' : !postgresAvailable() ? 'PostgreSQL tiada' : false;

let stack;
let browser;
const errors = [];
const users = {};
const dl = mkdtempSync(join(tmpdir(), 'rpt-dl-'));

before(async () => {
  if (skip) return;
  const { startStack } = await import('../scripts/stack-local.mjs');
  stack = await startStack({ db: 'rpt_e2e', gatewayPort: 54321, sitePort: 8888 });
  browser = await playwright.chromium.launch();
});

after(async () => {
  await browser?.close();
  await stack?.stop();
  rmSync(dl, { recursive: true, force: true });
});

async function newUserPage(name) {
  const context = await browser.newContext({ acceptDownloads: true });
  const page = await context.newPage();
  page.on('console', (m) => {
    if (m.type() === 'error' && !/Failed to load resource/.test(m.text())) errors.push(`[${name}] ${m.text()}`);
  });
  page.on('pageerror', (e) => errors.push(`[${name}] ${e.message}`));
  page.on('dialog', (d) => d.accept());
  return page;
}

async function loginMagic(page, email) {
  await page.goto(`${stack.siteUrl}/log-masuk.html`);
  await page.fill('#email', email);
  await page.click('#btn-email');
  await page.getByText('Pautan log masuk telah dihantar').waitFor();
  const link = stack.magicLink(email);
  assert.ok(link, 'pautan Magic Link dijana');
  await page.goto(link);
  await page.waitForURL(/\/app\/$/);
  await page.locator('h1').first().waitFor();
}

const uid = (email) => stack.sql(`select id from public.profiles where email = '${email}'`)[0][0];

test('log masuk Magic Link (guru A) dan Google (guru B)', { skip }, async () => {
  users.a = await newUserPage('A');
  await loginMagic(users.a, 'guru.a@contoh.test');
  assert.match(await users.a.locator('.app-header').innerText(), /PERCUMA/);

  users.b = await newUserPage('B');
  stack.setNextGoogleUser('guru.b@contoh.test', 'Guru B');
  await users.b.goto(`${stack.siteUrl}/log-masuk.html`);
  await users.b.click('#btn-google');
  await users.b.waitForURL(/\/app\/$/);
  assert.match(await users.b.locator('.user-email').innerText(), /Guru B/);

  // Laluan dilindungi tanpa sesi → ke halaman log masuk
  const anon = await newUserPage('anon');
  await anon.goto(`${stack.siteUrl}/app/rpt.html`);
  await anon.waitForURL(/log-masuk\.html\?next=/);
  await anon.context().close();
});

test('admin: sediakan kurikulum, kalendar dan semak halaman admin', { skip }, async () => {
  users.adm = await newUserPage('ADM');
  await loginMagic(users.adm, 'admin@contoh.test');
  stack.sql(`insert into public.admin_users (user_id, role) values ('${uid('admin@contoh.test')}', 'super_admin')`);
  // Guru biasa tidak boleh buka admin
  await users.a.goto(`${stack.siteUrl}/admin/`);
  await users.a.waitForURL(/\/app\/\?akses=ditolak/);

  // Data kurikulum UJIAN (rekaan untuk ujian sahaja) diterbitkan melalui fungsi ujian
  users.cur = JSON.parse(stack.sql(`select tests.setup_published_curriculum('${uid('admin@contoh.test')}', 6)`)[0][0]);
  // Subjek kedua yang BELUM disahkan
  stack.sql(`insert into public.subjects (education_category, year_level, name) values ('perdana', 1, 'SUBJEK BELUM SAH')`);

  const p = users.adm;
  for (const path of ['/admin/', '/admin/guru.html', '/admin/bayaran.html', '/admin/kurikulum.html', '/admin/kurikulum.html?tab=laluan',
    '/admin/kurikulum.html?tab=subjek', `/admin/kurikulum.html?tab=kandungan&subjek=${users.cur.subject}`, '/admin/kalendar.html',
    '/admin/sekolah.html', '/admin/tetapan.html', '/admin/audit.html']) {
    await p.goto(stack.siteUrl + path);
    await p.locator('main h1').waitFor();
    await p.waitForLoadState('networkidle');
    assert.equal(await p.locator('.loading').count(), 0, `${path} selesai dimuat`);
    assert.doesNotMatch(await p.locator('body').innerText(), /\bnull\b|undefined|\[object /, `${path} tiada teks rosak`);
  }
  await p.goto(`${stack.siteUrl}/admin/`);
  await p.getByText('Guru berdaftar').waitFor();
  assert.match(await p.locator('.stats').first().innerText(), /3/);
});

test('admin: aliran kurikulum melalui UI (sumber → dokumen → semakan → sahkan)', { skip }, async () => {
  const p = users.adm;
  await p.goto(`${stack.siteUrl}/admin/kurikulum.html`);
  await p.getByRole('button', { name: '+ Tambah sumber' }).click();
  await p.locator('dialog').getByLabel('Nama sumber').fill('Bahagian Pembangunan Kurikulum (UJIAN)');
  await p.locator('dialog').getByRole('button', { name: 'Simpan' }).click();
  await p.getByText('Sumber ditambah.').waitFor();

  await p.getByRole('button', { name: '+ Tambah dokumen' }).click();
  const d = p.locator('dialog');
  await d.getByLabel('Sumber').selectOption({ label: 'Bahagian Pembangunan Kurikulum (UJIAN)' });
  await d.getByLabel('Tajuk dokumen').fill('DK UJIAN UI');
  await d.getByLabel('Pautan rasmi').fill('https://contoh.test/dk-ui.pdf');
  await d.getByRole('button', { name: 'Seterusnya' }).click();
  // Muat naik fail PDF kecil
  await p.locator('#dok-fail').setInputFiles({ name: 'dk.pdf', mimeType: 'application/pdf', buffer: Buffer.from('%PDF-1.4 ujian') });
  await p.locator('dialog').getByRole('button', { name: 'Simpan' }).click();
  await p.getByText('Dokumen ditambah').waitFor();
  const row = p.locator('tr', { hasText: 'DK UJIAN UI' });
  // Sahkan tanpa semakan → ditolak oleh pangkalan data
  await row.getByRole('button', { name: 'Sahkan' }).click();
  await p.locator('.toast', { hasText: /disemak dan diluluskan/ }).waitFor();
  await row.getByRole('button', { name: 'Rekod semakan' }).click();
  await p.locator('dialog').getByLabel('Keputusan').selectOption('lulus');
  await p.locator('dialog').getByRole('button', { name: 'Rekod semakan' }).click();
  await p.getByText('Semakan direkodkan.').waitFor();
  await p.locator('tr', { hasText: 'DK UJIAN UI' }).getByRole('button', { name: 'Sahkan' }).click();
  await p.getByText('Dokumen disahkan.').waitFor();
  const st = stack.sql(`select status, storage_path is not null, file_sha256 is not null from public.curriculum_documents where title = 'DK UJIAN UI'`)[0];
  assert.deepEqual(st, ['disahkan', 't', 't']);
});

test('guru: profil, subjek belum disahkan ditanda, jana RPT', { skip }, async () => {
  const p = users.a;
  await p.goto(`${stack.siteUrl}/app/profil.html`);
  await p.locator('main h1').waitFor();
  await p.waitForLoadState('networkidle');

  await p.goto(`${stack.siteUrl}/app/jana-rpt.html`);
  await p.getByRole('button', { name: /Kelas Perdana/ }).click();
  await p.getByText('Dokumen kurikulum belum disahkan — penjanaan rasmi belum tersedia.').first().waitFor();
  assert.ok(await p.getByRole('button', { name: /SUBJEK BELUM SAH/ }).isDisabled());
  await p.getByRole('button', { name: /SUBJEK UJIAN/ }).click();
  await p.getByRole('button', { name: 'Jana RPT' }).click();
  await p.waitForURL(/rpt-edit\.html\?id=.*baru=1/);
  await p.getByText('RPT berjaya dijana').waitFor();
  users.rptId = new URL(p.url()).searchParams.get('id');
  const body = await p.locator('body').innerText();
  assert.match(body, /TEKS UJIAN 1/);
  assert.doesNotMatch(body, /\bnull\b|undefined|\[object /);
  assert.match(body, /Cuti/i);
});

test('guru: edit catatan, eksport Word/Excel, halaman cetak', { skip }, async () => {
  const p = users.a;
  const notes = p.locator('textarea').first();
  await notes.fill('Catatan guru minggu 1');
  await p.getByRole('button', { name: /Simpan/ }).last().click();
  await p.waitForTimeout(500);
  const saved = stack.sql(`select count(*) from public.rpt_weekly_plans where rpt_id = '${users.rptId}' and teacher_notes = 'Catatan guru minggu 1'`)[0][0];
  assert.equal(saved, '1');

  const [docx] = await Promise.all([p.waitForEvent('download'), p.getByRole('button', { name: 'Muat turun Word' }).click()]);
  const docxPath = join(dl, 'rpt.docx');
  await docx.saveAs(docxPath);
  const [xlsx] = await Promise.all([p.waitForEvent('download'), p.getByRole('button', { name: 'Muat turun Excel' }).click()]);
  const xlsxPath = join(dl, 'rpt.xlsx');
  await xlsx.saveAs(xlsxPath);
  const check = execFileSync('python3', ['-I', '-c', `
import sys, zipfile
for f in sys.argv[1:]:
    z = zipfile.ZipFile(f); assert z.testzip() is None
    names = z.namelist()
    data = ''.join(z.read(n).decode('utf-8') for n in names if n.endswith('.xml'))
    assert 'TEKS UJIAN 1' in data, f
    assert 'Catatan guru minggu 1' in data, f
try:
    import docx, openpyxl
    d = docx.Document(sys.argv[1]); assert len(d.tables) >= 1
    wb = openpyxl.load_workbook(sys.argv[2]); ws = wb.active; assert ws.max_row > 5
    print('lib-ok')
except ImportError:
    print('zip-ok')
`, docxPath, xlsxPath]).toString();
  assert.match(check, /ok/);

  await p.goto(`${stack.siteUrl}/app/cetak.html?jenis=rpt&id=${users.rptId}`);
  await p.locator('.print-doc table').waitFor();
  assert.match(await p.locator('.print-doc').innerText(), /TEKS UJIAN 1/);
});

test('guru: jana RPH daripada RPT, edit, cari, salin, padam', { skip }, async () => {
  const p = users.a;
  await p.goto(`${stack.siteUrl}/app/jana-rph.html`);
  await p.locator('#rph-week').waitFor();
  await p.locator('#rph-title').fill('RPH Ujian Minggu 1');
  await p.getByRole('button', { name: 'Jana RPH' }).click();
  await p.waitForURL(/rph-edit\.html\?id=.*baru=1/);
  users.rphId = new URL(p.url()).searchParams.get('id');
  await p.locator('.official', { hasText: 'TEKS UJIAN' }).first().waitFor();

  await p.getByLabel('Objektif pembelajaran').fill('Murid dapat menyebut tiga contoh.');
  await p.locator('section', { hasText: 'Objektif & kriteria' }).getByRole('button', { name: 'Simpan' }).click();
  await p.getByText('Disimpan.').waitFor();

  await p.locator('.activity', { hasText: 'Permulaan' }).getByRole('button', { name: '+ Tambah aktiviti' }).click();
  await p.locator('dialog').getByLabel('Huraian aktiviti').fill('Nyanyian lagu pendek');
  await p.locator('dialog').getByLabel(/Masa/).fill('5');
  await p.locator('dialog').getByRole('button', { name: 'Tambah' }).click();
  await p.locator('.activity-row textarea').first().waitFor();
  assert.equal(await p.locator('.activity-row textarea').first().inputValue(), 'Nyanyian lagu pendek');

  await p.locator('#bahan-baru').fill('Kad bergambar');
  await p.getByRole('button', { name: '+ Tambah bahan' }).click();
  await p.getByText('Kad bergambar').waitFor();

  await p.getByLabel('Murid mencapai objektif').fill('20');
  await p.getByLabel('Jumlah murid').fill('25');
  await p.getByLabel('Catatan refleksi').fill('Kebanyakan murid mencapai objektif.');
  await p.getByRole('button', { name: 'Simpan refleksi' }).click();
  await p.getByText('Refleksi disimpan.').waitFor();

  const [docx] = await Promise.all([p.waitForEvent('download'), p.getByRole('button', { name: 'Muat turun Word' }).click()]);
  const docxPath = join(dl, 'rph.docx');
  await docx.saveAs(docxPath);
  const xml = execFileSync('python3', ['-I', '-c', 'import sys,zipfile;print(zipfile.ZipFile(sys.argv[1]).read("word/document.xml").decode())', docxPath]).toString();
  for (const s of ['Murid dapat menyebut', 'Nyanyian lagu pendek', 'Kad bergambar', 'TEKS UJIAN']) assert.ok(xml.includes(s), s);

  await p.goto(`${stack.siteUrl}/app/cetak.html?jenis=rph&id=${users.rphId}`);
  await p.locator('.print-doc').getByText('Kad bergambar').waitFor();

  // Senarai, carian dan salin
  await p.goto(`${stack.siteUrl}/app/rph.html`);
  await p.locator('#rph-q').fill('Ujian Minggu');
  await p.getByRole('button', { name: 'Tapis' }).click();
  await p.getByText('1 RPH ditemui.').waitFor();
  await p.locator('#rph-q').fill('tiada-padanan-xyz');
  await p.getByRole('button', { name: 'Tapis' }).click();
  await p.getByText('Tiada RPH sepadan').waitFor();
  await p.getByRole('button', { name: 'Set semula' }).click();
  await p.getByRole('button', { name: 'Salin' }).first().click();
  await p.locator('dialog').getByRole('button', { name: 'Salin' }).click();
  await p.waitForURL(/rph-edit\.html\?id=/);
  assert.equal(stack.sql(`select count(*) from public.rph_documents where owner_id = '${uid('guru.a@contoh.test')}'`)[0][0], '2');

  // RPH manual tanpa RPT
  await p.goto(`${stack.siteUrl}/app/jana-rph.html`);
  await p.getByRole('tab', { name: 'RPH tanpa RPT' }).click();
  await p.getByLabel('Tajuk RPH').fill('RPH manual ujian');
  await p.getByRole('button', { name: 'Cipta RPH' }).click();
  await p.waitForURL(/rph-edit\.html/);

  // Padam
  await p.getByRole('button', { name: 'Padam' }).first().click();
  await p.locator('dialog').getByRole('button', { name: 'Ya, padam' }).click();
  await p.waitForURL(/\/app\/rph\.html$/);
});

test('guru B tidak boleh melihat dokumen guru A', { skip }, async () => {
  const p = users.b;
  await p.goto(`${stack.siteUrl}/app/rpt-edit.html?id=${users.rptId}`);
  await p.getByText('RPT tidak dijumpai atau anda tiada akses.').waitFor();
  await p.goto(`${stack.siteUrl}/app/rph-edit.html?id=${users.rphId}`);
  await p.getByText('RPH tidak dijumpai atau anda tiada akses.').waitFor();
  await p.goto(`${stack.siteUrl}/app/cetak.html?jenis=rpt&id=${users.rptId}`);
  await p.getByText('Dokumen tidak dijumpai atau anda tiada akses.').waitFor();
  await p.goto(`${stack.siteUrl}/app/rpt.html`);
  await p.getByText('Anda belum mempunyai RPT.').waitFor();
  // Terus melalui API dengan token guru B
  const token = await p.evaluate(() => JSON.parse(Object.entries(localStorage).find(([k]) => /-auth-token$/.test(k))[1]).access_token);
  const r = await fetch(`${stack.gatewayUrl}/rest/v1/rpt_documents?id=eq.${users.rptId}`, { headers: { Authorization: `Bearer ${token}`, apikey: stack.anonKey } });
  assert.deepEqual(await r.json(), []);
  const u = await fetch(`${stack.gatewayUrl}/rest/v1/profiles?id=eq.${uid('guru.b@contoh.test')}`, {
    method: 'PATCH', headers: { Authorization: `Bearer ${token}`, apikey: stack.anonKey, 'Content-Type': 'application/json' },
    body: JSON.stringify({ pro_expires_at: '2099-01-01T00:00:00Z' }) });
  assert.ok(u.status >= 400, 'guru tidak boleh menetapkan pro_expires_at sendiri');
});

test('langganan: bayar melalui BCL, webhook menyemak dengan API, PRO aktif', { skip }, async () => {
  const p = users.b;
  await p.goto(`${stack.siteUrl}/app/langganan.html`);
  // Pintas pengalihan ke BCL — ambil URL borang sahaja
  await p.route('https://mamatkilat.bcl.my/**', (r) => r.fulfill({ status: 200, contentType: 'text/html', body: '<p>BCL</p>' }));
  await p.locator('#btn-pay').click();
  await p.waitForURL(/bcl\.my\/form\/rpt-rph-generator-2027-pro/);
  const formUrl = new URL(p.url());
  assert.equal(formUrl.searchParams.get('email'), 'guru.b@contoh.test');

  const order = 'LINK-90001';
  stack.addBclTransaction(order, { id: 77001, payer_email: 'guru.b@contoh.test', transaction_type: 'live', currency: 'MYR',
    amount: '15.00', status: 3, is_paid: true, created_at: '21/12/2026 10:00:00' });
  const bad = await stack.sendWebhook(order, 'payment-success', 'token-salah');
  assert.equal(bad.status, 401);
  const r1 = await stack.sendWebhook(order);
  assert.equal(r1.status, 200);
  const r2 = await stack.sendWebhook(order);
  assert.equal(r2.body.result ?? r2.body.outcome, 'duplicate');

  await p.goto(`${stack.siteUrl}/bayaran/selesai.html`);
  await p.getByText('Bayaran berjaya').waitFor();
  await p.goto(`${stack.siteUrl}/app/langganan.html`);
  assert.match(await p.locator('.app-header').innerText(), /PRO/);
  const exp = stack.sql(`select pro_expires_at::date from public.profiles where email = 'guru.b@contoh.test'`)[0][0];
  assert.equal(exp, '2027-12-21');
  assert.equal(stack.sql(`select count(*) from public.payments where status = 'paid'`)[0][0], '1');

  // Admin nampak bayaran
  await users.adm.goto(`${stack.siteUrl}/admin/bayaran.html`);
  await users.adm.getByText(order).first().waitFor();
});

test('tiada ralat konsol atau pelanggaran CSP sepanjang ujian', { skip }, () => {
  assert.deepEqual(errors, []);
});
