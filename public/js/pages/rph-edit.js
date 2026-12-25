// Editor RPH. Kandungan rasmi = salinan baca sahaja (boleh dipaut/dibuang, tidak boleh diubah).
// Objektif, kriteria, adaptasi, aktiviti, bahan dan refleksi = tulisan guru (disimpan berasingan).
import { h, uuidParam, param, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { field, toast, toastError, confirmDialog, formDialog, busy, emptyState, loading } from '../core/ui.js';
import { fmtDate, fmtDay, fmtTime, KATEGORI, TAHAP_AKTIVITI, STATUS_DOKUMEN } from '../core/format.js';
import { loadRph, itemTag } from '../core/data.js';
import { officialItem } from '../core/widgets.js';
import { downloadRphDocx } from '../export/rpt-export.js';

(async () => {
  const id = uuidParam('id');
  const { ctx, main } = await mountPage({ active: 'rph', title: 'RPH' });
  const { client } = ctx;
  if (!id) return append(main, emptyState('RPH tidak dijumpai.'));
  loading(main);

  let data;
  try {
    data = await loadRph(client, id);
  } catch (e) {
    return toastError(e);
  }
  if (!data) {
    return fill(main, h('h1', {}, 'RPH'), emptyState('RPH tidak dijumpai atau anda tiada akses.',
      h('a', { class: 'button', href: '/app/rph.html' }, 'Ke RPH Saya')));
  }
  const { data: classes } = await client.from('teacher_classes').select('id, name, education_category').order('name');
  render();

  async function reload() {
    data = await loadRph(client, id);
    render();
  }

  function render() {
    const { doc, links, activities, materials, reflection } = data;
    document.title = `${doc.title} — RPT & RPH Generator 2027`;
    fill(main, 
      h('p', {}, h('a', { href: '/app/rph.html' }, '← RPH Saya')),
      param('baru') ? h('div', { class: 'alert alert-ok', role: 'status' }, 'RPH dicipta. Lengkapkan objektif, aktiviti, bahan dan refleksi.') : null,
      h('h1', {}, doc.title),
      h('p', { class: 'muted' }, `${fmtDay(doc.lesson_date)}, ${fmtDate(doc.lesson_date)}`,
        doc.start_time ? ` · ${fmtTime(doc.start_time)}${doc.end_time ? '–' + fmtTime(doc.end_time) : ''}` : '',
        ` · ${doc.subjects?.name ?? ''} · Templat ${KATEGORI[doc.template_type]}`,
        doc.rpt_documents ? ` · RPT: ${doc.rpt_documents.title}${doc.rpt_weekly_plans ? ` (Minggu ${doc.rpt_weekly_plans.week_no})` : ''}` : ' · Tanpa RPT'),
      h('div', { class: 'row' },
        h('a', { class: 'button button-secondary', href: `/app/cetak.html?jenis=rph&id=${doc.id}` }, 'PDF / Cetak'),
        h('button', { type: 'button', class: 'button button-secondary', onclick: async (e) => {
          await busy(e.currentTarget, async () => { try { downloadRphDocx(await loadRph(client, id), ctx.profile); } catch (err) { toastError(err); } });
        } }, 'Muat turun Word'),
        h('button', { type: 'button', class: 'button button-secondary', onclick: duplicate }, 'Salin'),
        h('button', { type: 'button', class: 'button button-danger', onclick: remove }, 'Padam')),
      infoSection(doc),
      officialSection(doc, links),
      writingSection(doc),
      activitySection(activities),
      materialSection(materials),
      reflectionSection(reflection));
  }

  // ---------------- Maklumat ----------------
  function infoSection(doc) {
    const classOpts = [{ value: '', label: '— Tiada —' },
      ...classes.filter((c) => c.education_category === doc.template_type || c.education_category === doc.subjects?.education_category)
        .map((c) => ({ value: c.id, label: c.name }))];
    const form = h('form', { class: 'form', onsubmit: async (e) => {
      e.preventDefault();
      const f = e.currentTarget;
      if (!f.reportValidity()) return;
      const v = Object.fromEntries(new FormData(f).entries());
      if (v.title.trim().length < 3) return toast('Tajuk mesti sekurang-kurangnya 3 aksara.', 'error');
      if (v.start && v.end && v.end <= v.start) return toast('Masa tamat mesti selepas masa mula.', 'error');
      await busy(f.querySelector('button[type=submit]'), async () => {
        const { error } = await client.from('rph_documents').update({
          title: v.title.trim(), lesson_date: v.date, start_time: v.start || null, end_time: v.end || null,
          class_id: v.class || null, status: v.status, template_type: v.template,
        }).eq('id', doc.id);
        if (error) return toastError(error);
        toast('Maklumat disimpan.');
        await reload();
      });
    } },
    field({ name: 'title', label: 'Tajuk', required: true, maxlength: 200, value: doc.title }),
    h('div', { class: 'form-inline' },
      field({ name: 'date', label: 'Tarikh', type: 'date', required: true, value: doc.lesson_date }),
      field({ name: 'start', label: 'Masa mula', type: 'time', value: doc.start_time?.slice(0, 5) ?? '' }),
      field({ name: 'end', label: 'Masa tamat', type: 'time', value: doc.end_time?.slice(0, 5) ?? '' })),
    h('div', { class: 'form-inline' },
      field({ name: 'class', label: 'Kelas', options: classOpts, value: doc.class_id ?? '' }),
      field({ name: 'template', label: 'Templat', options: Object.entries(KATEGORI).map(([value, label]) => ({ value, label })), value: doc.template_type }),
      field({ name: 'status', label: 'Status', options: Object.entries(STATUS_DOKUMEN).map(([value, label]) => ({ value, label })), value: doc.status })),
    h('div', { class: 'actions' }, h('button', { type: 'submit', class: 'button' }, 'Simpan maklumat')));
    return h('section', { class: 'panel' }, h('h2', {}, 'Maklumat RPH'), form);
  }

  // ---------------- Kandungan rasmi ----------------
  function officialSection(doc, links) {
    const list = links.map((l) => h('div', { class: 'row row-between official-row' }, officialItem(l),
      h('button', { type: 'button', class: 'button button-small button-secondary', 'aria-label': 'Buang pautan kandungan ini', onclick: async () => {
        const { error } = await client.from('rph_curriculum_links').delete().eq('id', l.id);
        if (error) return toastError(error);
        await reload();
      } }, 'Buang')));
    return h('section', { class: 'panel' },
      h('h2', {}, 'Kandungan kurikulum (rasmi)'),
      h('p', { class: 'small muted' }, 'Teks rasmi disalin daripada dokumen kurikulum yang disahkan dan tidak boleh diubah di sini.'),
      list.length ? h('div', { class: 'stack' }, list) : h('p', { class: 'muted' }, 'Tiada kandungan rasmi dipautkan.'),
      h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => addOfficial(doc, links) }, '+ Pautkan kandungan rasmi'));
  }

  async function addOfficial(doc, links) {
    const { data: items, error } = await client.from('curriculum_items')
      .select('id, item_type, official_code, official_text, page_ref, sort_order, curriculum_units!inner(title, official_code, subject_id, sort_order)')
      .eq('status', 'diterbitkan').eq('curriculum_units.subject_id', doc.subject_id).limit(1000);
    if (error) return toastError(error);
    const have = new Set(links.map((l) => l.curriculum_item_id));
    const avail = items.filter((i) => !have.has(i.id))
      .sort((a, b) => a.curriculum_units.sort_order - b.curriculum_units.sort_order || a.sort_order - b.sort_order);
    if (!avail.length) return toast('Tiada kandungan rasmi diterbitkan yang boleh dipautkan untuk subjek ini.', 'error');
    const v = await formDialog({ title: 'Pautkan kandungan rasmi', submitText: 'Pautkan',
      fields: [{ name: 'item', label: 'Kandungan', required: true, options: avail.map((i) => ({ value: i.id,
        label: `${itemTag({ snapshot_type: i.item_type }) ? itemTag({ snapshot_type: i.item_type }) + ': ' : ''}${i.curriculum_units.official_code ?? ''} ${i.curriculum_units.title} — ${i.official_code ? i.official_code + ' ' : ''}${i.official_text}`.slice(0, 180) })) }] });
    if (!v) return;
    const { error: err } = await client.from('rph_curriculum_links').insert({ rph_id: doc.id, curriculum_item_id: v.item,
      sort_order: (links.at(-1)?.sort_order ?? 0) + 1 });
    if (err) return toastError(err);
    await reload();
  }

  // ---------------- Objektif / kriteria / adaptasi ----------------
  function writingSection(doc) {
    const isPpki = doc.template_type === 'ppki';
    const form = h('form', { class: 'form', onsubmit: async (e) => {
      e.preventDefault();
      const f = e.currentTarget;
      await busy(f.querySelector('button[type=submit]'), async () => {
        const patch = { objectives: f.elements.objectives.value.trim(), success_criteria: f.elements.success_criteria.value.trim() };
        if (f.elements.adaptations) patch.adaptations = f.elements.adaptations.value.trim();
        const { error } = await client.from('rph_documents').update(patch).eq('id', doc.id);
        if (error) return toastError(error);
        toast('Disimpan.');
        await reload();
      });
    } },
    field({ name: 'objectives', label: 'Objektif pembelajaran', type: 'textarea', maxlength: 3000, value: doc.objectives,
      help: 'Ditulis oleh guru. Contoh: "Pada akhir pembelajaran, murid dapat …"' }),
    field({ name: 'success_criteria', label: 'Kriteria kejayaan', type: 'textarea', maxlength: 3000, value: doc.success_criteria }),
    isPpki || doc.adaptations ? field({ name: 'adaptations', label: 'Adaptasi / akomodasi (PPKI)', type: 'textarea', maxlength: 3000, value: doc.adaptations,
      help: 'Catatan umum untuk kelas. Jangan masukkan nama atau maklumat peribadi murid.' }) : null,
    h('div', { class: 'actions' }, h('button', { type: 'submit', class: 'button' }, 'Simpan')));
    return h('section', { class: 'panel' }, h('h2', {}, 'Objektif & kriteria kejayaan'), form);
  }

  // ---------------- Aktiviti ----------------
  function activitySection(activities) {
    const stages = Object.keys(TAHAP_AKTIVITI);
    const groups = stages.map((st) => {
      const acts = activities.filter((a) => a.stage === st).sort((a, b) => a.sort_order - b.sort_order);
      return h('div', { class: 'activity' }, h('h3', {}, TAHAP_AKTIVITI[st]),
        acts.length ? acts.map((a) => activityRow(a)) : h('p', { class: 'small muted' }, 'Tiada aktiviti.'),
        h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => addActivity(st, acts) }, `+ Tambah aktiviti`));
    });
    return h('section', { class: 'panel' }, h('h2', {}, 'Aktiviti pengajaran & pembelajaran'), groups);
  }

  function activityRow(a) {
    const desc = h('textarea', { rows: 3, maxlength: 3000, 'aria-label': 'Huraian aktiviti' });
    desc.value = a.description;
    const mins = h('input', { type: 'number', min: 1, max: 300, value: a.duration_minutes ?? '', 'aria-label': 'Masa (minit)', class: 'input-small' });
    return h('div', { class: 'activity-row' }, desc,
      h('div', { class: 'row' },
        h('label', { class: 'small' }, 'Minit ', mins),
        h('button', { type: 'button', class: 'button button-small', onclick: async (e) => {
          const m = mins.value ? Number(mins.value) : null;
          if (m !== null && (!Number.isInteger(m) || m < 1 || m > 300)) return toast('Masa mesti 1–300 minit.', 'error');
          await busy(e.currentTarget, async () => {
            const { error } = await client.from('rph_activities').update({ description: desc.value.trim(), duration_minutes: m }).eq('id', a.id);
            if (error) return toastError(error);
            toast('Aktiviti disimpan.');
          });
        } }, 'Simpan'),
        h('button', { type: 'button', class: 'button button-small button-danger', onclick: async () => {
          if (!await confirmDialog({ title: 'Buang aktiviti?', message: 'Aktiviti ini akan dibuang.', confirmText: 'Buang', danger: true })) return;
          const { error } = await client.from('rph_activities').delete().eq('id', a.id);
          if (error) return toastError(error);
          await reload();
        } }, 'Buang')));
  }

  async function addActivity(stage, acts) {
    const v = await formDialog({ title: `Tambah aktiviti — ${TAHAP_AKTIVITI[stage]}`, submitText: 'Tambah', fields: [
      { name: 'description', label: 'Huraian aktiviti', type: 'textarea', required: true, maxlength: 3000 },
      { name: 'minutes', label: 'Masa (minit, pilihan)', type: 'number', min: 1, max: 300 }] });
    if (!v) return;
    const { error } = await client.from('rph_activities').insert({ rph_id: id, stage, description: v.description,
      duration_minutes: v.minutes ? Number(v.minutes) : null, sort_order: (acts.at(-1)?.sort_order ?? 0) + 1 });
    if (error) return toastError(error);
    await reload();
  }

  // ---------------- Bahan ----------------
  function materialSection(materials) {
    const input = h('input', { type: 'text', maxlength: 500, id: 'bahan-baru', placeholder: 'cth. Kad bergambar, lembaran kerja' });
    return h('section', { class: 'panel' }, h('h2', {}, 'Bahan bantu mengajar'),
      materials.length ? h('ul', { class: 'list-plain' }, materials.map((m) => h('li', { class: 'row row-between' }, h('span', {}, m.description),
        h('button', { type: 'button', class: 'button button-small button-secondary', 'aria-label': `Buang ${m.description}`, onclick: async () => {
          const { error } = await client.from('rph_materials').delete().eq('id', m.id);
          if (error) return toastError(error);
          await reload();
        } }, 'Buang')))) : h('p', { class: 'small muted' }, 'Tiada bahan.'),
      h('form', { class: 'form-inline', onsubmit: async (e) => {
        e.preventDefault();
        const d = input.value.trim();
        if (!d) return;
        const { error } = await client.from('rph_materials').insert({ rph_id: id, description: d, sort_order: (materials.at(-1)?.sort_order ?? 0) + 1 });
        if (error) return toastError(error);
        await reload();
      } }, h('label', { for: 'bahan-baru', class: 'visually-hidden' }, 'Bahan baharu'), input,
      h('button', { type: 'submit', class: 'button button-small' }, '+ Tambah bahan')));
  }

  // ---------------- Refleksi ----------------
  function reflectionSection(r) {
    const form = h('form', { class: 'form', onsubmit: async (e) => {
      e.preventDefault();
      const f = e.currentTarget;
      if (!f.reportValidity()) return;
      const num = (x) => (x === '' ? null : Number(x));
      const row = { rph_id: id, pupils_achieved: num(f.elements.achieved.value), pupils_total: num(f.elements.total.value),
        notes: f.elements.notes.value.trim(), follow_up: f.elements.follow_up.value.trim() };
      if (row.pupils_achieved !== null && row.pupils_total !== null && row.pupils_achieved > row.pupils_total) {
        return toast('Bilangan murid mencapai tidak boleh melebihi jumlah murid.', 'error');
      }
      await busy(f.querySelector('button[type=submit]'), async () => {
        const { error } = await client.from('rph_reflections').upsert(row, { onConflict: 'rph_id' });
        if (error) return toastError(error);
        toast('Refleksi disimpan.');
        await reload();
      });
    } },
    h('div', { class: 'form-inline' },
      field({ name: 'achieved', label: 'Murid mencapai objektif', type: 'number', min: 0, max: 100, value: r?.pupils_achieved ?? '' }),
      field({ name: 'total', label: 'Jumlah murid', type: 'number', min: 0, max: 100, value: r?.pupils_total ?? '' })),
    field({ name: 'notes', label: 'Catatan refleksi', type: 'textarea', maxlength: 3000, value: r?.notes ?? '',
      help: 'Jangan masukkan nama atau maklumat peribadi murid.' }),
    field({ name: 'follow_up', label: 'Tindakan susulan', type: 'textarea', maxlength: 3000, value: r?.follow_up ?? '' }),
    h('div', { class: 'actions' }, h('button', { type: 'submit', class: 'button' }, 'Simpan refleksi')));
    return h('section', { class: 'panel' }, h('h2', {}, 'Refleksi'), form);
  }

  async function duplicate() {
    const v = await formDialog({ title: 'Salin RPH', intro: 'Salinan dikira dalam kuota RPH anda. Refleksi tidak disalin.',
      fields: [{ name: 'date', label: 'Tarikh mengajar baharu', type: 'date', required: true, value: data.doc.lesson_date }], submitText: 'Salin' });
    if (!v) return;
    const { data: newId, error } = await client.rpc('duplicate_rph', { p_rph_id: id, p_lesson_date: v.date });
    if (error) return toastError(error);
    toast('RPH disalin.');
    location.assign(`/app/rph-edit.html?id=${newId}`);
  }

  async function remove() {
    const ok = await confirmDialog({ title: 'Padam RPH?', danger: true, confirmText: 'Ya, padam',
      message: `RPH "${data.doc.title}" akan dipadam secara kekal. Tindakan ini tidak boleh dibatalkan.` });
    if (!ok) return;
    const { error } = await client.from('rph_documents').delete().eq('id', id);
    if (error) return toastError(error);
    location.assign('/app/rph.html');
  }

})();
