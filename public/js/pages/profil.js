// Profil Saya: nama, sekolah (keahlian eksplisit) dan kelas.
import { h, clear, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { field, toast, toastError, confirmDialog, formDialog, busy, table, badge, emptyState } from '../core/ui.js';
import { KATEGORI } from '../core/format.js';

const NEGERI = ['Johor', 'Kedah', 'Kelantan', 'Melaka', 'Negeri Sembilan', 'Pahang', 'Perak', 'Perlis', 'Pulau Pinang',
  'Sabah', 'Sarawak', 'Selangor', 'Terengganu', 'W.P. Kuala Lumpur', 'W.P. Labuan', 'W.P. Putrajaya'];

(async () => {
  const { ctx, main } = await mountPage({ active: 'profil', title: 'Profil Saya' });
  const { client, profile, user } = ctx;

  // ---------------- Nama ----------------
  const nameForm = h('form', { class: 'form', onsubmit: async (e) => {
    e.preventDefault();
    const btn = e.currentTarget.querySelector('button');
    const full_name = e.currentTarget.elements.full_name.value.trim();
    await busy(btn, async () => {
      const { error } = await client.from('profiles').update({ full_name }).eq('id', user.id);
      if (error) return toastError(error);
      toast('Nama disimpan.');
    });
  } },
  field({ name: 'full_name', label: 'Nama penuh (dipaparkan pada dokumen)', value: profile.full_name, maxlength: 120 }),
  field({ name: 'email', label: 'E-mel log masuk', value: profile.email, disabled: true,
    help: 'E-mel ini digunakan untuk log masuk dan untuk memadankan bayaran PRO.' }),
  h('div', { class: 'actions' }, h('button', { type: 'submit', class: 'button' }, 'Simpan nama')));
  append(main, h('section', { class: 'panel' }, h('h2', {}, 'Maklumat saya'), nameForm));

  // ---------------- Sekolah ----------------
  const schoolBox = h('div');
  const searchResults = h('div');
  append(main, h('section', { class: 'panel' },
    h('h2', {}, 'Sekolah saya'),
    h('p', { class: 'muted' }, 'Keahlian sekolah hanya untuk maklumat dokumen. Guru lain di sekolah yang sama TIDAK boleh melihat dokumen anda.'),
    schoolBox,
    h('h3', {}, 'Tambah sekolah'),
    h('form', { class: 'form-inline', onsubmit: (e) => { e.preventDefault(); searchSchools(e.currentTarget.elements.q.value); } },
      field({ name: 'q', label: 'Cari kod sekolah atau nama', placeholder: 'cth. ABA1234 atau SK Taman', maxlength: 100 }),
      h('button', { type: 'submit', class: 'button' }, 'Cari')),
    searchResults,
    h('p', { class: 'small' }, 'Sekolah tiada dalam senarai? ',
      h('button', { type: 'button', class: 'link-button', onclick: proposeSchool }, 'Cadangkan sekolah baharu'))));

  async function loadSchools() {
    const { data, error } = await client.from('school_members')
      .select('id, school_id, schools(name, school_code, state, district, status)').eq('user_id', user.id);
    if (error) return toastError(error);
    fill(schoolBox, data.length
      ? h('ul', { class: 'list-plain' }, data.map((m) => h('li', { class: 'doc-list-item' },
        h('span', {}, h('strong', {}, m.schools.name), ` (${m.schools.school_code}) · ${m.schools.state}`,
          m.schools.status !== 'disahkan' ? [' ', badge(m.schools.status === 'menunggu' ? 'Menunggu pengesahan' : 'Ditolak', 'warn')] : null),
        h('button', { type: 'button', class: 'button button-small button-secondary', onclick: async () => {
          if (!await confirmDialog({ title: 'Keluar dari sekolah?', message: `Buang ${m.schools.name} daripada profil anda?`, confirmText: 'Buang' })) return;
          const { error: err } = await client.from('school_members').delete().eq('id', m.id);
          if (err) return toastError(err);
          toast('Sekolah dibuang.');
          loadSchools();
          loadClasses();
        } }, 'Buang'))))
      : h('p', { class: 'muted' }, 'Anda belum menambah sekolah.'));
    schoolsCache = data.map((m) => ({ id: m.school_id, name: m.schools.name }));
  }

  async function searchSchools(q) {
    q = q.trim();
    if (q.length < 2) return toast('Masukkan sekurang-kurangnya 2 aksara.', 'error');
    const safe = q.replace(/[%_,().*\\]/g, ' ').trim();
    const { data, error } = await client.from('schools').select('id, name, school_code, state, status')
      .or(`school_code.ilike.%${safe}%,name.ilike.%${safe}%`).order('name').limit(20);
    if (error) return toastError(error);
    fill(searchResults, data.length
      ? h('ul', { class: 'list-plain' }, data.map((s) => h('li', { class: 'doc-list-item' },
        h('span', {}, `${s.name} (${s.school_code}) · ${s.state}`),
        h('button', { type: 'button', class: 'button button-small', onclick: async () => {
          const { error: err } = await client.from('school_members').insert({ school_id: s.id });
          if (err) return toastError(err);
          toast('Sekolah ditambah.');
          clear(searchResults);
          loadSchools();
        } }, 'Tambah'))))
      : h('p', { class: 'muted' }, 'Tiada sekolah dijumpai.'));
  }

  async function proposeSchool() {
    const v = await formDialog({
      title: 'Cadangkan sekolah baharu',
      intro: 'Admin akan menyemak maklumat ini sebelum sekolah disahkan.',
      fields: [
        { name: 'school_code', label: 'Kod sekolah (cth. ABA1234)', required: true, maxlength: 7, pattern: '[A-Za-z]{3}[0-9]{4}' },
        { name: 'name', label: 'Nama sekolah', required: true, maxlength: 150 },
        { name: 'state', label: 'Negeri', required: true, options: NEGERI.map((n) => ({ value: n, label: n })) },
        { name: 'district', label: 'Daerah', maxlength: 80 },
      ],
      submitText: 'Hantar',
    });
    if (!v) return;
    const { data, error } = await client.from('schools')
      .insert({ school_code: v.school_code.toUpperCase(), name: v.name, state: v.state, district: v.district })
      .select('id').single();
    if (error) return toastError(error);
    const { error: err } = await client.from('school_members').insert({ school_id: data.id });
    if (err) return toastError(err);
    toast('Cadangan sekolah dihantar dan ditambah ke profil anda.');
    loadSchools();
  }

  // ---------------- Kelas ----------------
  let schoolsCache = [];
  let pathways = [];
  const classBox = h('div');
  append(main, h('section', { class: 'panel' },
    h('div', { class: 'row row-between' }, h('h2', {}, 'Kelas saya'),
      h('button', { type: 'button', class: 'button', onclick: () => editClass(null) }, '+ Tambah kelas')),
    h('p', { class: 'muted' }, 'Tiada data murid disimpan. Kelas hanya digunakan untuk label pada RPT/RPH.'),
    classBox));

  async function loadClasses() {
    const { data, error } = await client.from('teacher_classes')
      .select('id, name, education_category, year_level, pathway_id, school_id, schools(name), curriculum_pathways(name)')
      .order('name');
    if (error) return toastError(error);
    fill(classBox, data.length ? table(['Kelas', 'Kategori', 'Tahun', 'Laluan', 'Sekolah', ''],
      data.map((c) => h('tr', {},
        h('td', {}, c.name), h('td', {}, KATEGORI[c.education_category]), h('td', {}, c.year_level),
        h('td', {}, c.curriculum_pathways?.name ?? '—'), h('td', {}, c.schools?.name ?? '—'),
        h('td', { class: 'num' },
          h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => editClass(c) }, 'Edit'), ' ',
          h('button', { type: 'button', class: 'button button-small button-danger', onclick: async () => {
            if (!await confirmDialog({ title: 'Padam kelas?', message: `Padam kelas "${c.name}"? RPT/RPH yang menggunakan kelas ini akan kekal tetapi tanpa kelas.`, confirmText: 'Padam', danger: true })) return;
            const { error: err } = await client.from('teacher_classes').delete().eq('id', c.id);
            if (err) return toastError(err);
            toast('Kelas dipadam.');
            loadClasses();
          } }, 'Padam')))))
      : emptyState('Belum ada kelas.'));
  }

  async function editClass(c) {
    const v = await formDialog({
      title: c ? 'Edit kelas' : 'Tambah kelas',
      intro: 'Untuk PPKI, pilih laluan kurikulum mengikut penempatan rasmi murid. Sistem TIDAK menentukan laluan secara automatik.',
      fields: [
        { name: 'name', label: 'Nama kelas (cth. 1 Bestari)', required: true, maxlength: 60, value: c?.name },
        { name: 'education_category', label: 'Kategori', options: [{ value: 'perdana', label: 'Kelas Perdana' }, { value: 'ppki', label: 'PPKI' }],
          value: c?.education_category ?? 'perdana' },
        { name: 'year_level', label: 'Tahun', options: [1, 2, 3, 4, 5, 6].map((y) => ({ value: y, label: `Tahun ${y}` })),
          value: c?.year_level ?? 1, help: 'Kelas Perdana: Tahun 1 sahaja.' },
        { name: 'pathway_id', label: 'Laluan kurikulum PPKI (jika berkaitan)',
          options: [{ value: '', label: '— Tiada / bukan PPKI —' }, ...pathways.map((p) => ({ value: p.id, label: p.name }))],
          value: c?.pathway_id ?? '' },
        { name: 'school_id', label: 'Sekolah', options: [{ value: '', label: '— Tiada —' }, ...schoolsCache.map((s) => ({ value: s.id, label: s.name }))],
          value: c?.school_id ?? '' },
      ],
    });
    if (!v) return;
    const row = {
      name: v.name, education_category: v.education_category, year_level: Number(v.year_level),
      pathway_id: v.education_category === 'ppki' && v.pathway_id ? v.pathway_id : null, school_id: v.school_id || null,
    };
    if (row.education_category === 'perdana' && row.year_level !== 1) return toast('Kelas Perdana hanya untuk Tahun 1.', 'error');
    const { error } = c ? await client.from('teacher_classes').update(row).eq('id', c.id)
      : await client.from('teacher_classes').insert(row);
    if (error) return toastError(error);
    toast('Kelas disimpan.');
    loadClasses();
  }

  const pw = await client.from('curriculum_pathways').select('id, name').eq('education_category', 'ppki').order('sort_order');
  pathways = pw.data ?? [];
  await loadSchools();
  await loadClasses();
})();
