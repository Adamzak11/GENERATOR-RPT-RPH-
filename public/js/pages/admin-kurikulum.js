// Admin — kurikulum rasmi. Aliran: sumber → dokumen (fail/pautan rasmi) → semakan manusia → sahkan →
// laluan & subjek → unit & item (salin TEPAT daripada DK) → semakan → terbit. Pangkalan data menguatkuasakan
// setiap langkah (contoh: tidak boleh terbit tanpa semakan "lulus" terkini).
import { h, param, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, formDialog, confirmDialog, table, emptyState, loading, busy } from '../core/ui.js';
import { KATEGORI, LABEL_BELUM_DISAHKAN, fmtDate } from '../core/format.js';
import { statusBadge, reviewDialog, lastReview, reviewLabel, sha256Hex } from '../core/admin-tools.js';

const TABS = [['dokumen', 'Sumber & dokumen'], ['laluan', 'Laluan PPKI'], ['subjek', 'Subjek'], ['kandungan', 'Unit & kandungan']];
const JENIS_DOK = { dokumen_kurikulum: 'Dokumen Kurikulum (DK)', surat_siaran: 'Surat siaran', takwim: 'Takwim', garis_panduan: 'Garis panduan', lain: 'Lain-lain' };
const KAT_DOK = { perdana: 'Kelas Perdana', ppki: 'PPKI', umum: 'Umum' };
const BUCKET = 'curriculum-sources';

(async () => {
  const { ctx, main } = await mountPage({ active: 'kurikulum', title: 'Kurikulum Rasmi', area: 'admin', adminRoles: ['super_admin', 'curriculum_admin'] });
  const { client } = ctx;
  let tab = TABS.some(([k]) => k === param('tab')) ? param('tab') : 'dokumen';
  const nav = h('div', { class: 'row', role: 'tablist' });
  const box = h('div');
  append(main,
    h('div', { class: 'alert alert-warn' }, 'Kandungan rasmi mesti disalin TEPAT daripada dokumen KPM/BPK yang sah. Jangan reka kod, perkataan atau standard. Subjek yang belum disahkan dipaparkan kepada guru sebagai: "', LABEL_BELUM_DISAHKAN, '"'),
    nav, h('br'), box);

  function renderNav() {
    fill(nav, TABS.map(([k, label]) => h('button', { type: 'button', role: 'tab', 'aria-selected': String(k === tab),
      class: k === tab ? 'button' : 'button button-secondary', onclick: () => { tab = k; history.replaceState(null, '', `?tab=${k}`); show(); } }, label)));
  }

  async function show() {
    renderNav();
    loading(box);
    try {
      if (tab === 'dokumen') await showDocuments();
      else if (tab === 'laluan') await showPathways();
      else if (tab === 'subjek') await showSubjects();
      else await showContent();
    } catch (e) {
      toastError(e);
    }
  }

  const ok = (r) => { if (r.error) throw r.error; return r.data; };
  const verifiedDocs = async () => ok(await client.from('curriculum_documents').select('id, title, version_label, education_category, document_type')
    .eq('status', 'disahkan').order('title'));

  async function setStatus(table_, id, status, msg) {
    const { error } = await client.from(table_).update({ status }).eq('id', id);
    if (error) return toastError(error);
    toast(msg);
    show();
  }

  async function withReviews(type, rows) {
    return Promise.all(rows.map(async (r) => ({ ...r, review: await lastReview(client, type, r.id) })));
  }

  // ======================= SUMBER & DOKUMEN =======================
  async function showDocuments() {
    const [sources, docs0] = await Promise.all([
      client.from('curriculum_sources').select('id, name, issuing_body, reference_no, official_url').order('name').then(ok),
      client.from('curriculum_documents').select('id, source_id, title, document_type, education_category, year_levels, version_label, issued_date, official_url, storage_path, status, notes, created_at, curriculum_sources(name)')
        .order('created_at', { ascending: false }).then(ok),
    ]);
    const docs = await withReviews('document', docs0);
    fill(box,
      h('section', { class: 'panel' }, h('h2', {}, 'Sumber rasmi'),
        h('p', { class: 'small muted' }, 'Contoh: Bahagian Pembangunan Kurikulum (BPK), KPM.'),
        sources.length ? table(['Nama', 'Badan pengeluar', 'No. rujukan', 'Pautan'], sources.map((s) => h('tr', {},
          h('td', {}, s.name), h('td', {}, s.issuing_body), h('td', {}, s.reference_no || '—'),
          h('td', {}, s.official_url ? h('a', { href: s.official_url, rel: 'noopener noreferrer', target: '_blank' }, 'Buka') : '—'))))
          : emptyState('Belum ada sumber.'),
        h('button', { type: 'button', class: 'button button-secondary', onclick: addSource }, '+ Tambah sumber')),
      h('section', { class: 'panel' }, h('h2', {}, 'Dokumen kurikulum'),
        docs.length ? table(['Dokumen', 'Jenis / kategori', 'Sumber fail', 'Status', 'Tindakan'], docs.map((d) => h('tr', {},
          h('td', {}, h('strong', {}, d.title), h('div', { class: 'small muted' },
            [d.version_label && `Versi ${d.version_label}`, d.issued_date && `Bertarikh ${fmtDate(d.issued_date)}`, d.curriculum_sources?.name].filter(Boolean).join(' · '))),
          h('td', { class: 'small' }, JENIS_DOK[d.document_type], h('div', {}, KAT_DOK[d.education_category],
            d.year_levels.length ? ` · Tahun ${d.year_levels.join(', ')}` : '')),
          h('td', { class: 'small' },
            d.storage_path ? h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => openFile(d.storage_path) }, 'Fail') : null,
            d.official_url ? h('div', {}, h('a', { href: d.official_url, rel: 'noopener noreferrer', target: '_blank' }, 'Pautan rasmi')) : null),
          h('td', {}, statusBadge(d.status), h('div', {}, reviewLabel(d.review))),
          h('td', {}, h('div', { class: 'row' },
            d.status === 'diterima' ? h('button', { type: 'button', class: 'button button-small button-secondary',
              onclick: () => setStatus('curriculum_documents', d.id, 'sedang_disemak', 'Ditanda sedang disemak.') }, 'Mula semak') : null,
            ['diterima', 'sedang_disemak'].includes(d.status) ? h('button', { type: 'button', class: 'button button-small button-secondary',
              onclick: async () => { if (await reviewDialog(client, 'document', d.id, d.title)) show(); } }, 'Rekod semakan') : null,
            ['diterima', 'sedang_disemak'].includes(d.status) ? h('button', { type: 'button', class: 'button button-small',
              onclick: () => setStatus('curriculum_documents', d.id, 'disahkan', 'Dokumen disahkan.') }, 'Sahkan') : null,
            d.status === 'disahkan' ? h('button', { type: 'button', class: 'button button-small button-danger', onclick: async () => {
              if (await confirmDialog({ title: 'Tarik balik dokumen?', danger: true, confirmText: 'Tarik balik',
                message: 'Dokumen ditanda ditarik balik. Subjek baharu tidak boleh menggunakannya. Kandungan yang telah disalin ke RPT guru tidak berubah.' })) {
                setStatus('curriculum_documents', d.id, 'ditarik_balik', 'Dokumen ditarik balik.');
              }
            } }, 'Tarik balik') : null)))))
          : emptyState('Belum ada dokumen.'),
        h('button', { type: 'button', class: 'button', disabled: !sources.length, onclick: () => addDocument(sources) }, '+ Tambah dokumen')));
  }

  async function addSource() {
    const v = await formDialog({ title: 'Tambah sumber rasmi', fields: [
      { name: 'name', label: 'Nama sumber', required: true, maxlength: 200 },
      { name: 'issuing_body', label: 'Badan pengeluar', required: true, maxlength: 200, value: 'Kementerian Pendidikan Malaysia' },
      { name: 'reference_no', label: 'No. rujukan (pilihan)', maxlength: 120 },
      { name: 'official_url', label: 'Pautan rasmi (https://, pilihan)', type: 'url', maxlength: 500 },
      { name: 'notes', label: 'Catatan', type: 'textarea', maxlength: 2000 }] });
    if (!v) return;
    if (v.official_url && !v.official_url.startsWith('https://')) return toast('Pautan mesti bermula dengan https://', 'error');
    const { error } = await client.from('curriculum_sources').insert(v);
    if (error) return toastError(error);
    toast('Sumber ditambah.');
    show();
  }

  async function addDocument(sources) {
    const fileInput = h('input', { type: 'file', id: 'dok-fail', accept: 'application/pdf,.pdf,.docx' });
    const v = await formDialog({ title: 'Tambah dokumen kurikulum', submitText: 'Seterusnya',
      intro: 'Masukkan butiran seperti yang tertera pada dokumen rasmi. Fail akan dimuat naik ke storan peribadi (bukan awam).',
      fields: [
        { name: 'source_id', label: 'Sumber', required: true, options: sources.map((s) => ({ value: s.id, label: s.name })) },
        { name: 'title', label: 'Tajuk dokumen (seperti pada dokumen)', required: true, maxlength: 300 },
        { name: 'document_type', label: 'Jenis', required: true, options: Object.entries(JENIS_DOK).map(([value, label]) => ({ value, label })) },
        { name: 'education_category', label: 'Kategori', required: true, options: Object.entries(KAT_DOK).map(([value, label]) => ({ value, label })) },
        { name: 'year_levels', label: 'Tahun (cth. 1 atau 1,2,3)', maxlength: 20, pattern: '^\\s*[1-6](\\s*,\\s*[1-6])*\\s*$' },
        { name: 'version_label', label: 'Versi / edisi', maxlength: 60 },
        { name: 'issued_date', label: 'Tarikh dokumen', type: 'date' },
        { name: 'official_url', label: 'Pautan rasmi (https://)', type: 'url', maxlength: 500 },
        { name: 'notes', label: 'Catatan', type: 'textarea', maxlength: 2000 }] });
    if (!v) return;
    if (v.official_url && !v.official_url.startsWith('https://')) return toast('Pautan mesti bermula dengan https://', 'error');
    const up = await new Promise((resolve) => {
      const dlg = h('dialog', { class: 'dialog', 'aria-label': 'Muat naik fail' },
        h('h2', {}, 'Muat naik fail dokumen (pilihan)'),
        h('p', { class: 'small muted' }, 'PDF atau Word, maksimum 50 MB. Dokumen mesti mempunyai fail ATAU pautan rasmi sebelum boleh disahkan.'),
        h('div', { class: 'field' }, h('label', { for: 'dok-fail' }, 'Fail'), fileInput),
        h('div', { class: 'actions' },
          h('button', { type: 'button', class: 'button button-secondary', onclick: () => { dlg.close(); dlg.remove(); resolve({ file: null }); } }, 'Langkau'),
          h('button', { type: 'button', class: 'button', onclick: () => { const file = fileInput.files[0]; dlg.close(); dlg.remove(); resolve({ file }); } }, 'Simpan')));
      document.body.append(dlg);
      dlg.showModal();
    });
    const row = { ...v, year_levels: v.year_levels ? [...new Set(v.year_levels.split(',').map((x) => Number(x.trim())))] : [],
      issued_date: v.issued_date || null };
    if (up.file) {
      if (up.file.size > 52428800) return toast('Fail melebihi 50 MB.', 'error');
      const isPdf = up.file.type === 'application/pdf' || /\.pdf$/i.test(up.file.name);
      const isDocx = /\.docx$/i.test(up.file.name);
      if (!isPdf && !isDocx) return toast('Hanya fail PDF atau DOCX dibenarkan.', 'error');
      const hash = await sha256Hex(up.file);
      const path = `dokumen/${hash}.${isPdf ? 'pdf' : 'docx'}`;
      const { error: upErr } = await client.storage.from(BUCKET).upload(path, up.file, {
        contentType: isPdf ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', upsert: false });
      if (upErr && !/exists|duplicate/i.test(upErr.message)) return toastError(upErr);
      row.storage_path = path;
      row.file_sha256 = hash;
    }
    const { error } = await client.from('curriculum_documents').insert(row);
    if (error) return toastError(error);
    toast('Dokumen ditambah. Semak dan sahkan sebelum digunakan.');
    show();
  }

  async function openFile(path) {
    const { data, error } = await client.storage.from(BUCKET).createSignedUrl(path, 300);
    if (error) return toastError(error);
    window.open(data.signedUrl, '_blank', 'noopener');
  }

  // ======================= LALUAN =======================
  async function showPathways() {
    const [rows0, docs] = await Promise.all([
      client.from('curriculum_pathways').select('id, education_category, name, description, status, sort_order, curriculum_documents(title)').order('sort_order').then(ok),
      verifiedDocs()]);
    const rows = await withReviews('pathway', rows0);
    fill(box, h('section', { class: 'panel' }, h('h2', {}, 'Laluan kurikulum'),
      h('p', { class: 'small muted' }, 'Laluan PPKI mesti mengikut dokumen/panduan rasmi KPM. Guru memilih laluan berdasarkan penempatan rasmi murid — sistem tidak menetapkan laluan secara automatik.'),
      rows.length ? table(['Laluan', 'Dokumen rujukan', 'Status', 'Tindakan'], rows.map((p) => h('tr', {},
        h('td', {}, h('strong', {}, p.name), h('div', { class: 'small muted' }, `${KATEGORI[p.education_category]}${p.description ? ' · ' + p.description : ''}`)),
        h('td', { class: 'small' }, p.curriculum_documents?.title ?? '—'),
        h('td', {}, statusBadge(p.status), h('div', {}, reviewLabel(p.review))),
        h('td', {}, statusActions('curriculum_pathways', 'pathway', p, 'disahkan')))))
        : emptyState('Belum ada laluan.'),
      h('button', { type: 'button', class: 'button', disabled: !docs.length, onclick: async () => {
        const v = await formDialog({ title: 'Tambah laluan', fields: [
          { name: 'education_category', label: 'Kategori', required: true, value: 'ppki', options: Object.entries(KATEGORI).map(([value, label]) => ({ value, label })) },
          { name: 'name', label: 'Nama laluan (seperti dalam dokumen rasmi)', required: true, maxlength: 150 },
          { name: 'description', label: 'Huraian', type: 'textarea', maxlength: 2000 },
          { name: 'source_document_id', label: 'Dokumen rujukan (disahkan)', required: true, options: docs.map((d) => ({ value: d.id, label: d.title })) },
          { name: 'sort_order', label: 'Susunan', type: 'number', value: 0 }] });
        if (!v) return;
        const { error } = await client.from('curriculum_pathways').insert({ ...v, sort_order: Number(v.sort_order) || 0 });
        if (error) return toastError(error);
        toast('Laluan ditambah (draf).');
        show();
      } }, '+ Tambah laluan'),
      docs.length ? null : h('p', { class: 'small muted' }, 'Sahkan sekurang-kurangnya satu dokumen dahulu.')));
  }

  /** Butang semakan / sahkan / tarik untuk laluan & subjek. */
  function statusActions(table_, type, row, okStatus) {
    const draft = row.status === 'draf' || row.status === 'belum_disahkan';
    return h('div', { class: 'row' },
      draft ? h('button', { type: 'button', class: 'button button-small button-secondary',
        onclick: async () => { if (await reviewDialog(client, type, row.id, row.name)) show(); } }, 'Rekod semakan') : null,
      draft ? h('button', { type: 'button', class: 'button button-small', onclick: () => setStatus(table_, row.id, okStatus, 'Disahkan.') }, 'Sahkan') : null,
      row.status === okStatus ? h('button', { type: 'button', class: 'button button-small button-danger', onclick: async () => {
        if (await confirmDialog({ title: 'Tarik?', danger: true, confirmText: 'Tarik', message: `"${row.name}" tidak lagi boleh digunakan untuk penjanaan baharu.` })) {
          setStatus(table_, row.id, 'ditarik', 'Ditarik.');
        }
      } }, 'Tarik') : null);
  }

  // ======================= SUBJEK =======================
  async function showSubjects() {
    const [rows0, docs, pathways] = await Promise.all([
      client.from('subjects').select('id, education_category, pathway_id, year_level, name, official_code, governing_document_id, status, sort_order, agihan, curriculum_documents(title, status), curriculum_pathways(name)')
        .order('education_category').order('year_level').order('sort_order').then(ok),
      verifiedDocs(),
      client.from('curriculum_pathways').select('id, name, education_category, status').eq('status', 'disahkan').then(ok)]);
    const rows = await withReviews('subject', rows0);
    const ready = await Promise.all(rows.map((s) => client.rpc('subject_generation_ready', { p_subject: s.id }).then((r) => r.data)));
    fill(box, h('section', { class: 'panel' }, h('h2', {}, 'Subjek'),
      h('p', { class: 'small muted' }, 'Subjek boleh disenaraikan sebelum DK diperoleh (status "Belum disahkan"). Penjanaan rasmi hanya dibuka selepas subjek disahkan DAN ada kandungan diterbitkan.'),
      rows.length ? table(['Subjek', 'Dokumen pentadbir', 'Status', 'Penjanaan', 'Tindakan'], rows.map((s, i) => h('tr', {},
        h('td', {}, h('strong', {}, s.name), s.official_code ? ` (${s.official_code})` : '',
          h('div', { class: 'small muted' }, `${KATEGORI[s.education_category]} Tahun ${s.year_level}${s.curriculum_pathways ? ' · ' + s.curriculum_pathways.name : ''}`)),
        h('td', { class: 'small' }, s.curriculum_documents?.title ?? '— (belum ada)'),
        h('td', {}, statusBadge(s.status), h('div', {}, reviewLabel(s.review))),
        h('td', { class: 'small' }, ready[i] ? statusBadge('diterbitkan') : h('span', { class: 'muted' }, 'Belum tersedia')),
        h('td', {}, h('div', { class: 'row' },
          s.status === 'belum_disahkan' ? h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => editSubject(s, docs) }, 'Edit') : null,
          statusActions('subjects', 'subject', s, 'disahkan'))))))
        : emptyState('Belum ada subjek.'),
      h('button', { type: 'button', class: 'button', onclick: () => editSubject(null, docs, pathways) }, '+ Tambah subjek')));
  }

  async function editSubject(s, docs, pathways = []) {
    const fields = s ? [] : [
      { name: 'education_category', label: 'Kategori', required: true, options: Object.entries(KATEGORI).map(([value, label]) => ({ value, label })) },
      { name: 'year_level', label: 'Tahun (Kelas Perdana: 1 sahaja)', type: 'number', min: 1, max: 6, value: 1, required: true },
      { name: 'pathway_id', label: 'Laluan (PPKI sahaja)', options: [{ value: '', label: '— Tiada —' }, ...pathways.map((p) => ({ value: p.id, label: p.name }))] }];
    fields.push(
      { name: 'name', label: 'Nama subjek (seperti dalam dokumen rasmi)', required: true, maxlength: 150, value: s?.name ?? '' },
      { name: 'official_code', label: 'Kod rasmi (jika ada dalam dokumen)', maxlength: 40, value: s?.official_code ?? '' },
      { name: 'governing_document_id', label: 'Dokumen Kurikulum (disahkan)', value: s?.governing_document_id ?? '', options: [{ value: '', label: '— Belum ada —' }, ...docs.map((d) => ({ value: d.id, label: d.title }))] },
      { name: 'agihan', label: 'Agihan minggu dalam RPT', value: s?.agihan ?? 'berturutan', options: [
        { value: 'berturutan', label: 'Berturutan (mengikut susunan DK)' },
        { value: 'selari', label: 'Selari (semua kemahiran setiap minggu, cth. subjek bahasa)' }] },
      { name: 'sort_order', label: 'Susunan', type: 'number', value: s?.sort_order ?? 0 });
    const v = await formDialog({ title: s ? `Edit subjek — ${s.name}` : 'Tambah subjek', fields });
    if (!v) return;
    const row = { name: v.name, official_code: v.official_code || null, governing_document_id: v.governing_document_id || null, agihan: v.agihan, sort_order: Number(v.sort_order) || 0 };
    if (!s) {
      Object.assign(row, { education_category: v.education_category, year_level: Number(v.year_level), pathway_id: v.pathway_id || null });
      if (row.education_category === 'perdana' && row.year_level !== 1) return toast('Kelas Perdana: Tahun 1 sahaja.', 'error');
    }
    const { error } = s ? await client.from('subjects').update(row).eq('id', s.id) : await client.from('subjects').insert(row);
    if (error) return toastError(error);
    toast('Subjek disimpan.');
    show();
  }

  // ======================= UNIT & KANDUNGAN =======================
  async function showContent() {
    const subjects = await client.from('subjects').select('id, name, education_category, year_level, status, governing_document_id')
      .neq('status', 'ditarik').order('education_category').order('year_level').order('sort_order').then(ok);
    if (!subjects.length) return fill(box, emptyState('Tambah subjek dahulu.'));
    const sel = h('select', { id: 'kand-subjek' }, subjects.map((s) =>
      h('option', { value: s.id, selected: s.id === param('subjek') }, `${s.name} — ${KATEGORI[s.education_category]} Tahun ${s.year_level}`)));
    const area = h('div');
    fill(box, h('div', { class: 'field' }, h('label', { for: 'kand-subjek' }, 'Subjek'), sel), area);
    const load = async () => {
      history.replaceState(null, '', `?tab=kandungan&subjek=${sel.value}`);
      await showUnits(subjects.find((s) => s.id === sel.value), area);
    };
    sel.addEventListener('change', load);
    await load();
  }

  async function showUnits(subject, area) {
    loading(area);
    const units = await client.from('curriculum_units')
      .select('id, document_id, parent_id, unit_type, official_code, title, page_ref, sort_order, status, created_by, curriculum_items(id, item_type, official_code, official_text, page_ref, sort_order, status, created_by)')
      .eq('subject_id', subject.id).order('sort_order').then(ok);
    const docs = await verifiedDocs();
    const unitReviews = await withReviews('unit', units);
    const itemRows = await withReviews('item', units.flatMap((u) => u.curriculum_items));
    const itemReview = new Map(itemRows.map((i) => [i.id, i.review]));
    fill(area, 
      subject.status !== 'disahkan' ? h('div', { class: 'alert alert-info' }, 'Subjek ini belum disahkan. Kandungan boleh dimasukkan dan disemak, tetapi penjanaan hanya dibuka selepas subjek disahkan.') : null,
      h('div', { class: 'row' },
        h('button', { type: 'button', class: 'button', disabled: !docs.length, onclick: () => editUnit(subject, null, docs, units) }, '+ Tambah unit / tajuk'),
        units.some((u) => u.status === 'disemak' || u.curriculum_items.some((i) => i.status === 'disemak'))
          ? h('button', { type: 'button', class: 'button button-secondary', onclick: (e) => busy(e.currentTarget, () => publishAll(units, unitReviews, itemReview)) }, 'Terbitkan semua yang lulus semakan') : null),
      units.length ? unitReviews.map((u) => h('section', { class: 'panel' },
        h('div', { class: 'row row-between' },
          h('h3', {}, u.official_code ? `${u.official_code} ` : '', u.title, h('span', { class: 'small muted' }, ` · ${u.unit_type}${u.page_ref ? ' · ms. ' + u.page_ref : ''}`)),
          h('div', {}, statusBadge(u.status), ' ', reviewLabel(u.review))),
        contentActions('curriculum_units', 'unit', u, () => editUnit(subject, u, docs, units)),
        u.curriculum_items.length ? table(['Kod', 'Teks rasmi', 'Jenis', 'Ms.', 'Status', 'Tindakan'],
          [...u.curriculum_items].sort((a, b) => a.sort_order - b.sort_order).map((it) => h('tr', {},
            h('td', {}, it.official_code ?? '—'), h('td', { dir: 'auto', class: 'pre-line' }, it.official_text), h('td', { class: 'small' }, it.item_type),
            h('td', { class: 'small' }, it.page_ref || '—'),
            h('td', {}, statusBadge(it.status), h('div', {}, reviewLabel(itemReview.get(it.id)))),
            h('td', {}, contentActions('curriculum_items', 'item', { ...it, title: it.official_text.slice(0, 60) }, () => editItem(u, it))))))
          : h('p', { class: 'small muted' }, 'Tiada item.'),
        u.status !== 'ditarik' ? h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => editItem(u, null) }, '+ Tambah item') : null))
        : emptyState('Tiada unit untuk subjek ini.'));
  }

  function contentActions(table_, type, row, onEdit) {
    return h('div', { class: 'row' },
      row.status === 'draf' ? h('button', { type: 'button', class: 'button button-small button-secondary', onclick: onEdit }, 'Edit') : null,
      row.status === 'draf' ? h('button', { type: 'button', class: 'button button-small button-secondary',
        onclick: () => setStatus(table_, row.id, 'disemak', 'Dihantar untuk semakan.') }, 'Hantar untuk semakan') : null,
      row.status === 'disemak' ? h('button', { type: 'button', class: 'button button-small button-secondary',
        onclick: async () => { if (await reviewDialog(client, type, row.id, row.title)) show(); } }, 'Rekod semakan') : null,
      row.status === 'disemak' ? h('button', { type: 'button', class: 'button button-small button-secondary',
        onclick: () => setStatus(table_, row.id, 'draf', 'Dikembalikan ke draf.') }, 'Kembali ke draf') : null,
      row.status === 'disemak' ? h('button', { type: 'button', class: 'button button-small', onclick: () => setStatus(table_, row.id, 'diterbitkan', 'Diterbitkan.') }, 'Terbitkan') : null,
      row.status === 'diterbitkan' ? h('button', { type: 'button', class: 'button button-small button-danger', onclick: async () => {
        if (await confirmDialog({ title: 'Tarik kandungan?', danger: true, confirmText: 'Tarik',
          message: 'Kandungan tidak lagi digunakan untuk RPT/RPH baharu. Salinan dalam dokumen guru sedia ada tidak berubah.' })) {
          setStatus(table_, row.id, 'ditarik', 'Ditarik.');
        }
      } }, 'Tarik') : null);
  }

  async function publishAll(units, unitReviews, itemReview) {
    let n = 0;
    let fail = 0;
    for (const u of unitReviews) {
      if (u.status === 'disemak' && u.review?.decision === 'lulus') {
        const { error } = await client.from('curriculum_units').update({ status: 'diterbitkan' }).eq('id', u.id);
        if (error) fail++; else n++;
      }
    }
    for (const it of units.flatMap((u) => u.curriculum_items)) {
      if (it.status === 'disemak' && itemReview.get(it.id)?.decision === 'lulus') {
        const { error } = await client.from('curriculum_items').update({ status: 'diterbitkan' }).eq('id', it.id);
        if (error) fail++; else n++;
      }
    }
    toast(`${n} diterbitkan${fail ? `, ${fail} gagal (semak semakan/pemasuk data)` : ''}.`, fail ? 'error' : 'ok');
    show();
  }

  async function editUnit(subject, u, docs, units) {
    const v = await formDialog({ title: u ? 'Edit unit' : 'Tambah unit / tajuk', intro: 'Salin tajuk dan kod TEPAT seperti dalam dokumen rasmi.', fields: [
      { name: 'document_id', label: 'Dokumen sumber (disahkan)', required: true, value: u?.document_id ?? subject.governing_document_id ?? '',
        options: docs.map((d) => ({ value: d.id, label: d.title })) },
      { name: 'parent_id', label: 'Unit induk (pilihan)', value: u?.parent_id ?? '',
        options: [{ value: '', label: '— Tiada (unit utama) —' }, ...units.filter((x) => x.id !== u?.id).map((x) => ({ value: x.id, label: `${x.official_code ?? ''} ${x.title}`.slice(0, 120) }))] },
      { name: 'unit_type', label: 'Jenis unit (cth. Tema, Tajuk, Bidang)', required: true, maxlength: 60, value: u?.unit_type ?? '' },
      { name: 'official_code', label: 'Kod rasmi (jika ada)', maxlength: 40, value: u?.official_code ?? '' },
      { name: 'title', label: 'Tajuk rasmi', type: 'textarea', required: true, maxlength: 500, value: u?.title ?? '' },
      { name: 'page_ref', label: 'Muka surat', maxlength: 40, value: u?.page_ref ?? '' },
      { name: 'sort_order', label: 'Susunan', type: 'number', value: u?.sort_order ?? (units.length + 1) * 10 }] });
    if (!v) return;
    const row = { document_id: v.document_id, parent_id: v.parent_id || null, unit_type: v.unit_type, official_code: v.official_code || null,
      title: v.title, page_ref: v.page_ref, sort_order: Number(v.sort_order) || 0 };
    const { error } = u ? await client.from('curriculum_units').update(row).eq('id', u.id)
      : await client.from('curriculum_units').insert({ ...row, subject_id: subject.id });
    if (error) return toastError(error);
    toast('Unit disimpan (draf).');
    show();
  }

  async function editItem(u, it) {
    const v = await formDialog({ title: it ? 'Edit item' : `Tambah item — ${u.title.slice(0, 60)}`,
      intro: 'Salin teks TEPAT daripada dokumen rasmi (termasuk kod). Teks ini akan dipaparkan kepada guru tanpa pengubahsuaian.', fields: [
        { name: 'item_type', label: 'Jenis (cth. Standard Kandungan, Standard Pembelajaran)', required: true, maxlength: 120, value: it?.item_type ?? '' },
        { name: 'official_code', label: 'Kod rasmi (jika ada)', maxlength: 40, value: it?.official_code ?? '' },
        { name: 'official_text', label: 'Teks rasmi', type: 'textarea', required: true, maxlength: 5000, value: it?.official_text ?? '' },
        { name: 'page_ref', label: 'Muka surat', maxlength: 40, value: it?.page_ref ?? '' },
        { name: 'sort_order', label: 'Susunan', type: 'number', value: it?.sort_order ?? (u.curriculum_items.length + 1) * 10 }] });
    if (!v) return;
    const row = { item_type: v.item_type, official_code: v.official_code || null, official_text: v.official_text, page_ref: v.page_ref, sort_order: Number(v.sort_order) || 0 };
    const { error } = it ? await client.from('curriculum_items').update(row).eq('id', it.id)
      : await client.from('curriculum_items').insert({ ...row, unit_id: u.id, document_id: u.document_id });
    if (error) return toastError(error);
    toast('Item disimpan (draf).');
    show();
  }

  show();
})();
