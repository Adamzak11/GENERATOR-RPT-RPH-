// Muat data RPT/RPH lengkap (digunakan oleh editor, halaman cetak dan eksport).
// RLS memastikan guru hanya boleh membaca dokumen sendiri.

export async function loadRpt(client, id) {
  const [docRes, weeksRes, eventsRes] = await Promise.all([
    client.from('rpt_documents').select(`id, title, academic_year, education_category, year_level, status, created_at, updated_at,
      subject_id, class_id, calendar_id,
      subjects(name, official_code), teacher_classes(name), academic_calendars(name, academic_year, state_group),
      curriculum_documents(title, version_label, issued_date, official_url), curriculum_pathways(name)`).eq('id', id).maybeSingle(),
    client.from('rpt_weekly_plans').select(`id, week_no, start_date, end_date, week_type, week_label, teacher_notes, curriculum_unit_id,
      curriculum_units(title, official_code, unit_type, page_ref),
      rpt_week_items(id, curriculum_item_id, snapshot_code, snapshot_text, snapshot_type, snapshot_page_ref, snapshot_version, sort_order,
        curriculum_items(curriculum_units(id, title, official_code)))`)
      .eq('rpt_id', id).order('week_no'),
    client.from('teacher_calendar_events').select('id, name, start_date, end_date, affects_teaching').eq('rpt_id', id).order('start_date'),
  ]);
  for (const r of [docRes, weeksRes, eventsRes]) if (r.error) throw r.error;
  if (!docRes.data) return null;
  for (const w of weeksRes.data) w.rpt_week_items.sort((a, b) => a.sort_order - b.sort_order);
  return { doc: docRes.data, weeks: weeksRes.data, events: eventsRes.data };
}

export async function loadRph(client, id) {
  const [docRes, linksRes, actRes, matRes, refRes] = await Promise.all([
    client.from('rph_documents').select(`id, title, lesson_date, start_time, end_time, template_type, status, objectives,
      success_criteria, adaptations, rpt_id, rpt_weekly_plan_id, class_id, subject_id, created_at, updated_at,
      subjects(name, official_code, education_category, year_level), teacher_classes(name), rpt_documents(title),
      rpt_weekly_plans(week_no, start_date, end_date)`).eq('id', id).maybeSingle(),
    client.from('rph_curriculum_links').select('id, curriculum_item_id, snapshot_code, snapshot_text, snapshot_type, snapshot_page_ref, snapshot_version, sort_order')
      .eq('rph_id', id).order('sort_order'),
    client.from('rph_activities').select('id, stage, description, duration_minutes, sort_order').eq('rph_id', id).order('sort_order'),
    client.from('rph_materials').select('id, description, sort_order').eq('rph_id', id).order('sort_order'),
    client.from('rph_reflections').select('id, pupils_achieved, pupils_total, notes, follow_up').eq('rph_id', id).maybeSingle(),
  ]);
  for (const r of [docRes, linksRes, actRes, matRes, refRes]) if (r.error) throw r.error;
  if (!docRes.data) return null;
  return { doc: docRes.data, links: linksRes.data, activities: actRes.data, materials: matRes.data, reflection: refRes.data };
}

/** Tajuk unit bagi satu minggu: semua unit yang dimiliki item minggu itu (subjek bahasa: beberapa kemahiran seminggu). */
export function weekUnits(w) {
  const label = (u) => [u.official_code, u.title].filter(Boolean).join(' ');
  const units = new Map();
  for (const it of w.rpt_week_items) {
    const u = it.curriculum_items?.curriculum_units;
    // DSKP berbilang komponen mengulang kod (cth. Asas 3M), jadi nama komponen diletakkan di hadapan.
    if (u && !units.has(u.id)) units.set(u.id, itemTag(it) && !isOptional(it) ? `${itemTag(it)}: ${label(u)}` : label(u));
  }
  return units.size ? [...units.values()] : w.curriculum_units ? [label(w.curriculum_units)] : [];
}

/** Komponen atau modul item, iaitu teks selepas ':' dalam jenisnya (cth. "Standard Pembelajaran: Matematik"), selain itu kosong. */
export const itemTag = (it) => /:\s*(.+)$/.exec(it.snapshot_type ?? '')?.[1] ?? '';
const isOptional = (it) => /pilihan sekolah/i.test(it.snapshot_type ?? '');

/** Tanda item dalam satu minggu RPT: hanya bila perlu, kerana lajur unit sudah menyebut komponennya. */
export function weekItemTag(it, w) {
  const mixed = new Set(w.rpt_week_items.map(itemTag)).size > 1;
  return isOptional(it) || mixed ? itemTag(it) : '';
}

/** Benar jika huruf pertama teks ialah tulisan Jawi/Arab (dipaparkan dari kanan ke kiri). */
export const isRtl = (s) => /^[^A-Za-z\u0590-\u08FF]*[\u0590-\u08FF]/.test(String(s ?? ''));

/** Nota sumber untuk dokumen yang dieksport. */
export function sourceNote(cd) {
  if (!cd) return 'Kandungan rasmi: rujuk Dokumen Kurikulum KPM yang disahkan.';
  const parts = [cd.title, cd.version_label ? `versi ${cd.version_label}` : '', cd.issued_date ? `bertarikh ${cd.issued_date}` : ''].filter(Boolean);
  return `Sumber kandungan rasmi: ${parts.join(', ')} (Kementerian Pendidikan Malaysia). Kandungan rasmi disalin tanpa pengubahsuaian.`;
}
