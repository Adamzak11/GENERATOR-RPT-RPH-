-- Ujian 8: data takwim rasmi 2027 (draf) — minggu, cuti, keterlihatan, dan RPT 44 minggu selepas diterbitkan
\set QUIET on
\ir ../data/takwim-2027.sql
\ir ../data/takwim-2027.sql
select tests.create_user('admin8@ujian.test', 'Admin 8') as uadm \gset
select tests.create_user('guru8@ujian.test', 'Guru 8') as ua \gset
insert into public.admin_users (user_id, role) values (:'uadm', 'super_admin');
select id as cala from public.academic_calendars where academic_year = 2027 and state_group like 'Kumpulan A%' \gset
select id as calb from public.academic_calendars where academic_year = 2027 and state_group like 'Kumpulan B%' \gset

select tests.eq((select count(*)::int from public.academic_calendars where academic_year = 2027 and source_document_id is not null and state_group like 'Kumpulan%'), 2, 'dua kalendar sahaja walaupun dijalankan dua kali');
select tests.eq((select count(*)::int from public.calendar_weeks where calendar_id = :'cala'), 44, 'Kumpulan A: 44 minggu');
select tests.eq((select count(*)::int from public.calendar_weeks where calendar_id = :'calb'), 44, 'Kumpulan B: 44 minggu');
select tests.ok((select min(start_date) = '2027-01-04' and max(end_date) = '2027-12-02' from public.calendar_weeks where calendar_id = :'cala'), 'Kumpulan A: 04.01 hingga 02.12');
select tests.ok((select min(start_date) = '2027-01-04' and max(end_date) = '2027-12-03' from public.calendar_weeks where calendar_id = :'calb'), 'Kumpulan B: 04.01 hingga 03.12');
select tests.eq((select count(*)::int from public.calendar_weeks w join public.calendar_events e on e.calendar_id = w.calendar_id and e.event_type = 'cuti_penggal'
  and e.start_date <= w.end_date and e.end_date >= w.start_date), 0, 'tiada minggu persekolahan bertindih dengan cuti penggal');
select tests.ok((select bool_and(status = 'draf') from public.academic_calendars where id in (:'cala', :'calb')), 'dimasukkan sebagai draf');

select tests.login(:'ua');
select tests.eq((select count(*)::int from public.academic_calendars where id in (:'cala', :'calb')), 0, 'guru tidak nampak kalendar draf');
select tests.logout();
select tests.throws('update public.academic_calendars set status = ''diterbitkan'' where id = ''' || :'calb' || '''', 'tidak boleh diterbitkan sebelum disahkan', 'takwim rasmi');

-- Simulasi semakan admin, kemudian jana RPT
select tests.setup_published_curriculum(:'uadm', 6) as cur \gset
select tests.login(:'uadm');
select source_document_id as doc from public.academic_calendars where id = :'calb' \gset
insert into public.curriculum_reviews (target_type, target_id, decision) values ('document', :'doc', 'lulus'), ('calendar', :'calb', 'lulus');
update public.curriculum_documents set status = 'disahkan' where id = :'doc';
update public.academic_calendars set status = 'diterbitkan' where id = :'calb';
select tests.login(:'ua');
select id as subj from public.subjects where status = 'disahkan' limit 1 \gset
select public.generate_rpt('RPT UJIAN 2027', :'subj', :'calb') as rpt \gset
select tests.eq((select count(*)::int from public.rpt_weekly_plans where rpt_id = :'rpt'), 44, 'RPT mempunyai 44 minggu');
select tests.eq((select string_agg(week_no::text, ',' order by week_no) from public.rpt_weekly_plans where rpt_id = :'rpt' and week_type = 'cuti'), '6,19', 'minggu cuti penuh Kumpulan B: 6 (TBC) dan 19 (Korban & Wesak)');
select tests.logout();
