// Admin — kalendar akademik (takwim persekolahan). Tarikh MESTI diambil daripada takwim rasmi KPM yang disahkan.
import { h, param, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, formDialog, confirmDialog, table, emptyState, loading } from '../core/ui.js';
import { fmtDate, fmtDateShort, fmtDay, parseDateOnly, toDateOnly } from '../core/format.js';
import { statusBadge, reviewDialog, lastReview, reviewLabel } from '../core/admin-tools.js';

const JENIS_ACARA = { cuti_umum: 'Cuti umum', cuti_penggal: 'Cuti penggal', cuti_perayaan: 'Cuti perayaan', peperiksaan: 'Peperiksaan / pentaksiran', lain: 'Lain-lain' };

(async () => {
  const { ctx, main } = await mountPage({ active: 'kalendar', title: 'Kalendar Akademik', area: 'admin', adminRoles: ['super_admin', 'curriculum_admin'] });
  const { client } = ctx;
  const box = h('div');
  append(main, h('div', { class: 'alert alert-warn' }, 'Masukkan tarikh minggu persekolahan, cuti dan peperiksaan TEPAT seperti dalam takwim rasmi KPM. Kalendar hanya boleh diterbitkan selepas merujuk takwim yang disahkan dan lulus semakan.'), box);
  let current = param('id');

  async function show() {
    loading(box);
    const [{ data: cals, error }, { data: docs }] = await Promise.all([
      client.from('academic_calendars').select('id, academic_year, state_group, name, status, source_document_id, curriculum_documents(title)').order('academic_year', { ascending: false }).order('state_group'),
      client.from('curriculum_documents').select('id, title, document_type').eq('status', 'disahkan').order('title')]);
    if (error) return toastError(error);
    const withRev = await Promise.all(cals.map(async (c) => ({ ...c, review: await lastReview(client, 'calendar', c.id) })));
    fill(box, h('section', { class: 'panel' }, h('h2', {}, 'Kalendar'),
      withRev.length ? table(['Kalendar', 'Takwim rujukan', 'Status', 'Tindakan'], withRev.map((c) => h('tr', { class: c.id === current ? 'row-today' : null },
        h('td', {}, h('strong', {}, c.name), h('div', { class: 'small muted' }, `${c.academic_year} · ${c.state_group}`)),
        h('td', { class: 'small' }, c.curriculum_documents?.title ?? '—'),
        h('td', {}, statusBadge(c.status), h('div', {}, reviewLabel(c.review))),
        h('td', {}, h('div', { class: 'row' },
          h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => { current = c.id; history.replaceState(null, '', `?id=${c.id}`); show(); } }, 'Buka'),
          c.status === 'draf' ? h('button', { type: 'button', class: 'button button-small button-secondary',
            onclick: async () => { if (await reviewDialog(client, 'calendar', c.id, c.name)) show(); } }, 'Rekod semakan') : null,
          c.status === 'draf' ? h('button', { type: 'button', class: 'button button-small', onclick: () => setStatus(c, 'diterbitkan') }, 'Terbitkan') : null,
          c.status === 'diterbitkan' ? h('button', { type: 'button', class: 'button button-small button-danger', onclick: () => setStatus(c, 'ditarik') }, 'Tarik') : null)))))
        : emptyState('Belum ada kalendar.'),
      h('button', { type: 'button', class: 'button', onclick: () => addCalendar(docs) }, '+ Tambah kalendar')));
    const cal = withRev.find((c) => c.id === current);
    if (cal) await showCalendar(cal);
  }

  async function setStatus(c, status) {
    if (status === 'ditarik' && !await confirmDialog({ title: 'Tarik kalendar?', danger: true, confirmText: 'Tarik',
      message: 'Guru tidak boleh menjana RPT baharu dengan kalendar ini. RPT sedia ada tidak berubah.' })) return;
    const { error } = await client.from('academic_calendars').update({ status }).eq('id', c.id);
    if (error) return toastError(error);
    toast('Status kalendar dikemas kini.');
    show();
  }

  async function addCalendar(docs) {
    const v = await formDialog({ title: 'Tambah kalendar', fields: [
      { name: 'academic_year', label: 'Tahun akademik', type: 'number', min: 2026, max: 2100, value: 2027, required: true },
      { name: 'state_group', label: 'Kumpulan negeri (seperti dalam takwim, cth. Kumpulan A / Kumpulan B)', required: true, maxlength: 80 },
      { name: 'name', label: 'Nama kalendar', required: true, maxlength: 150 },
      { name: 'source_document_id', label: 'Takwim rujukan (dokumen disahkan)', options: [{ value: '', label: '— Belum ada —' }, ...(docs ?? []).map((d) => ({ value: d.id, label: d.title }))] }] });
    if (!v) return;
    const { data, error } = await client.from('academic_calendars').insert({ ...v, academic_year: Number(v.academic_year), source_document_id: v.source_document_id || null })
      .select('id').single();
    if (error) return toastError(error);
    current = data.id;
    toast('Kalendar dicipta (draf). Tambah minggu dan acara.');
    show();
  }

  async function showCalendar(cal) {
    const [{ data: weeks, error }, { data: events }] = await Promise.all([
      client.from('calendar_weeks').select('id, week_no, start_date, end_date, is_school_week, label').eq('calendar_id', cal.id).order('week_no'),
      client.from('calendar_events').select('id, event_type, name, start_date, end_date').eq('calendar_id', cal.id).order('start_date')]);
    if (error) return toastError(error);
    const editable = cal.status === 'draf';
    append(box, 
      h('section', { class: 'panel' }, h('h2', {}, `Minggu — ${cal.name}`),
        editable ? h('div', { class: 'row' },
          h('button', { type: 'button', class: 'button button-secondary', onclick: () => generateWeeks(cal, weeks) }, 'Jana minggu berturutan'),
          h('button', { type: 'button', class: 'button button-secondary', onclick: () => editWeek(cal, null, weeks) }, '+ Tambah satu minggu')) : null,
        weeks.length ? table(['Minggu', 'Tarikh', 'Persekolahan', 'Label', ''], weeks.map((w) => h('tr', {},
          h('td', {}, `M${w.week_no}`),
          h('td', {}, `${fmtDay(w.start_date)} ${fmtDateShort(w.start_date)} – ${fmtDay(w.end_date)} ${fmtDateShort(w.end_date)}`),
          h('td', {}, w.is_school_week ? 'Ya' : 'Tidak'),
          h('td', { class: 'small' }, w.label),
          h('td', {}, editable ? h('div', { class: 'row' },
            h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => editWeek(cal, w, weeks) }, 'Edit'),
            h('button', { type: 'button', class: 'button button-small button-danger', onclick: async () => {
              const { error: e } = await client.from('calendar_weeks').delete().eq('id', w.id);
              if (e) return toastError(e);
              show();
            } }, 'Buang')) : null))))
          : emptyState('Belum ada minggu.')),
      h('section', { class: 'panel' }, h('h2', {}, 'Cuti, peperiksaan & acara'),
        h('p', { class: 'small muted' }, 'Minggu yang diliputi sepenuhnya oleh cuti ditanda "Cuti" dalam RPT; minggu peperiksaan ditanda "Peperiksaan".'),
        events.length ? table(['Jenis', 'Nama', 'Tarikh', ''], events.map((e) => h('tr', {},
          h('td', {}, JENIS_ACARA[e.event_type]), h('td', {}, e.name), h('td', {}, `${fmtDate(e.start_date)} – ${fmtDate(e.end_date)}`),
          h('td', {}, editable ? h('button', { type: 'button', class: 'button button-small button-danger', onclick: async () => {
            const { error: err } = await client.from('calendar_events').delete().eq('id', e.id);
            if (err) return toastError(err);
            show();
          } }, 'Buang') : null))))
          : emptyState('Belum ada acara.'),
        editable ? h('button', { type: 'button', class: 'button button-secondary', onclick: () => addEvent(cal) }, '+ Tambah cuti / acara') : null),
      editable ? null : h('p', { class: 'small muted' }, 'Kalendar yang diterbitkan/ditarik tidak boleh diubah. Cipta kalendar baharu jika takwim berubah.'));
  }

  async function generateWeeks(cal, weeks) {
    const v = await formDialog({ title: 'Jana minggu berturutan', intro: 'Mencipta minggu 7 hari berturutan bermula tarikh hari pertama persekolahan dalam takwim. Tandakan minggu cuti melalui "Edit" atau tambah acara cuti.',
      fields: [
        { name: 'start', label: 'Hari pertama minggu 1 (ikut takwim)', type: 'date', required: true },
        { name: 'days', label: 'Hari persekolahan seminggu', type: 'number', min: 1, max: 7, value: 5, required: true },
        { name: 'count', label: 'Bilangan minggu', type: 'number', min: 1, max: 60, value: 42, required: true }] });
    if (!v) return;
    const start = parseDateOnly(v.start);
    const n = Number(v.count);
    const days = Number(v.days);
    if (!start || n < 1 || n > 60 || days < 1 || days > 7) return toast('Nilai tidak sah.', 'error');
    if (weeks.length && !await confirmDialog({ title: 'Ganti minggu sedia ada?', danger: true, confirmText: 'Ganti',
      message: `${weeks.length} minggu sedia ada akan dibuang dan diganti.` })) return;
    if (weeks.length) {
      const { error } = await client.from('calendar_weeks').delete().eq('calendar_id', cal.id);
      if (error) return toastError(error);
    }
    const rows = [];
    for (let i = 0; i < n; i++) {
      const s = new Date(start.getTime());
      s.setDate(s.getDate() + i * 7);
      const e = new Date(s.getTime());
      e.setDate(e.getDate() + days - 1);
      rows.push({ calendar_id: cal.id, week_no: i + 1, start_date: toDateOnly(s), end_date: toDateOnly(e), is_school_week: true, label: '' });
    }
    const { error } = await client.from('calendar_weeks').insert(rows);
    if (error) return toastError(error);
    toast(`${n} minggu dicipta.`);
    show();
  }

  async function editWeek(cal, w, weeks) {
    const v = await formDialog({ title: w ? `Edit minggu ${w.week_no}` : 'Tambah minggu', fields: [
      { name: 'week_no', label: 'No. minggu', type: 'number', min: 1, max: 60, required: true, value: w?.week_no ?? (weeks.at(-1)?.week_no ?? 0) + 1 },
      { name: 'start_date', label: 'Tarikh mula', type: 'date', required: true, value: w?.start_date ?? '' },
      { name: 'end_date', label: 'Tarikh tamat (maksimum 7 hari selepas mula)', type: 'date', required: true, value: w?.end_date ?? '' },
      { name: 'is_school_week', label: 'Minggu persekolahan', type: 'checkbox', value: w ? w.is_school_week : true },
      { name: 'label', label: 'Label (cth. Cuti Penggal 1)', maxlength: 120, value: w?.label ?? '' }] });
    if (!v) return;
    const row = { week_no: Number(v.week_no), start_date: v.start_date, end_date: v.end_date, is_school_week: v.is_school_week, label: v.label };
    if (row.end_date < row.start_date) return toast('Tarikh tamat mesti selepas tarikh mula.', 'error');
    const { error } = w ? await client.from('calendar_weeks').update(row).eq('id', w.id)
      : await client.from('calendar_weeks').insert({ ...row, calendar_id: cal.id });
    if (error) return toastError(error);
    show();
  }

  async function addEvent(cal) {
    const v = await formDialog({ title: 'Tambah cuti / acara', fields: [
      { name: 'event_type', label: 'Jenis', required: true, options: Object.entries(JENIS_ACARA).map(([value, label]) => ({ value, label })) },
      { name: 'name', label: 'Nama (seperti dalam takwim)', required: true, maxlength: 150 },
      { name: 'start_date', label: 'Tarikh mula', type: 'date', required: true },
      { name: 'end_date', label: 'Tarikh tamat', type: 'date', required: true }] });
    if (!v) return;
    if (v.end_date < v.start_date) return toast('Tarikh tamat mesti selepas tarikh mula.', 'error');
    const { error } = await client.from('calendar_events').insert({ ...v, calendar_id: cal.id });
    if (error) return toastError(error);
    show();
  }

  show();
})();
