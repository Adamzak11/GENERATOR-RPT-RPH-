// RPH Saya — cari, tapis, buka, salin, padam.
import { h, clear, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, confirmDialog, formDialog, table, badge, emptyState, loading } from '../core/ui.js';
import { fmtDate, fmtDay, fmtTime, STATUS_DOKUMEN, toDateOnly } from '../core/format.js';

const PAGE = 50;

(async () => {
  const { ctx, main } = await mountPage({ active: 'rph', title: 'RPH Saya' });
  const { client } = ctx;
  const { data: subjects } = await client.from('rph_documents').select('subject_id, subjects(name)').limit(1000);
  const subjOpts = [...new Map((subjects ?? []).map((r) => [r.subject_id, r.subjects?.name ?? ''])).entries()];

  const q = h('input', { type: 'search', id: 'rph-q', placeholder: 'Cari tajuk…', maxlength: 100 });
  const subj = h('select', { id: 'rph-subj' }, h('option', { value: '' }, 'Semua subjek'), subjOpts.map(([id, name]) => h('option', { value: id }, name)));
  const status = h('select', { id: 'rph-status' }, h('option', { value: '' }, 'Semua status'),
    Object.entries(STATUS_DOKUMEN).map(([k, v]) => h('option', { value: k }, v)));
  const from = h('input', { type: 'date', id: 'rph-from' });
  const to = h('input', { type: 'date', id: 'rph-to' });
  const box = h('div');
  let page = 0;

  const filters = h('form', { class: 'form-inline filters', role: 'search', onsubmit: (e) => { e.preventDefault(); page = 0; load(); } },
    h('div', { class: 'field' }, h('label', { for: 'rph-q' }, 'Carian'), q),
    h('div', { class: 'field' }, h('label', { for: 'rph-subj' }, 'Subjek'), subj),
    h('div', { class: 'field' }, h('label', { for: 'rph-status' }, 'Status'), status),
    h('div', { class: 'field' }, h('label', { for: 'rph-from' }, 'Dari'), from),
    h('div', { class: 'field' }, h('label', { for: 'rph-to' }, 'Hingga'), to),
    h('button', { type: 'submit', class: 'button' }, 'Tapis'),
    h('button', { type: 'button', class: 'button button-secondary', onclick: () => {
      q.value = ''; subj.value = ''; status.value = ''; from.value = ''; to.value = ''; page = 0; load();
    } }, 'Set semula'));

  append(main, h('div', { class: 'row' }, h('a', { class: 'button', href: '/app/jana-rph.html' }, '+ Jana RPH baharu')), h('br'),
    h('section', { class: 'panel' }, filters), box);

  async function load() {
    loading(box);
    let query = client.from('rph_documents')
      .select('id, title, lesson_date, start_time, end_time, status, template_type, rpt_id, subjects(name), teacher_classes(name)', { count: 'exact' })
      .order('lesson_date', { ascending: false }).order('start_time', { ascending: true, nullsFirst: true })
      .range(page * PAGE, page * PAGE + PAGE - 1);
    const term = q.value.trim().replace(/[%_,()\\]/g, ' ').trim();
    if (term) query = query.ilike('title', `%${term}%`);
    if (subj.value) query = query.eq('subject_id', subj.value);
    if (status.value) query = query.eq('status', status.value);
    if (from.value) query = query.gte('lesson_date', from.value);
    if (to.value) query = query.lte('lesson_date', to.value);
    const { data, error, count } = await query;
    if (error) return toastError(error);
    const today = toDateOnly(new Date());
    clear(box);
    if (!data.length) {
      append(box, emptyState(page || term || subj.value || status.value || from.value || to.value ? 'Tiada RPH sepadan dengan tapisan.' : 'Anda belum mempunyai RPH.',
        h('a', { class: 'button', href: '/app/jana-rph.html' }, 'Jana RPH')));
      return;
    }
    append(box, h('p', { class: 'small muted' }, `${count} RPH ditemui.`),
      table(['Tarikh', 'Tajuk', 'Subjek / Kelas', 'Status', 'Tindakan'], data.map((r) => h('tr', { class: r.lesson_date === today ? 'row-today' : null },
        h('td', {}, h('strong', {}, fmtDate(r.lesson_date)), h('div', { class: 'small muted' }, fmtDay(r.lesson_date),
          r.start_time ? ` · ${fmtTime(r.start_time)}${r.end_time ? '–' + fmtTime(r.end_time) : ''}` : '')),
        h('td', {}, h('a', { href: `/app/rph-edit.html?id=${r.id}` }, r.title), r.rpt_id ? null : h('div', { class: 'small muted' }, 'Tanpa RPT')),
        h('td', {}, r.subjects?.name ?? '', r.teacher_classes ? h('div', { class: 'small muted' }, r.teacher_classes.name) : null),
        h('td', {}, badge(STATUS_DOKUMEN[r.status], r.status === 'muktamad' ? 'ok' : 'neutral')),
        h('td', { class: 'num' },
          h('a', { class: 'button button-small', href: `/app/rph-edit.html?id=${r.id}` }, 'Buka'), ' ',
          h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => duplicate(r) }, 'Salin'), ' ',
          h('button', { type: 'button', class: 'button button-small button-danger', onclick: () => remove(r) }, 'Padam'))))),
      h('div', { class: 'row' },
        page > 0 ? h('button', { type: 'button', class: 'button button-secondary', onclick: () => { page--; load(); } }, '← Sebelumnya') : null,
        (page + 1) * PAGE < count ? h('button', { type: 'button', class: 'button button-secondary', onclick: () => { page++; load(); } }, 'Seterusnya →') : null));
  }

  async function duplicate(r) {
    const v = await formDialog({ title: 'Salin RPH', intro: 'Salinan dikira dalam kuota RPH anda. Refleksi tidak disalin.',
      fields: [{ name: 'date', label: 'Tarikh mengajar baharu', type: 'date', required: true, value: r.lesson_date }], submitText: 'Salin' });
    if (!v) return;
    const { data, error } = await client.rpc('duplicate_rph', { p_rph_id: r.id, p_lesson_date: v.date });
    if (error) return toastError(error);
    toast('RPH disalin.');
    location.assign(`/app/rph-edit.html?id=${data}`);
  }

  async function remove(r) {
    const ok = await confirmDialog({ title: 'Padam RPH?', danger: true, confirmText: 'Ya, padam',
      message: `RPH "${r.title}" (${fmtDate(r.lesson_date)}) akan dipadam secara kekal bersama aktiviti, bahan dan refleksinya. Tindakan ini tidak boleh dibatalkan.` });
    if (!ok) return;
    const { error } = await client.from('rph_documents').delete().eq('id', r.id);
    if (error) return toastError(error);
    toast('RPH dipadam.');
    load();
  }

  load();
})();
