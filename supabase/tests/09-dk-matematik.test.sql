-- Ujian 9: DK Matematik Tahun 1 (draf) bersama takwim 2027 sebenar: struktur, keterlihatan, jana RPT dan RPH
\set QUIET on
\ir ../data/takwim-2027.sql
\ir ../data/dk-matematik-tahun-1.sql
\ir ../data/dk-matematik-tahun-1.sql
select tests.create_user('admin9@ujian.test', 'Admin 9') as uadm \gset
select tests.create_user('guru9@ujian.test', 'Guru 9') as ua \gset
insert into public.admin_users (user_id, role) values (:'uadm', 'super_admin');
select id as subj, governing_document_id as doc from public.subjects where name = 'Matematik' and education_category = 'perdana' \gset
select id as cal, source_document_id as tdoc from public.academic_calendars where academic_year = 2027 and state_group like 'Kumpulan B%' \gset

select tests.eq((select count(*)::int from public.subjects where name = 'Matematik'), 1, 'satu subjek sahaja walaupun dijalankan dua kali');
select tests.eq((select count(*)::int from public.curriculum_units where subject_id = :'subj' and unit_type = 'Tajuk'), 7, '7 Tajuk');
select tests.eq((select count(*)::int from public.curriculum_units where subject_id = :'subj' and unit_type = 'Subtajuk' and parent_id is not null), 12, '12 Subtajuk berinduk');
select tests.eq((select count(*)::int from public.curriculum_items where document_id = :'doc'), 30, '30 Standard Pembelajaran');
select tests.eq((select count(distinct unit_id)::int from public.curriculum_items where document_id = :'doc'), 12, 'setiap Subtajuk mempunyai standard');
select tests.ok((select bool_and(status = 'draf') from public.curriculum_items where document_id = :'doc'), 'dimasukkan sebagai draf');

select tests.login(:'ua');
select tests.eq((select count(*)::int from public.curriculum_items where document_id = :'doc'), 0, 'guru tidak nampak standard draf');
select tests.logout();

-- Simulasi semakan dan penerbitan oleh admin
select tests.login(:'uadm');
insert into public.curriculum_reviews (target_type, target_id, decision)
  select 'document', x, 'lulus' from (values (:'doc'::uuid), (:'tdoc'::uuid)) v(x)
  union all select 'calendar', :'cal'::uuid, 'lulus' union all select 'subject', :'subj'::uuid, 'lulus'
  union all select 'unit', id, 'lulus' from public.curriculum_units where subject_id = :'subj'
  union all select 'item', id, 'lulus' from public.curriculum_items where document_id = :'doc';
update public.curriculum_documents set status = 'disahkan' where id in (:'doc', :'tdoc');
update public.subjects set status = 'disahkan' where id = :'subj';
update public.curriculum_units set status = 'diterbitkan' where subject_id = :'subj' and parent_id is null;
update public.curriculum_units set status = 'diterbitkan' where subject_id = :'subj' and parent_id is not null;
update public.curriculum_items set status = 'diterbitkan' where document_id = :'doc';
update public.academic_calendars set status = 'diterbitkan' where id = :'cal';

select tests.login(:'ua');
select public.generate_rpt('RPT Matematik Tahun 1', :'subj', :'cal') as rpt \gset
select tests.eq((select count(*)::int from public.rpt_weekly_plans where rpt_id = :'rpt' and week_type = 'persekolahan'), 42, '42 minggu mengajar');
select tests.eq((select count(*)::int from public.rpt_weekly_plans w where rpt_id = :'rpt' and week_type = 'persekolahan'
  and not exists (select 1 from public.rpt_week_items i where i.weekly_plan_id = w.id)), 0, 'tiada minggu mengajar tanpa kandungan');
select tests.eq((select count(distinct i.snapshot_code)::int from public.rpt_week_items i join public.rpt_weekly_plans w on w.id = i.weekly_plan_id where w.rpt_id = :'rpt'), 30, 'semua 30 standard diliputi');
select tests.ok((select bool_and(kod >= sebelum) from (select i.snapshot_code as kod, lag(i.snapshot_code, 1, '') over (order by w.week_no, i.sort_order) as sebelum
  from public.rpt_week_items i join public.rpt_weekly_plans w on w.id = i.weekly_plan_id where w.rpt_id = :'rpt') s), 'urutan DK dikekalkan');
select id as wk1 from public.rpt_weekly_plans where rpt_id = :'rpt' and week_no = 1 \gset
select public.generate_rph(:'wk1', '2027-01-05', 'RPH Matematik') as rph \gset
select tests.eq((select count(*)::int from public.rph_curriculum_links where rph_id = :'rph'), 1, 'RPH minggu 1 dipautkan kepada 1.1.1');
select tests.logout();

-- Kumpulan A (Kedah, Kelantan, Terengganu)
select id as cala from public.academic_calendars where academic_year = 2027 and state_group like 'Kumpulan A%' \gset
select tests.login(:'uadm');
insert into public.curriculum_reviews (target_type, target_id, decision) values ('calendar', :'cala', 'lulus');
update public.academic_calendars set status = 'diterbitkan' where id = :'cala';
select tests.login(:'ua');
select public.generate_rpt('RPT Matematik Kumpulan A', :'subj', :'cala') as rpta \gset
select tests.eq((select string_agg(week_no::text, ',' order by week_no) from public.rpt_weekly_plans where rpt_id = :'rpta' and week_type = 'cuti'), '6,19', 'Kumpulan A: minggu cuti penuh 6 dan 19');
select tests.eq((select count(distinct i.weekly_plan_id)::int from public.rpt_week_items i join public.rpt_weekly_plans w on w.id = i.weekly_plan_id where w.rpt_id = :'rpta'), 42, 'Kumpulan A: 42 minggu mengajar semuanya berisi');
select tests.eq((select count(distinct i.snapshot_code)::int from public.rpt_week_items i join public.rpt_weekly_plans w on w.id = i.weekly_plan_id where w.rpt_id = :'rpta'), 30, 'Kumpulan A: semua 30 standard diliputi');
select tests.logout();
