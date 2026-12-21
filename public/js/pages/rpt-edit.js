// Editor RPT: maklumat, susunan mingguan (kandungan rasmi = baca sahaja), catatan guru, eksport.
import { h, clear, uuidParam, param, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { field, toast, toastError, confirmDialog, formDialog, busy, badge, emptyState, loading } from '../core/ui.js';
import { fmtDate, fmtDateShort, KATEGORI, JENIS_MINGGU } from '../core/format.js';
import { loadRpt, sourceNote } from '../core/data.js';
import { downloadRptDocx, downloadRptXlsx } from '../export/rpt-export.js';
import { officialItem } from '../core/widgets.js';

(async () => {
  const id = uuidParam('id');
  const { ctx, main } = await mountPage({ active: 'rpt', title: 'RPT' });
  const { client } = ctx;
  if (!id) return append(main, emptyState('RPT tidak dijumpai.'));
  loading(main);

  let data;
  try {
    data = await loadRpt(client, id);
  } catch (e) {
    return toastError(e);
  }
  clear(main);
  if (!data) {
    return append(main, h('h1', {}, 'RPT'), emptyState('RPT tidak dijumpai atau anda tiada akses.',
      h('a', { class: 'button', href: '/app/rpt.html' }, 'Ke RPT Saya')));
  }
  const { doc, weeks, events } = data;
  document.title = `${doc.title} — RPT & RPH Generator 2027`;
  const dirty = new Map(); // weekId → notes

  const { data: classes } = await client.from('teacher_classes').select('id, name')
    .eq('education_category', doc.education_category).eq('year_level', doc.year_level).order('name');

  append(main,
    h('p', {}, h('a', { href: '/app/rpt.html' }, '← RPT Saya')),
    param('baru') ? h('div', { class: 'alert alert-ok', role: 'status' }, 'RPT berjaya dijana. Semak setiap minggu dan tambah catatan anda.') : null,
    h('h1', {}, doc.title),
    h('p', { class: 'muted' }, `${doc.subjects?.name ?? ''} · ${KATEGORI[doc.education_category]} Tahun ${doc.year_level}`,
      doc.curriculum_pathways ? ` · Laluan: ${doc.curriculum_pathways.name}` : '',
      ` · ${doc.academic_calendars?.name ?? ''}`),
    h('div', { class: 'row' },
      h('a', { class: 'button button-secondary', href: `/app/cetak.html?jenis=rpt&id=${doc.id}` }, 'PDF / Cetak'),
      h('button', { type: 'button', class: 'button button-secondary', onclick: async (e) => {
        await busy(e.currentTarget, async () => { try { downloadRptDocx(await loadRpt(client, id), ctx.profile); } catch (err) { toastError(err); } });
      } }, 'Muat turun Word'),
      h('button', { type: 'button', class: 'button button-secondary', onclick: async (e) => {
        await busy(e.currentTarget, async () => { try { downloadRptXlsx(await loadRpt(client, id), ctx.profile); } catch (err) { toastError(err); } });
      } }, 'Muat turun Excel'),
      h('button', { type: 'button', class: 'button button-secondary', onclick: duplicate }, 'Salin'),
      h('button', { type: 'button', class: 'button button-danger', onclick: remove }, 'Padam')));

  // Maklumat
  const infoForm = h('form', { class: 'form-inline', onsubmit: async (e) => {
    e.preventDefault();
    const f = e.currentTarget;
    if (!f.reportValidity()) return;
    await busy(f.querySelector('button'), async () => {
      const { error } = await client.from('rpt_documents').update({
        title: f.elements.title.value.trim(), status: f.elements.status.value, class_id: f.elements.class_id.value || null,
      }).eq('id', doc.id);
      if (error) return toastError(error);
      toast('Maklumat RPT disimpan.');
    });
  } },
  field({ name: 'title', label: 'Tajuk', required: true, maxlength: 200, value: doc.title }),
  field({ name: 'class_id', label: 'Kelas', value: doc.class_id ?? '',
    options: [{ value: '', label: '— Tiada —' }, ...(classes ?? []).map((c) => ({ value: c.id, label: c.name }))] }),
  field({ name: 'status', label: 'Status', value: doc.status, options: [{ value: 'draf', label: 'Draf' }, { value: 'muktamad', label: 'Muktamad' }] }),
  h('button', { type: 'submit', class: 'button' }, 'Simpan maklumat'));
  append(main, h('section', { class: 'panel' }, h('h2', {}, 'Maklumat RPT'), infoForm,
    h('p', { class: 'small muted' }, sourceNote(doc.curriculum_documents))));

  if (events.length) {
    append(main, h('section', { class: 'panel' }, h('h2', {}, 'Acara sekolah'),
      h('ul', {}, events.map((ev) => h('li', {}, `${ev.name}: ${fmtDate(ev.start_date)} – ${fmtDate(ev.end_date)}`)))));
  }

  // Minggu
  const saveBtn = h('button', { type: 'button', class: 'button', onclick: saveNotes }, 'Simpan catatan');
  const rows = weeks.map((w) => {
    const notes = h('textarea', { rows: 3, maxlength: 3000, 'aria-label': `Catatan guru minggu ${w.week_no}`,
      oninput: (e) => dirty.set(w.id, e.currentTarget.value) });
    notes.value = w.teacher_notes;
    const isSchool = w.week_type === 'persekolahan';
    return h('tr', { class: `week-${w.week_type}` },
      h('td', {}, h('strong', {}, `M${w.week_no}`), h('div', { class: 'small' }, `${fmtDateShort(w.start_date)} – ${fmtDateShort(w.end_date)}`)),
      h('td', {},
        !isSchool ? h('div', {}, badge(JENIS_MINGGU[w.week_type], w.week_type === 'cuti' ? 'warn' : 'info'), w.week_label ? ` ${w.week_label}` : '') : null,
        w.curriculum_units ? h('div', {}, h('strong', {}, [w.curriculum_units.official_code, w.curriculum_units.title].filter(Boolean).join(' '))) : null,
        w.rpt_week_items.map(officialItem),
        isSchool && !w.rpt_week_items.length ? h('span', { class: 'muted small' }, 'Tiada kandungan baharu (pengukuhan / ulang kaji).') : null),
      h('td', {}, notes),
      h('td', {}, isSchool ? h('a', { class: 'button button-small button-secondary', href: `/app/jana-rph.html?minggu=${w.id}` }, 'Jana RPH') : null));
  });
  append(main, h('section', { class: 'panel' },
    h('div', { class: 'row row-between' }, h('h2', {}, 'Rancangan mingguan'), saveBtn),
    h('p', { class: 'small muted' }, 'Kandungan berlatar biru ialah teks rasmi daripada Dokumen Kurikulum dan tidak boleh diubah. Tulis catatan anda di lajur "Catatan guru".'),
    h('div', { class: 'table-wrap' }, h('table', { class: 'table' },
      h('thead', {}, h('tr', {}, ['Minggu', 'Kandungan kurikulum (rasmi)', 'Catatan guru', ''].map((x) => h('th', { scope: 'col' }, x)))),
      h('tbody', {}, rows)))));

  window.addEventListener('beforeunload', (e) => { if (dirty.size) { e.preventDefault(); e.returnValue = ''; } });

  async function saveNotes() {
    if (!dirty.size) return toast('Tiada perubahan untuk disimpan.');
    await busy(saveBtn, async () => {
      for (const [wid, notes] of [...dirty]) {
        const { error } = await client.from('rpt_weekly_plans').update({ teacher_notes: notes }).eq('id', wid);
        if (error) return toastError(error);
        dirty.delete(wid);
      }
      await client.from('rpt_documents').update({ title: doc.title }).eq('id', doc.id); // kemas kini updated_at
      toast('Catatan disimpan.');
    });
  }

  async function duplicate() {
    const v = await formDialog({ title: 'Salin RPT', intro: 'Salinan dikira dalam kuota RPT anda.',
      fields: [{ name: 'title', label: 'Tajuk salinan', required: true, maxlength: 200, value: `${doc.title} (salinan)`.slice(0, 200) }],
      submitText: 'Salin' });
    if (!v) return;
    const { data: newId, error } = await client.rpc('duplicate_rpt', { p_rpt_id: doc.id, p_title: v.title });
    if (error) return toastError(error);
    location.assign(`/app/rpt-edit.html?id=${newId}`);
  }

  async function remove() {
    if (!await confirmDialog({ title: 'Padam RPT?', danger: true, confirmText: 'Ya, padam',
      message: `RPT "${doc.title}" akan dipadam secara kekal. RPH yang dipautkan akan kekal tanpa pautan. Tindakan ini tidak boleh dibatalkan.` })) return;
    const { error } = await client.from('rpt_documents').delete().eq('id', doc.id);
    if (error) return toastError(error);
    dirty.clear();
    location.assign('/app/rpt.html');
  }
})();
