// Jana RPT — wizard berasaskan peraturan (tiada AI). Hanya kandungan kurikulum yang DISAHKAN digunakan.
import { h, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { field, toast, toastError, busy, badge, emptyState } from '../core/ui.js';
import { KATEGORI, LABEL_BELUM_DISAHKAN, fmtDate } from '../core/format.js';

(async () => {
  const { ctx, main } = await mountPage({ active: 'jana-rpt', title: 'Jana RPT' });
  const { client } = ctx;
  const state = { category: null, year: null, pathway: null, subject: null };
  const box = h('div');
  append(main,
    h('p', { class: 'muted' }, 'RPT disusun secara automatik daripada kandungan dokumen kurikulum rasmi (DK atau DSKP) yang telah disahkan, mengikut minggu persekolahan dalam kalendar akademik. Anda boleh mengedit catatan setiap minggu selepas dijana.'),
    box);

  const [{ data: subjects, error }, { data: pathways }, { data: calendars }, { data: classes }] = await Promise.all([
    client.from('subjects').select('id, name, education_category, year_level, pathway_id, status, official_code').order('sort_order').order('name'),
    client.from('curriculum_pathways').select('id, name, description, education_category').order('sort_order'),
    client.from('academic_calendars').select('id, name, academic_year, state_group').eq('status', 'diterbitkan').order('academic_year', { ascending: false }),
    client.from('teacher_classes').select('id, name, education_category, year_level, pathway_id').order('name'),
  ]);
  if (error) return toastError(error);

  const steps = () => h('ol', { class: 'steps' },
    ['Kategori', 'Tahun & laluan', 'Subjek', 'Kalendar & butiran'].map((s, i) =>
      h('li', { 'aria-current': i === currentStep() ? 'step' : null }, `${i + 1}. ${s}`)));
  const currentStep = () => !state.category ? 0 : !state.year ? 1 : !state.subject ? 2 : 3;
  const back = (fn) => h('button', { type: 'button', class: 'button button-secondary', onclick: () => { fn(); render(); } }, '← Kembali');

  function choice(label, desc, onClick, { pressed = false, disabled = false, extra = null } = {}) {
    return h('button', { type: 'button', class: 'choice', 'aria-pressed': String(pressed), disabled, onclick: onClick },
      h('strong', {}, label), desc ? h('span', { class: 'muted small' }, desc) : null, extra);
  }

  function render() {
    fill(box, steps());
    const step = currentStep();
    if (step === 0) {
      append(box, h('section', { class: 'panel' }, h('h2', {}, 'Pilih kategori pendidikan'),
        h('div', { class: 'choice-list' },
          choice('Kelas Perdana', 'Sekolah Kebangsaan — Tahun 1', () => { state.category = 'perdana'; state.year = 1; render(); }),
          choice('PPKI', 'Program Pendidikan Khas Integrasi di SK', () => { state.category = 'ppki'; render(); }))));
    } else if (step === 1) {
      const pws = pathways.filter((p) => p.education_category === 'ppki');
      const yearSel = h('select', { id: 'pk-year' }, [1, 2, 3, 4, 5, 6].map((y) => h('option', { value: y }, `Tahun ${y}`)));
      const pwSel = h('select', { id: 'pk-pathway' },
        h('option', { value: '' }, '— Semua / tiada laluan khusus —'), pws.map((p) => h('option', { value: p.id }, p.name)));
      append(box, h('section', { class: 'panel' }, h('h2', {}, 'PPKI: tahun dan laluan kurikulum'),
        h('div', { class: 'alert alert-info' },
          'Pilih laluan kurikulum mengikut penempatan rasmi murid dan panduan KPM. Sistem tidak menentukan laluan berdasarkan kategori ketidakupayaan.'),
        h('div', { class: 'field' }, h('label', { for: 'pk-year' }, 'Tahun persekolahan'), yearSel),
        h('div', { class: 'field' }, h('label', { for: 'pk-pathway' }, 'Laluan kurikulum'), pwSel,
          pws.length ? null : h('small', { class: 'help' }, 'Tiada laluan PPKI yang disahkan lagi.')),
        h('div', { class: 'actions' }, back(() => { state.category = null; }),
          h('button', { type: 'button', class: 'button', onclick: () => {
            state.year = Number(yearSel.value);
            state.pathway = pwSel.value || null;
            render();
          } }, 'Seterusnya →'))));
    } else if (step === 2) {
      const list = subjects.filter((s) => s.education_category === state.category && s.year_level === state.year
        && (state.category !== 'ppki' || !state.pathway || s.pathway_id === state.pathway || s.pathway_id === null));
      const items = list.map((s) => {
        const ready = s.status === 'disahkan';
        return choice(s.name, ready ? 'Dokumen kurikulum disahkan' : LABEL_BELUM_DISAHKAN, async (e) => {
          const btn = e.currentTarget;
          const { data: ok, error: err } = await client.rpc('subject_generation_ready', { p_subject: s.id });
          if (err) return toastError(err);
          if (!ok) {
            btn.disabled = true;
            return toast(LABEL_BELUM_DISAHKAN, 'error');
          }
          state.subject = s;
          render();
        }, { disabled: !ready, extra: h('span', {}, ready ? badge('Sedia', 'ok') : badge('Belum disahkan', 'warn')) });
      });
      append(box, h('section', { class: 'panel' },
        h('h2', {}, `Pilih subjek — ${KATEGORI[state.category]} Tahun ${state.year}`),
        items.length ? h('div', { class: 'choice-list' }, items) : emptyState('Tiada subjek disenaraikan lagi untuk pilihan ini.'),
        h('div', { class: 'actions' }, back(() => { if (state.category === 'perdana') { state.category = null; } state.year = null; state.pathway = null; }))));
    } else {
      renderDetails();
    }
  }

  function renderDetails() {
    const s = state.subject;
    const eventsBox = h('div');
    const events = [];
    const addEvent = () => {
      const row = { name: h('input', { type: 'text', maxlength: 150, placeholder: 'cth. Hari Sukan', 'aria-label': 'Nama acara' }),
        start: h('input', { type: 'date', 'aria-label': 'Tarikh mula' }), end: h('input', { type: 'date', 'aria-label': 'Tarikh tamat' }) };
      events.push(row);
      const el = h('div', { class: 'form-inline' }, row.name, row.start, row.end,
        h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => { events.splice(events.indexOf(row), 1); el.remove(); } }, 'Buang'));
      append(eventsBox, el);
    };
    const classOpts = classes.filter((c) => c.education_category === s.education_category && c.year_level === s.year_level);
    const form = h('form', { class: 'form', onsubmit: (e) => submit(e, events) },
      field({ name: 'title', label: 'Tajuk RPT', required: true, maxlength: 200,
        value: `RPT ${s.name} ${KATEGORI[s.education_category]} Tahun ${s.year_level}` }),
      calendars.length
        ? field({ name: 'calendar', label: 'Kalendar akademik', required: true,
          options: calendars.map((c) => ({ value: c.id, label: `${c.name} (${c.academic_year} · ${c.state_group})` })) })
        : h('div', { class: 'alert alert-warn' }, 'Tiada kalendar akademik yang diterbitkan lagi. Penjanaan belum boleh dibuat.'),
      field({ name: 'class', label: 'Kelas (pilihan)', options: [{ value: '', label: '— Tiada —' },
        ...classOpts.map((c) => ({ value: c.id, label: c.name }))] }),
      h('fieldset', {}, h('legend', {}, 'Acara sekolah (pilihan)'),
        h('p', { class: 'small muted' }, 'Minggu yang diliputi sepenuhnya oleh acara akan ditanda "Acara sekolah" dan tidak diisi kandungan.'),
        eventsBox,
        h('button', { type: 'button', class: 'button button-small button-secondary', onclick: addEvent }, '+ Tambah acara')),
      h('div', { class: 'actions' }, back(() => { state.subject = null; }),
        h('button', { type: 'submit', class: 'button', disabled: !calendars.length }, 'Jana RPT')));
    append(box, h('section', { class: 'panel' },
      h('h2', {}, `${s.name} — ${KATEGORI[s.education_category]} Tahun ${s.year_level}`), form));
  }

  async function submit(e, events) {
    e.preventDefault();
    const form = e.currentTarget;
    if (!form.reportValidity()) return;
    const teacherEvents = [];
    for (const r of events) {
      const name = r.name.value.trim();
      if (!name && !r.start.value && !r.end.value) continue;
      if (name.length < 2 || !r.start.value || !r.end.value || r.end.value < r.start.value) {
        return toast('Lengkapkan setiap acara: nama (2+ aksara), tarikh mula dan tarikh tamat yang sah.', 'error');
      }
      teacherEvents.push({ name, start_date: r.start.value, end_date: r.end.value, affects_teaching: true });
    }
    const btn = form.querySelector('button[type=submit]');
    await busy(btn, async () => {
      const { data, error: err } = await client.rpc('generate_rpt', {
        p_title: form.elements.title.value.trim(),
        p_subject_id: state.subject.id,
        p_calendar_id: form.elements.calendar.value,
        p_class_id: form.elements.class.value || null,
        p_teacher_events: teacherEvents,
      });
      if (err) return toastError(err);
      toast(`RPT dijana (${fmtDate(new Date())}).`);
      location.assign(`/app/rpt-edit.html?id=${data}&baru=1`);
    });
  }

  render();
})();
