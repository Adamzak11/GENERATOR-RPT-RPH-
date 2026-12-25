// Komponen paparan yang dikongsi antara halaman.
import { h } from './dom.js';
import { optionalTag, isRtl } from './data.js';

export function quotaBlock(sub) {
  const line = (label, used, quota) => h('div', { class: 'stack' },
    h('div', { class: 'row row-between' }, h('span', {}, label),
      h('strong', {}, quota === null || quota === undefined ? `${used} (tiada had)` : `${used} / ${quota}`)),
    quota ? h('progress', { max: quota, value: Math.min(used, quota), 'aria-label': label }) : null);
  return h('div', { class: 'stack' },
    line('RPT dijana tahun ini', sub.rpt_used, sub.rpt_quota),
    line('RPH dijana tahun ini', sub.rph_used, sub.rph_quota),
    h('p', { class: 'small muted' }, `Had harian (polisi penggunaan wajar): ${sub.daily_doc_limit} dokumen sehari.`));
}

/** Paparan satu item kurikulum rasmi (teks salinan — baca sahaja). */
export function officialItem(it) {
  const rtl = isRtl(it.snapshot_text);
  return h('div', { class: rtl ? 'official jawi' : 'official', dir: rtl ? 'rtl' : null },
    it.snapshot_code ? h('span', { class: 'official-code' }, it.snapshot_code) : null,
    h('span', {}, it.snapshot_text),
    optionalTag(it) ? h('span', { class: 'official-ref' }, ` [${optionalTag(it)}]`) : null,
    it.snapshot_page_ref ? h('span', { class: 'official-ref' }, ` (ms. ${it.snapshot_page_ref})`) : null);
}
