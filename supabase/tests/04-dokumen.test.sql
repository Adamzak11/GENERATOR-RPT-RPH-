-- Ujian 4: Penjanaan RPT/RPH, sempadan akses guru, kuota
\set QUIET on
select tests.create_user('admin@ujian.test', 'Admin') as uadm \gset
select tests.create_user('guru.a@ujian.test', 'Guru A') as ua \gset
select tests.create_user('guru.b@ujian.test', 'Guru B') as ub \gset
insert into public.admin_users (user_id, role) values (:'uadm', 'super_admin');
select tests.setup_published_curriculum(:'uadm', 6) as cur \gset
select (:'cur'::jsonb ->> 'subject') as subj, (:'cur'::jsonb ->> 'calendar') as cal \gset

-- Subjek belum disahkan: penjanaan disekat.
insert into public.subjects (education_category, year_level, name) values ('perdana', 1, 'SUBJEK BELUM SAH') returning id as subj_unver \gset

select tests.login(:'ua');
select tests.throws(format('select public.generate_rpt(''RPT Ujian'', %L, %L)', :'subj_unver', :'cal'),
  'penjanaan disekat untuk subjek tanpa DK disahkan', 'KURIKULUM_BELUM_DISAHKAN');

-- Jana RPT
select public.generate_rpt('RPT Ujian A', :'subj', :'cal', null,
  '[{"name":"Hari Sukan","start_date":"2027-02-08","end_date":"2027-02-12"}]') as rpt \gset
select tests.eq((select count(*)::int from public.rpt_weekly_plans where rpt_id = :'rpt'), 6, 'semua 6 minggu kalendar dicipta');
select tests.eq((select week_type from public.rpt_weekly_plans where rpt_id = :'rpt' and week_no = 3), 'cuti', 'minggu 3 ditanda cuti (cuti penggal)');
select tests.eq((select week_type from public.rpt_weekly_plans where rpt_id = :'rpt' and week_no = 5), 'cuti', 'minggu 5 ditanda cuti (bukan minggu sekolah)');
select tests.eq((select week_type from public.rpt_weekly_plans where rpt_id = :'rpt' and week_no = 6), 'acara', 'minggu 6 ditanda acara sekolah guru');
select tests.eq((select count(*)::int from public.rpt_week_items wi join public.rpt_weekly_plans w on w.id = wi.weekly_plan_id
                  where w.rpt_id = :'rpt' and w.week_type <> 'persekolahan'), 0, 'tiada kandungan pada minggu cuti/acara');
select tests.eq((select count(*)::int from public.rpt_week_items wi join public.rpt_weekly_plans w on w.id = wi.weekly_plan_id
                  where w.rpt_id = :'rpt'), 6, 'semua 6 item diagihkan');
select tests.eq((select count(distinct wi.weekly_plan_id)::int from public.rpt_week_items wi join public.rpt_weekly_plans w on w.id = wi.weekly_plan_id
                  where w.rpt_id = :'rpt'), 3, 'item diagihkan ke 3 minggu persekolahan');
select tests.eq((select string_agg(wi.snapshot_code, ',' order by wi.sort_order) from public.rpt_week_items wi
                  join public.rpt_weekly_plans w on w.id = wi.weekly_plan_id where w.rpt_id = :'rpt'),
  'UJ1,UJ2,UJ3,UJ4,UJ5,UJ6', 'susunan item dikekalkan');
select tests.eq((select snapshot_text from public.rpt_week_items where snapshot_code = 'UJ1'), 'TEKS UJIAN 1', 'teks rasmi disalin tepat');

-- Guru tidak boleh memalsukan teks rasmi.
update public.rpt_week_items set snapshot_text = 'TEKS PALSU' where snapshot_code = 'UJ1';
select tests.eq((select snapshot_text from public.rpt_week_items where snapshot_code = 'UJ1'), 'TEKS UJIAN 1', 'salinan teks rasmi tidak boleh diubah guru');
select tests.lives(format('update public.rpt_weekly_plans set teacher_notes = ''Nota saya'' where rpt_id = %L and week_no = 1', :'rpt'),
  'guru boleh menulis nota sendiri');

-- Jana RPH daripada minggu 1
select id as wk1 from public.rpt_weekly_plans where rpt_id = :'rpt' and week_no = 1 \gset
select public.generate_rph(:'wk1', '2027-01-05', 'RPH Ujian') as rph \gset
select tests.eq((select count(*)::int from public.rph_curriculum_links where rph_id = :'rph'),
  (select count(*)::int from public.rpt_week_items where weekly_plan_id = :'wk1'), 'RPH dipautkan kepada kandungan minggu RPT');
insert into public.rph_activities (rph_id, stage, description) values (:'rph', 'permulaan', 'Aktiviti guru');
insert into public.rph_materials (rph_id, description) values (:'rph', 'Kad gambar');
insert into public.rph_reflections (rph_id, pupils_achieved, pupils_total, notes) values (:'rph', 20, 25, 'Baik');
select public.duplicate_rph(:'rph', '2027-01-06') as rph2 \gset
select tests.eq((select count(*)::int from public.rph_activities where rph_id = :'rph2'), 1, 'salinan RPH menyalin aktiviti');
select tests.eq((select count(*)::int from public.rph_reflections where rph_id = :'rph2'), 0, 'salinan RPH tidak menyalin refleksi');
select tests.logout();

-- Guru B: tiada akses langsung kepada dokumen guru A.
select tests.login(:'ub');
select tests.eq((select count(*)::int from public.rpt_documents), 0, 'guru B tidak nampak RPT guru A');
select tests.eq((select count(*)::int from public.rpt_weekly_plans), 0, 'guru B tidak nampak minggu RPT guru A');
select tests.eq((select count(*)::int from public.rpt_week_items), 0, 'guru B tidak nampak item RPT guru A');
select tests.eq((select count(*)::int from public.rph_documents), 0, 'guru B tidak nampak RPH guru A');
select tests.eq((select count(*)::int from public.rph_activities), 0, 'guru B tidak nampak aktiviti RPH guru A');
select tests.eq((select count(*)::int from public.teacher_calendar_events), 0, 'guru B tidak nampak acara guru A');
select tests.eq(tests.affected(format('update public.rpt_documents set title = ''Diceroboh'' where id = %L', :'rpt')), 0, 'guru B tidak boleh mengubah RPT guru A');
select tests.eq(tests.affected(format('delete from public.rpt_documents where id = %L', :'rpt')), 0, 'guru B tidak boleh memadam RPT guru A');
select tests.eq(tests.affected(format('delete from public.rph_documents where id = %L', :'rph')), 0, 'guru B tidak boleh memadam RPH guru A');
select tests.throws(format('insert into public.rpt_weekly_plans (rpt_id, week_no, start_date, end_date) values (%L, 50, ''2027-01-01'', ''2027-01-02'')', :'rpt'),
  'guru B tidak boleh menambah minggu ke RPT guru A', 'foreign key|violates');
select tests.throws(format('insert into public.rpt_weekly_plans (rpt_id, owner_id, week_no, start_date, end_date) values (%L, %L, 50, ''2027-01-01'', ''2027-01-02'')', :'rpt', :'ua'),
  'guru B tidak boleh menyamar sebagai guru A', 'row-level security');
select tests.throws(format('insert into public.rph_activities (rph_id, stage) values (%L, ''penutup'')', :'rph'),
  'guru B tidak boleh menambah aktiviti ke RPH guru A', 'foreign key|violates');
select tests.throws(format('select public.generate_rph(%L, ''2027-01-05'', ''Curi'')', :'wk1'),
  'guru B tidak boleh menjana RPH daripada RPT guru A', 'tidak dijumpai');
select tests.throws(format('select public.duplicate_rpt(%L)', :'rpt'),
  'guru B tidak boleh menyalin RPT guru A', 'tidak dijumpai');
select tests.logout();

-- Admin juga TIDAK membaca kandungan dokumen guru (privasi).
select tests.login(:'uadm');
select tests.eq((select count(*)::int from public.rpt_documents), 0, 'admin tidak membaca RPT guru secara terus');
select tests.logout();

-- Kuota PERCUMA: 3 RPT setahun. Guru A sudah guna 1.
select tests.login(:'ua');
select public.duplicate_rpt(:'rpt') as rpt_copy \gset
select tests.lives(format('select public.generate_rpt(''RPT 3'', %L, %L)', :'subj', :'cal'), 'RPT ketiga dibenarkan');
select tests.throws(format('select public.generate_rpt(''RPT 4'', %L, %L)', :'subj', :'cal'),
  'RPT keempat ditolak (kuota PERCUMA)', 'KUOTA_HABIS');
-- Padam dan cipta semula tidak memintas kuota.
delete from public.rpt_documents where id = :'rpt_copy';
select tests.throws(format('select public.generate_rpt(''RPT 4'', %L, %L)', :'subj', :'cal'),
  'memadam dokumen tidak memulihkan kuota', 'KUOTA_HABIS');
select tests.eq((public.my_subscription() ->> 'rpt_used')::int, 3, 'penggunaan RPT dikira 3');
select tests.logout();

-- Memadam RPT tidak memadam RPH (pautan dikosongkan).
select tests.login(:'ua');
delete from public.rpt_documents where id = :'rpt';
select tests.eq((select rpt_id from public.rph_documents where id = :'rph'), null::uuid, 'RPH kekal, pautan RPT dikosongkan');
select tests.logout();

-- PRO: tiada had tahunan, tetapi had harian penggunaan wajar dikuatkuasakan.
update public.profiles set pro_expires_at = now() + interval '1 year' where id = :'ua';
update public.subscription_plans set daily_doc_limit = 6 where code = 'pro';
select tests.login(:'ua');
select tests.lives(format('select public.generate_rpt(''RPT PRO'', %L, %L)', :'subj', :'cal'), 'guru PRO boleh melepasi kuota PERCUMA');
select tests.throws(format('select public.generate_rpt(''RPT PRO 2'', %L, %L)', :'subj', :'cal'),
  'had harian penggunaan wajar dikuatkuasakan', 'HAD_HARIAN');
select tests.logout();

-- Akaun digantung tidak boleh mencipta dokumen.
update public.profiles set is_suspended = true where id = :'ub';
select tests.login(:'ub');
select tests.throws(format('select public.generate_rpt(''RPT B'', %L, %L)', :'subj', :'cal'),
  'akaun digantung tidak boleh menjana dokumen', 'row-level security');
select tests.logout();
