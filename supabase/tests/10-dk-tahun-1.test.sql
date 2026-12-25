-- Ujian 10: DK Tahun 1 lain (BM, BI, Alam dan Manusia, PJ, Pendidikan Islam, Pendidikan Moral, dan sembilan DK Pendidikan Khas): struktur, keterlihatan, agihan RPT dan RPH
\set QUIET on
\ir ../data/takwim-2027.sql
\ir ../data/dk-bahasa-melayu-sk-tahun-1.sql
\ir ../data/dk-bahasa-melayu-sk-tahun-1.sql
\ir ../data/dk-bahasa-inggeris-sk-tahun-1.sql
\ir ../data/dk-alam-dan-manusia-tahun-1.sql
\ir ../data/dk-pendidikan-jasmani-tahun-1.sql
\ir ../data/dk-pendidikan-jasmani-tahun-1.sql
\ir ../data/dk-bahasa-inggeris-pendidikan-khas-tahun-1.sql
\ir ../data/dk-pendidikan-moral-tahun-1.sql
\ir ../data/dk-pendidikan-moral-tahun-1.sql
\ir ../data/dk-pendidikan-islam-tahun-1.sql
\ir ../data/dk-pendidikan-islam-tahun-1.sql
\ir ../data/dk-pendidikan-islam-pendidikan-khas-tahun-1.sql
\ir ../data/dk-bahasa-melayu-pendidikan-khas-tahun-1.sql
\ir ../data/dk-matematik-pendidikan-khas-tahun-1.sql
\ir ../data/dk-alam-dan-manusia-pendidikan-khas-tahun-1.sql
\ir ../data/dk-pendidikan-jasmani-pendidikan-khas-tahun-1.sql
\ir ../data/dk-pendidikan-moral-pendidikan-khas-tahun-1.sql
\ir ../data/dk-pendidikan-moral-pendidikan-khas-tahun-1.sql
\ir ../data/dk-pengurusan-kehidupan-pendidikan-khas-tahun-1.sql
\ir ../data/dk-pendidikan-asas-individu-ketidakupayaan-penglihatan-tahun-1.sql
select tests.create_user('admin10@ujian.test', 'Admin 10') as uadm \gset
select tests.create_user('guru10@ujian.test', 'Guru 10') as ua \gset
insert into public.admin_users (user_id, role) values (:'uadm', 'super_admin');
update public.subscription_plans set rpt_quota = 50, daily_doc_limit = 100 where rpt_quota is not null; -- ujian ini menjana 30 RPT

create temp table dk10 as
select s.id, s.name, s.education_category as kat, s.agihan, s.governing_document_id as doc from public.subjects s
 where s.name in ('Bahasa Melayu', 'Bahasa Inggeris', 'Alam dan Manusia: Pembelajaran Bersepadu', 'Pendidikan Jasmani', 'Pendidikan Moral', 'Pendidikan Islam')
    or s.education_category = 'ppki';
grant select on dk10 to authenticated;

select tests.eq((select string_agg(d.name || '=' || (select count(*) from public.curriculum_units u where u.subject_id = d.id and u.parent_id is null)
    || '/' || (select count(*) from public.curriculum_units u where u.subject_id = d.id and u.parent_id is not null)
    || '/' || (select count(*) from public.curriculum_items i where i.document_id = d.doc), '; ' order by d.name) from dk10 d),
  'Alam dan Manusia: Pembelajaran Bersepadu=6/8/83; Alam dan Manusia: Pembelajaran Bersepadu (Pendidikan Khas)=6/8/65; Bahasa Inggeris=4/13/24; Bahasa Inggeris (Pendidikan Khas)=4/9/21; Bahasa Melayu=4/9/26; Bahasa Melayu (Pendidikan Khas)=4/4/14; Matematik (Pendidikan Khas)=4/8/20; Pendidikan Asas Individu Ketidakupayaan Penglihatan=6/12/52; Pendidikan Islam=7/9/24; Pendidikan Islam (Pendidikan Khas)=6/8/31; Pendidikan Jasmani=4/7/167; Pendidikan Jasmani (Pendidikan Khas)=4/7/107; Pendidikan Moral=5/19/57; Pendidikan Moral (Pendidikan Khas)=3/8/19; Pengurusan Kehidupan (Pendidikan Khas)=5/10/45',
  'bilangan unit utama/sub-unit/standard setiap DK');
select tests.ok((select count(*) = 9 and bool_and(name like '%(Pendidikan Khas)' or name = 'Pendidikan Asas Individu Ketidakupayaan Penglihatan') from dk10 where kat = 'ppki'), 'sembilan DK Pendidikan Khas dalam kategori PPKI');
select tests.eq((select count(*)::int from dk10 where kat = 'perdana' and name like '%Khas%'), 0, 'tiada DK Pendidikan Khas dalam Kelas Perdana');
select tests.eq((select count(*)::int from public.curriculum_items i join dk10 d on d.doc = i.document_id where i.official_text ilike 'No Learning Standard%'), 0, 'baris "No Learning Standard" tidak dimasukkan');
select tests.eq((select count(*)::int from public.curriculum_items i join dk10 d on d.doc = i.document_id where i.item_type like '%(pilihan sekolah)'), 17, '17 standard PJ (9 perdana, 8 PPKI) ditanda pilihan sekolah');
select tests.eq((select string_agg(x.name || ' ' || x.official_code, ',' order by x.official_code) from (select d.name, i.official_code from public.curriculum_items i join dk10 d on d.doc = i.document_id group by 1, 2 having count(*) > 1) x),
  'Pendidikan Moral (Pendidikan Khas) 2.1.1,Pendidikan Moral (Pendidikan Khas) 2.1.2', 'kod berulang hanya di Moral PPKI, seperti dicetak dalam DK (ms. 24)');
select tests.eq((select string_agg(i.official_text, '|' order by i.sort_order) from public.curriculum_items i join public.curriculum_units u on u.id = i.unit_id join dk10 d on d.id = u.subject_id where d.name = 'Pendidikan Moral (Pendidikan Khas)' and u.official_code = '2.2'),
  'Menyatakan cara menyayangi ahli keluarga.|Menunjukkan cara menyayangi ahli keluarga.', 'standard 2.2 Moral PPKI dipautkan ke subbidang yang betul');

select tests.login(:'ua');
select tests.eq((select count(*)::int from public.curriculum_items i join dk10 d on d.doc = i.document_id), 0, 'guru tidak nampak standard draf');
select tests.logout();

select tests.login(:'uadm');
insert into public.curriculum_reviews (target_type, target_id, decision)
  select 'document', doc, 'lulus' from dk10 union all select 'subject', id, 'lulus' from dk10
  union all select 'document', source_document_id, 'lulus' from (select distinct source_document_id from public.academic_calendars where academic_year = 2027 and source_document_id is not null) c
  union all select 'calendar', id, 'lulus' from public.academic_calendars where academic_year = 2027
  union all select 'unit', u.id, 'lulus' from public.curriculum_units u join dk10 d on d.id = u.subject_id
  union all select 'item', i.id, 'lulus' from public.curriculum_items i join dk10 d on d.doc = i.document_id;
update public.curriculum_documents set status = 'disahkan' where id in (select doc from dk10) or id in (select source_document_id from public.academic_calendars where academic_year = 2027);
update public.subjects set status = 'disahkan' where id in (select id from dk10);
update public.curriculum_units set status = 'diterbitkan' where subject_id in (select id from dk10) and parent_id is null;
update public.curriculum_units set status = 'diterbitkan' where subject_id in (select id from dk10) and parent_id is not null;
update public.curriculum_items set status = 'diterbitkan' where document_id in (select doc from dk10);
update public.academic_calendars set status = 'diterbitkan' where academic_year = 2027 and source_document_id is not null;

select tests.login(:'ua');
create temp table rpt10 as
select d.name, d.agihan, d.doc, c.state_group, public.generate_rpt('RPT ' || left(d.name, 40), d.id, c.id) as rpt
  from dk10 d cross join public.academic_calendars c where c.academic_year = 2027 and c.status = 'diterbitkan' and c.source_document_id is not null;
create temp view wk10 as select r.name, r.agihan, r.state_group, r.rpt, w.id as wid, w.week_no,
    (select count(*) from public.rpt_week_items i where i.weekly_plan_id = w.id) as n,
    (select count(distinct split_part(regexp_replace(i.snapshot_code, '^[PKA]', ''), '.', 1)) from public.rpt_week_items i where i.weekly_plan_id = w.id) as bidang
  from rpt10 r join public.rpt_weekly_plans w on w.rpt_id = r.rpt where w.week_type = 'persekolahan';
select tests.eq((select count(*)::int from rpt10), 30, '15 subjek x 2 kalendar dijana');
select tests.ok((select bool_and(n > 0) and count(*) = 1260 from wk10), 'semua 42 minggu mengajar berisi bagi setiap RPT');
select tests.ok((select bool_and((select count(distinct i.curriculum_item_id) from public.rpt_week_items i join public.rpt_weekly_plans w on w.id = i.weekly_plan_id where w.rpt_id = r.rpt)
  = (select count(*) from public.curriculum_items ci where ci.document_id = r.doc)) from rpt10 r), 'semua standard diliputi dalam setiap RPT');
select tests.ok((select bool_and(n = 4 and bidang = 4) from wk10 where agihan = 'selari'), 'subjek bahasa: empat kemahiran setiap minggu');
select tests.ok((select bool_and(n between 1 and 2) from wk10 where name like 'Alam%'), 'Alam dan Manusia: 1-2 standard seminggu');
select tests.ok((select bool_and(n between 1 and 2) from wk10 where name like 'Pendidikan Moral' or name like 'Pendidikan Islam%'), 'Pendidikan Moral dan Pendidikan Islam: 1-2 standard seminggu');
select tests.ok((select bool_and(i.official_text ~ '^[\u0621-\u06ff]') and bool_and(i.official_text !~ '(هللا|اإل|الجاللة|سالم|صالة)') from public.curriculum_items i join dk10 d on d.doc = i.document_id where d.name = 'Pendidikan Islam'),
  'Pendidikan Islam: standard kekal dalam Jawi, tiada ligatur terbalik daripada PDF');
select tests.ok((select bool_and(n between 3 and 4) from wk10 where name = 'Pendidikan Jasmani'), 'PJ: 3-4 standard seminggu');
select tests.eq((select string_agg(distinct i.snapshot_code, ',' order by i.snapshot_code) from wk10 w join public.rpt_week_items i on i.weekly_plan_id = w.wid
  where w.name = 'Bahasa Melayu' and w.week_no = 1), '1.1.1,2.1.1,3.1.1,4.1.1', 'BM minggu 1 bermula dengan standard pertama setiap kemahiran');
select tests.ok((select bool_and(kod >= sebelum) from (select split_part(i.snapshot_code, '.', 1) j, i.snapshot_code kod, lag(i.snapshot_code, 1, '') over (partition by w.rpt, split_part(i.snapshot_code, '.', 1) order by w.week_no, i.sort_order) sebelum
  from wk10 w join public.rpt_week_items i on i.weekly_plan_id = w.wid where w.agihan = 'selari') s), 'urutan DK dikekalkan dalam setiap kemahiran');
select wid as wk1 from wk10 where name = 'Bahasa Inggeris (Pendidikan Khas)' and week_no = 1 limit 1 \gset
select public.generate_rph(:'wk1', '2027-01-05', 'RPH BI PPKI') as rph \gset
select tests.eq((select template_type || ':' || (select count(*) from public.rph_curriculum_links where rph_id = d.id) from public.rph_documents d where id = :'rph'), 'ppki:4', 'RPH PPKI dipautkan kepada empat kemahiran');
select tests.logout();
