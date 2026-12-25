// Bina model dokumen RPT/RPH (sama untuk Word, cetak/PDF dan Excel).
// Teks rasmi diambil daripada salinan (snapshot) yang disimpan pelayan — tidak diubah.
import { fmtDate, fmtDateShort, fmtDay, fmtTime, KATEGORI, JENIS_MINGGU, TAHAP_AKTIVITI } from '../core/format.js';
import { sourceNote, weekUnits, itemTag, weekItemTag, isRtl } from '../core/data.js';

const itemPara = (it, tag = itemTag(it)) => ({
  rtl: isRtl(it.snapshot_text),
  runs: [
    ...(it.snapshot_code ? [{ text: `${it.snapshot_code} `, bold: true }] : []),
    { text: it.snapshot_text },
    ...(tag ? [{ text: ` [${tag}]`, italic: true }] : []),
    ...(it.snapshot_page_ref ? [{ text: ` (ms.\u00a0${it.snapshot_page_ref})`, italic: true }] : []),
  ],
});

export function rptModel({ doc, weeks, events }, profile) {
  const subtitle = [
    `${doc.subjects?.name ?? ''} — ${KATEGORI[doc.education_category]} Tahun ${doc.year_level}`,
    doc.curriculum_pathways ? `Laluan: ${doc.curriculum_pathways.name}` : null,
    doc.teacher_classes ? `Kelas: ${doc.teacher_classes.name}` : null,
  ].filter(Boolean).join(' · ');
  const blocks = [
    { type: 'heading', text: `RANCANGAN PENGAJARAN TAHUNAN (RPT) ${doc.academic_year}`, level: 1, align: 'center' },
    { type: 'para', text: doc.title, align: 'center', bold: true },
    { type: 'para', text: subtitle, align: 'center' },
    { type: 'para', text: `Guru: ${profile?.full_name || profile?.email || ''} · Kalendar: ${doc.academic_calendars?.name ?? ''}`, align: 'center' },
  ];
  if (events?.length) {
    blocks.push({ type: 'para', text: `Acara sekolah: ${events.map((e) => `${e.name} (${fmtDateShort(e.start_date)}–${fmtDateShort(e.end_date)})`).join('; ')}` });
  }
  blocks.push({
    type: 'table',
    header: ['Minggu', 'Tarikh', 'Unit / Tajuk', 'Kandungan kurikulum (rasmi)', 'Catatan guru'],
    widths: [6, 11, 29, 40, 14],
    rows: weeks.map((w) => {
      const school = w.week_type === 'persekolahan';
      return [
        [{ runs: [{ text: `M${w.week_no}`, bold: true }] }],
        [`${fmtDateShort(w.start_date)} –\n${fmtDateShort(w.end_date)}`],
        school ? (weekUnits(w).length ? weekUnits(w) : ['']) : [{ runs: [{ text: JENIS_MINGGU[w.week_type].toUpperCase(), bold: true }, { text: w.week_label ? `\n${w.week_label}` : '' }] }],
        w.rpt_week_items.length ? w.rpt_week_items.map((it) => itemPara(it, weekItemTag(it, w))) : [school ? 'Pengukuhan / ulang kaji' : ''],
        [w.teacher_notes || ''],
      ];
    }),
  });
  blocks.push({ type: 'para', text: sourceNote(doc.curriculum_documents), italic: true, size: 16 });
  return { landscape: true, title: doc.title, blocks };
}

export function rptSheet({ doc, weeks }, profile) {
  const rows = [];
  for (const w of weeks) {
    const base = [w.week_no, w.start_date, w.end_date, JENIS_MINGGU[w.week_type] + (w.week_label ? ` (${w.week_label})` : ''), weekUnits(w).join('; ')];
    if (!w.rpt_week_items.length) rows.push([...base, '', '', '', w.teacher_notes || '']);
    w.rpt_week_items.forEach((it, i) => rows.push([...base, it.snapshot_code ?? '', it.snapshot_text + (weekItemTag(it, w) ? ` [${weekItemTag(it, w)}]` : ''), it.snapshot_page_ref ?? '',
      i === 0 ? (w.teacher_notes || '') : '']));
  }
  return {
    name: 'RPT',
    title: doc.title,
    subtitle: [
      `${doc.subjects?.name ?? ''} — ${KATEGORI[doc.education_category]} Tahun ${doc.year_level} · ${doc.academic_year}`,
      `Guru: ${profile?.full_name || profile?.email || ''}`,
      sourceNote(doc.curriculum_documents),
    ],
    columns: [
      { header: 'Minggu', width: 8 }, { header: 'Tarikh mula', width: 12 }, { header: 'Tarikh tamat', width: 12 },
      { header: 'Jenis minggu', width: 22 }, { header: 'Unit / Tajuk', width: 30 }, { header: 'Kod', width: 12 },
      { header: 'Kandungan kurikulum (rasmi)', width: 60 }, { header: 'Muka surat', width: 10 }, { header: 'Catatan guru', width: 40 },
    ],
    rows,
  };
}

export function rphModel({ doc, links, activities, materials, reflection }, profile) {
  const info = [
    ['Subjek', doc.subjects?.name ?? ''],
    ['Kategori', `${KATEGORI[doc.template_type]} · Tahun ${doc.subjects?.year_level ?? ''}`],
    ['Kelas', doc.teacher_classes?.name ?? ''],
    ['Tarikh', `${fmtDay(doc.lesson_date)}, ${fmtDate(doc.lesson_date)}`],
    ['Masa', doc.start_time ? `${fmtTime(doc.start_time)}${doc.end_time ? ' – ' + fmtTime(doc.end_time) : ''}` : ''],
    ['Tajuk', doc.title],
    ['RPT', doc.rpt_documents ? `${doc.rpt_documents.title}${doc.rpt_weekly_plans ? ` (Minggu ${doc.rpt_weekly_plans.week_no})` : ''}` : '—'],
    ['Guru', profile?.full_name || profile?.email || ''],
  ];
  const blocks = [
    { type: 'heading', text: 'RANCANGAN PENGAJARAN HARIAN (RPH)', level: 1, align: 'center' },
    { type: 'table', header: ['Perkara', 'Butiran'], widths: [25, 75], rows: info.map(([k, v]) => [[{ runs: [{ text: k, bold: true }] }], [v]]) },
    { type: 'heading', text: 'Kandungan kurikulum (rasmi)', level: 2 },
    ...(links.length ? links.map((l) => ({ type: 'para', ...itemPara(l) })) : [{ type: 'para', text: 'Tiada kandungan rasmi dipautkan.', italic: true }]),
    { type: 'heading', text: 'Objektif pembelajaran', level: 2 },
    { type: 'para', text: doc.objectives || '—' },
    { type: 'heading', text: 'Kriteria kejayaan', level: 2 },
    { type: 'para', text: doc.success_criteria || '—' },
  ];
  if (doc.template_type === 'ppki' || doc.adaptations) {
    blocks.push({ type: 'heading', text: 'Adaptasi / akomodasi (PPKI)', level: 2 }, { type: 'para', text: doc.adaptations || '—' });
  }
  const stages = ['permulaan', 'perkembangan', 'penutup'];
  const acts = [...activities].sort((a, b) => stages.indexOf(a.stage) - stages.indexOf(b.stage) || a.sort_order - b.sort_order);
  blocks.push({ type: 'heading', text: 'Aktiviti pengajaran dan pembelajaran', level: 2 });
  blocks.push(acts.length
    ? { type: 'table', header: ['Tahap', 'Aktiviti', 'Masa'], widths: [22, 63, 15],
      rows: acts.map((a) => [[TAHAP_AKTIVITI[a.stage]], [a.description || ''], [a.duration_minutes ? `${a.duration_minutes} minit` : '']]) }
    : { type: 'para', text: '—' });
  blocks.push({ type: 'heading', text: 'Bahan bantu mengajar', level: 2 });
  blocks.push(...(materials.length ? materials.map((m) => ({ type: 'para', text: `• ${m.description}` })) : [{ type: 'para', text: '—' }]));
  blocks.push({ type: 'heading', text: 'Refleksi', level: 2 });
  const ach = reflection && (reflection.pupils_achieved !== null || reflection.pupils_total !== null)
    ? `${reflection.pupils_achieved ?? '-'} / ${reflection.pupils_total ?? '-'} murid mencapai objektif.` : '';
  blocks.push({ type: 'para', text: [ach, reflection?.notes].filter(Boolean).join('\n') || '—' });
  if (reflection?.follow_up) blocks.push({ type: 'para', runs: [{ text: 'Tindakan susulan: ', bold: true }, { text: reflection.follow_up }] });
  return { landscape: false, title: doc.title, blocks };
}
