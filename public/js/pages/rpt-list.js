// RPT Saya — senarai, buka, salin, padam (dengan pengesahan).
import { h, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, confirmDialog, formDialog, table, badge, emptyState, loading } from '../core/ui.js';
import { fmtDateTime, KATEGORI, STATUS_DOKUMEN } from '../core/format.js';

(async () => {
  const { ctx, main } = await mountPage({ active: 'rpt', title: 'RPT Saya' });
  const { client } = ctx;
  const box = h('div');
  append(main, h('div', { class: 'row' }, h('a', { class: 'button', href: '/app/jana-rpt.html' }, '+ Jana RPT baharu')), h('br'), box);

  async function load() {
    loading(box);
    const { data, error } = await client.from('rpt_documents')
      .select('id, title, academic_year, education_category, year_level, status, updated_at, subjects(name), teacher_classes(name)')
      .order('updated_at', { ascending: false });
    if (error) return toastError(error);
    fill(box, data.length ? table(['Tajuk', 'Subjek', 'Kategori', 'Tahun akademik', 'Status', 'Dikemas kini', 'Tindakan'],
      data.map((r) => h('tr', {},
        h('td', {}, h('a', { href: `/app/rpt-edit.html?id=${r.id}` }, r.title), r.teacher_classes ? h('div', { class: 'small muted' }, r.teacher_classes.name) : null),
        h('td', {}, r.subjects?.name ?? ''),
        h('td', {}, `${KATEGORI[r.education_category]} T${r.year_level}`),
        h('td', {}, r.academic_year),
        h('td', {}, badge(STATUS_DOKUMEN[r.status], r.status === 'muktamad' ? 'ok' : 'neutral')),
        h('td', { class: 'small' }, fmtDateTime(r.updated_at)),
        h('td', { class: 'num' },
          h('a', { class: 'button button-small', href: `/app/rpt-edit.html?id=${r.id}` }, 'Buka'), ' ',
          h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => duplicate(r) }, 'Salin'), ' ',
          h('button', { type: 'button', class: 'button button-small button-danger', onclick: () => remove(r) }, 'Padam')))))
      : emptyState('Anda belum mempunyai RPT.', h('a', { class: 'button', href: '/app/jana-rpt.html' }, 'Jana RPT pertama')));
  }

  async function duplicate(r) {
    const v = await formDialog({ title: 'Salin RPT', intro: 'Salinan dikira dalam kuota RPT anda.',
      fields: [{ name: 'title', label: 'Tajuk salinan', required: true, maxlength: 200, value: `${r.title} (salinan)`.slice(0, 200) }],
      submitText: 'Salin' });
    if (!v) return;
    const { data, error } = await client.rpc('duplicate_rpt', { p_rpt_id: r.id, p_title: v.title });
    if (error) return toastError(error);
    toast('RPT disalin.');
    location.assign(`/app/rpt-edit.html?id=${data}`);
  }

  async function remove(r) {
    const ok = await confirmDialog({ title: 'Padam RPT?', danger: true, confirmText: 'Ya, padam',
      message: `RPT "${r.title}" akan dipadam secara kekal. RPH yang dipautkan akan KEKAL tetapi tidak lagi dipautkan kepada RPT ini. Tindakan ini tidak boleh dibatalkan. Kuota yang telah digunakan tidak dikembalikan.` });
    if (!ok) return;
    const { error } = await client.from('rpt_documents').delete().eq('id', r.id);
    if (error) return toastError(error);
    toast('RPT dipadam.');
    load();
  }

  load();
})();
