// Jana RPH — (A) daripada minggu RPT sedia ada (kandungan rasmi dipautkan automatik), atau
// (B) RPH manual tanpa RPT (guru menulis sendiri; tiada kandungan rasmi direka).
import { h, uuidParam, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { field, toast, toastError, busy, emptyState } from '../core/ui.js';
import { KATEGORI, JENIS_MINGGU, fmtDateShort, toDateOnly, parseDateOnly } from '../core/format.js';
import { officialItem } from '../core/widgets.js';

(async () => {
  const { ctx, main } = await mountPage({ active: 'jana-rph', title: 'Jana RPH' });
  const { client } = ctx;
  const presetWeek = uuidParam('minggu');
  const box = h('div');
  append(main,
    h('p', { class: 'muted' }, 'RPH dipautkan kepada minggu dalam RPT anda. Kandungan kurikulum rasmi minggu itu disalin secara automatik (baca sahaja). Objektif, aktiviti, bahan dan refleksi ditulis oleh anda.'),
    box);

  const [{ data: rpts, error }, { data: classes }, { data: subjects }] = await Promise.all([
    client.from('rpt_documents').select('id, title, academic_year, education_category, year_level, class_id, subject_id, subjects(name)')
      .order('updated_at', { ascending: false }),
    client.from('teacher_classes').select('id, name, education_category, year_level').order('name'),
    client.from('subjects').select('id, name, education_category, year_level, status').in('status', ['belum_disahkan', 'disahkan']).order('sort_order').order('name'),
  ]);
  if (error) return toastError(error);

  let mode = 'rpt';
  let presetRpt = null;
  if (presetWeek) {
    const { data: w } = await client.from('rpt_weekly_plans').select('rpt_id').eq('id', presetWeek).maybeSingle();
    presetRpt = w?.rpt_id ?? null;
  }

  function render() {
    fill(box,
      h('div', { class: 'row', role: 'tablist' },
        h('button', { type: 'button', role: 'tab', class: mode === 'rpt' ? 'button' : 'button button-secondary', 'aria-selected': String(mode === 'rpt'),
          onclick: () => { mode = 'rpt'; render(); } }, 'Daripada RPT saya'),
        h('button', { type: 'button', role: 'tab', class: mode === 'manual' ? 'button' : 'button button-secondary', 'aria-selected': String(mode === 'manual'),
          onclick: () => { mode = 'manual'; render(); } }, 'RPH tanpa RPT')),
      h('br'));
    if (mode === 'rpt') renderFromRpt(); else renderManual();
  }

  function classOptions(cat, year) {
    return [{ value: '', label: '— Ikut RPT / tiada —' },
      ...classes.filter((c) => c.education_category === cat && c.year_level === year).map((c) => ({ value: c.id, label: c.name }))];
  }

  function renderFromRpt() {
    if (!rpts.length) {
      append(box, emptyState('Anda belum mempunyai RPT. Jana RPT dahulu, atau pilih "RPH tanpa RPT".',
        h('a', { class: 'button', href: '/app/jana-rpt.html' }, 'Jana RPT')));
      return;
    }
    const rptSel = h('select', { id: 'rph-rpt', name: 'rpt' }, rpts.map((r) =>
      h('option', { value: r.id, selected: r.id === presetRpt }, `${r.title} (${r.subjects?.name ?? ''})`)));
    const weekBox = h('div');
    const form = h('form', { class: 'form', onsubmit: submit },
      h('div', { class: 'field' }, h('label', { for: 'rph-rpt' }, 'RPT'), rptSel),
      weekBox);
    append(box, h('section', { class: 'panel' }, h('h2', {}, 'Pilih RPT dan minggu'), form));
    rptSel.addEventListener('change', () => loadWeeks(rptSel.value, weekBox, null));
    loadWeeks(rptSel.value, weekBox, presetWeek);
  }

  async function loadWeeks(rptId, weekBox, selectWeek) {
    fill(weekBox, h('p', { class: 'loading' }, 'Memuatkan minggu…'));
    const rpt = rpts.find((r) => r.id === rptId);
    const { data: weeks, error: err } = await client.from('rpt_weekly_plans')
      .select('id, week_no, start_date, end_date, week_type, week_label, rpt_week_items(id, snapshot_code, snapshot_text, snapshot_type, snapshot_page_ref, sort_order)')
      .eq('rpt_id', rptId).order('week_no');
    if (err) return toastError(err);
    const today = toDateOnly(new Date());
    const current = weeks.find((w) => w.start_date <= today && w.end_date >= today);
    const chosen = weeks.find((w) => w.id === selectWeek) ?? current ?? weeks.find((w) => w.week_type === 'persekolahan') ?? weeks[0];
    const weekSel = h('select', { id: 'rph-week', name: 'week', required: true }, weeks.map((w) =>
      h('option', { value: w.id, selected: w === chosen },
        `Minggu ${w.week_no} (${fmtDateShort(w.start_date)} – ${fmtDateShort(w.end_date)})${w.week_type !== 'persekolahan' ? ` — ${JENIS_MINGGU[w.week_type]}` : ''}`)));
    const preview = h('div');
    const dateInput = h('input', { id: 'rph-date', name: 'date', type: 'date', required: true });
    const titleInput = h('input', { id: 'rph-title', name: 'title', type: 'text', required: true, maxlength: 200, minlength: 3 });
    const showWeek = () => {
      const w = weeks.find((x) => x.id === weekSel.value);
      dateInput.min = w.start_date;
      dateInput.max = w.end_date;
      if (!dateInput.value || dateInput.value < w.start_date || dateInput.value > w.end_date) {
        dateInput.value = today >= w.start_date && today <= w.end_date ? today : w.start_date;
      }
      titleInput.value = `${rpt.subjects?.name ?? 'RPH'} — Minggu ${w.week_no}`;
      const items = [...w.rpt_week_items].sort((a, b) => a.sort_order - b.sort_order);
      fill(preview, h('h3', {}, 'Kandungan rasmi minggu ini'),
        w.week_type !== 'persekolahan' ? h('div', { class: 'alert alert-warn' }, `Minggu ini ditanda ${JENIS_MINGGU[w.week_type]}${w.week_label ? ` (${w.week_label})` : ''}.`) : null,
        items.length ? h('div', { class: 'stack' }, items.map((it) => officialItem(it))) : h('p', { class: 'muted' }, 'Tiada kandungan rasmi untuk minggu ini.'));
    };
    weekSel.addEventListener('change', showWeek);
    fill(weekBox, 
      h('div', { class: 'field' }, h('label', { for: 'rph-week' }, 'Minggu'), weekSel),
      preview,
      h('div', { class: 'field' }, h('label', { for: 'rph-date' }, 'Tarikh mengajar', h('span', { class: 'req' }, ' *')), dateInput),
      h('div', { class: 'form-inline' },
        h('div', { class: 'field' }, h('label', { for: 'rph-start' }, 'Masa mula'), h('input', { id: 'rph-start', name: 'start', type: 'time' })),
        h('div', { class: 'field' }, h('label', { for: 'rph-end' }, 'Masa tamat'), h('input', { id: 'rph-end', name: 'end', type: 'time' }))),
      field({ name: 'class', label: 'Kelas', options: classOptions(rpt.education_category, rpt.year_level), value: rpt.class_id ?? '' }),
      h('div', { class: 'field' }, h('label', { for: 'rph-title' }, 'Tajuk RPH', h('span', { class: 'req' }, ' *')), titleInput),
      h('div', { class: 'actions' }, h('button', { type: 'submit', class: 'button' }, 'Jana RPH')));
    if (weeks.length) showWeek();
  }

  async function submit(e) {
    e.preventDefault();
    const f = e.currentTarget;
    if (!f.reportValidity()) return;
    const v = Object.fromEntries(new FormData(f).entries());
    if (v.start && v.end && v.end <= v.start) return toast('Masa tamat mesti selepas masa mula.', 'error');
    await busy(f.querySelector('button[type=submit]'), async () => {
      const { data, error: err } = await client.rpc('generate_rph', {
        p_weekly_plan_id: v.week, p_lesson_date: v.date, p_title: v.title.trim(),
        p_class_id: v.class || null, p_start_time: v.start || null, p_end_time: v.end || null,
      });
      if (err) return toastError(err);
      location.assign(`/app/rph-edit.html?id=${data}&baru=1`);
    });
  }

  function renderManual() {
    const subjSel = field({ name: 'subject', label: 'Subjek', required: true,
      options: subjects.map((s) => ({ value: s.id, label: `${s.name} — ${KATEGORI[s.education_category]} Tahun ${s.year_level}` })) });
    const form = h('form', { class: 'form', onsubmit: submitManual },
      h('div', { class: 'alert alert-info' }, 'RPH tanpa RPT tidak mengandungi kandungan kurikulum rasmi secara automatik. Anda boleh memautkan kandungan rasmi yang telah diterbitkan dalam editor RPH.'),
      subjects.length ? subjSel : h('div', { class: 'alert alert-warn' }, 'Tiada subjek disenaraikan lagi.'),
      field({ name: 'date', label: 'Tarikh mengajar', type: 'date', required: true, value: toDateOnly(new Date()) }),
      h('div', { class: 'form-inline' },
        field({ name: 'start', label: 'Masa mula', type: 'time' }),
        field({ name: 'end', label: 'Masa tamat', type: 'time' })),
      field({ name: 'class', label: 'Kelas', options: [{ value: '', label: '— Tiada —' }, ...classes.map((c) => ({ value: c.id, label: c.name }))] }),
      field({ name: 'title', label: 'Tajuk RPH', required: true, maxlength: 200 }),
      h('div', { class: 'actions' }, h('button', { type: 'submit', class: 'button', disabled: !subjects.length }, 'Cipta RPH')));
    append(box, h('section', { class: 'panel' }, h('h2', {}, 'RPH tanpa RPT'), form));
  }

  async function submitManual(e) {
    e.preventDefault();
    const f = e.currentTarget;
    if (!f.reportValidity()) return;
    const v = Object.fromEntries(new FormData(f).entries());
    if (v.title.trim().length < 3) return toast('Tajuk mesti sekurang-kurangnya 3 aksara.', 'error');
    if (v.start && v.end && v.end <= v.start) return toast('Masa tamat mesti selepas masa mula.', 'error');
    if (!parseDateOnly(v.date)) return toast('Tarikh tidak sah.', 'error');
    const subj = subjects.find((s) => s.id === v.subject);
    const cls = classes.find((c) => c.id === v.class);
    if (cls && (cls.education_category !== subj.education_category)) return toast('Kelas tidak sepadan dengan kategori subjek.', 'error');
    await busy(f.querySelector('button[type=submit]'), async () => {
      const { data, error: err } = await client.from('rph_documents').insert({
        subject_id: subj.id, template_type: subj.education_category, lesson_date: v.date, title: v.title.trim(),
        class_id: v.class || null, start_time: v.start || null, end_time: v.end || null,
      }).select('id').single();
      if (err) return toastError(err);
      location.assign(`/app/rph-edit.html?id=${data.id}&baru=1`);
    });
  }

  if (presetWeek && !presetRpt) toast('Minggu RPT tidak dijumpai.', 'error');
  render();
})();
