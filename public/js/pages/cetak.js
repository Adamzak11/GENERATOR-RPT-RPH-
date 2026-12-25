// Halaman cetak / simpan sebagai PDF. Menggunakan model dokumen yang SAMA dengan eksport Word,
// jadi kandungan PDF dan Word sentiasa sepadan. PDF dihasilkan oleh pelayar (Cetak → Simpan sebagai PDF).
import { h, param, uuidParam, fill } from '../core/dom.js';
import { requireSession } from '../core/session.js';
import { friendlyError } from '../core/errors.js';
import { loadRpt, loadRph } from '../core/data.js';
import { rptModel, rphModel } from '../export/models.js';

function runs(p) {
  if (typeof p === 'string') return [p];
  const list = p.runs ?? [{ text: p.text ?? '', bold: p.bold, italic: p.italic }];
  return list.map((r) => {
    const lines = String(r.text ?? '').split('\n');
    const parts = lines.flatMap((l, i) => (i ? [h('br'), l] : [l]));
    let el = h('span', {}, parts);
    if (r.bold) el = h('strong', {}, el);
    if (r.italic) el = h('em', {}, el);
    return el;
  });
}

function cell(tag, c) {
  const paras = Array.isArray(c) ? c : [c];
  return h(tag, {}, paras.map((p, i) => (paras.length > 1 || p.rtl
    ? h('div', { class: [i ? 'cell-para' : '', p.rtl ? 'jawi' : ''].join(' ').trim() || null, dir: p.rtl ? 'rtl' : null }, runs(p)) : runs(p))));
}

function renderModel(model) {
  return model.blocks.map((b) => {
    if (b.type === 'heading') return h(b.level === 2 ? 'h2' : 'h1', {}, b.text);
    if (b.type === 'para') return h('p', { class: [b.align === 'center' ? 'center' : '', b.size ? 'source-note' : '', b.rtl ? 'jawi' : ''].join(' ').trim() || null, dir: b.rtl ? 'rtl' : null }, runs(b));
    if (b.type === 'table') {
      return h('table', {},
        h('colgroup', {}, (b.widths ?? []).map((w) => h('col', { class: `w-${Math.round(w)}` }))),
        h('thead', {}, h('tr', {}, b.header.map((x) => h('th', { scope: 'col' }, x)))),
        h('tbody', {}, b.rows.map((r) => h('tr', {}, r.map((c) => cell('td', c))))));
    }
    return null;
  });
}

(async () => {
  const root = document.getElementById('app');
  const jenis = param('jenis');
  const id = uuidParam('id');
  let ctx;
  try {
    ctx = await requireSession();
  } catch (e) {
    fill(root, h('div', { class: 'container main alert alert-error' }, friendlyError(e)));
    return;
  }
  document.body.classList.add('print-page');
  if (!id || !['rpt', 'rph'].includes(jenis)) {
    fill(root, h('p', { class: 'container main' }, 'Dokumen tidak dijumpai.'));
    return;
  }
  try {
    const data = jenis === 'rpt' ? await loadRpt(ctx.client, id) : await loadRph(ctx.client, id);
    if (!data) {
      fill(root, h('p', { class: 'container main' }, 'Dokumen tidak dijumpai atau anda tiada akses.'));
      return;
    }
    const model = jenis === 'rpt' ? rptModel(data, ctx.profile) : rphModel(data, ctx.profile);
    document.title = `${model.title} — Cetak`;
    const back = jenis === 'rpt' ? `/app/rpt-edit.html?id=${id}` : `/app/rph-edit.html?id=${id}`;
    fill(root, 
      h('div', { class: 'print-toolbar' },
        h('a', { class: 'button button-secondary', href: back }, '← Kembali'),
        h('button', { type: 'button', class: 'button', onclick: () => window.print() }, 'Cetak / Simpan PDF'),
        h('span', { class: 'small muted' }, 'Pilih "Simpan sebagai PDF" dalam tetingkap cetak untuk menghasilkan fail PDF.')),
      h('article', { class: `print-doc ${model.landscape ? 'print-compact' : 'print-portrait'}`.trim() }, renderModel(model)));
  } catch (e) {
    fill(root, h('div', { class: 'container main alert alert-error' }, friendlyError(e)));
  }
})();
