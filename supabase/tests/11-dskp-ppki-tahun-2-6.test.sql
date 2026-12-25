-- Ujian 11: DSKP KSSR Pendidikan Khas (Masalah Pembelajaran) Tahun 2 hingga 6: struktur, keterlihatan, agihan RPT dan RPH
\set QUIET on
\ir ../data/takwim-2027.sql
\ir ../data/dskp-ppki-tahun-2.sql
\ir ../data/dskp-ppki-tahun-2.sql
\ir ../data/dskp-ppki-tahun-3.sql
\ir ../data/dskp-ppki-tahun-4.sql
\ir ../data/dskp-ppki-tahun-5.sql
\ir ../data/dskp-ppki-tahun-6.sql
select tests.create_user('admin11@ujian.test', 'Admin 11') as uadm \gset
select tests.create_user('guru11@ujian.test', 'Guru 11') as ua \gset
insert into public.admin_users (user_id, role) values (:'uadm', 'super_admin');
update public.subscription_plans set rpt_quota = 200, daily_doc_limit = 300 where rpt_quota is not null; -- ujian ini menjana 96 RPT

create temp table d11 as
select s.id, s.name, s.year_level as tahun, s.agihan, s.governing_document_id as doc from public.subjects s where s.education_category = 'ppki';
grant select on d11 to authenticated;

select tests.eq((select string_agg(x.t || '=' || x.n || '/' || x.i, '; ' order by x.t) from (
    select d.tahun t, count(*) n, sum((select count(*) from public.curriculum_items i where i.document_id = d.doc)) i from d11 d group by 1) x),
  '2=6/294; 3=6/328; 4=12/589; 5=12/697; 6=12/683', 'bilangan subjek/standard setiap tahun (muatan dua kali tidak menggandakan)');
select tests.eq((select count(*)::int from public.curriculum_units u join d11 d on d.id = u.subject_id
  where not exists (select 1 from public.curriculum_items i where i.unit_id = u.id) and not exists (select 1 from public.curriculum_units c where c.parent_id = u.id)), 0, 'tiada unit kosong');
select tests.eq((select count(*)::int from public.curriculum_items i join public.curriculum_units u on u.id = i.unit_id where u.document_id <> i.document_id or u.unit_type <> 'Standard Kandungan'), 0, 'setiap standard di bawah Standard Kandungan dokumennya sendiri');
select tests.eq((select count(*)::int from public.curriculum_units c join public.curriculum_units p on p.id = c.parent_id where p.sort_order >= c.sort_order or p.subject_id <> c.subject_id), 0, 'unit induk mendahului anaknya dalam subjek sama');
select tests.eq((select string_agg(x.k, ', ' order by x.k) from (select d.tahun || ' ' || d.name || ' ' || i.official_code k from public.curriculum_items i join d11 d on d.doc = i.document_id
  where i.official_code is not null group by d.tahun, d.name, i.unit_id, i.official_code having count(*) > 1) x),
  '3 Pendidikan Islam (Pendidikan Khas) 5.2.2, 3 Pengurusan Kehidupan (Pendidikan Khas) 4.1.3', 'kod berulang dalam satu Standard Kandungan hanya dua, seperti dicetak');
select tests.eq((select count(*)::int from public.curriculum_items where official_text ~ '[\uf000-\uf8ff\ufb50-\ufefc]' or official_text <> btrim(official_text)), 0, 'tiada aksara rosak dalam teks');
select tests.eq((select string_agg(distinct i.item_type, '|' order by i.item_type) from public.curriculum_items i join d11 d on d.doc = i.document_id where d.name like 'Asas 3M%'),
  'Standard Pembelajaran: Bahasa Inggeris|Standard Pembelajaran: Bahasa Melayu|Standard Pembelajaran: Matematik', 'Asas 3M menamakan tiga komponen');

select tests.eq((select string_agg(i.official_text, '|') from public.curriculum_items i join public.curriculum_units u on u.id = i.unit_id where u.title = 'Memerihalkan mengenai jiran' and i.official_code = '4.1.2'),
  'Bercerita tentang maklumat jiran', 'kod silap cetak dipautkan mengikut halaman, bukan nombor kod');

select tests.login(:'ua');
select tests.eq((select count(*)::int from public.curriculum_items), 0, 'guru tidak nampak standard draf');
select tests.logout();

select tests.login(:'uadm');
insert into public.curriculum_reviews (target_type, target_id, decision)
  select 'document', doc, 'lulus' from d11 union all select 'subject', id, 'lulus' from d11
  union all select 'document', source_document_id, 'lulus' from (select distinct source_document_id from public.academic_calendars where academic_year = 2027 and source_document_id is not null) c
  union all select 'calendar', id, 'lulus' from public.academic_calendars where academic_year = 2027
  union all select 'unit', u.id, 'lulus' from public.curriculum_units u join d11 d on d.id = u.subject_id
  union all select 'item', i.id, 'lulus' from public.curriculum_items i join d11 d on d.doc = i.document_id;
update public.curriculum_documents set status = 'disahkan' where id in (select doc from d11) or id in (select source_document_id from public.academic_calendars where academic_year = 2027);
update public.subjects set status = 'disahkan' where id in (select id from d11);
do $$ begin -- unit diterbitkan mengikut aras, induk dahulu
  loop
    update public.curriculum_units c set status = 'diterbitkan' where c.status = 'draf'
      and (c.parent_id is null or exists (select 1 from public.curriculum_units p where p.id = c.parent_id and p.status = 'diterbitkan'));
    exit when not found;
  end loop;
end $$;
update public.curriculum_items set status = 'diterbitkan' where document_id in (select doc from d11);
update public.academic_calendars set status = 'diterbitkan' where academic_year = 2027 and source_document_id is not null;

select tests.login(:'ua');
create temp table rpt11 as
select d.name, d.tahun, d.agihan, d.doc, c.state_group, public.generate_rpt('RPT ' || left(d.name, 40), d.id, c.id) as rpt
  from d11 d cross join public.academic_calendars c where c.academic_year = 2027 and c.status = 'diterbitkan' and c.source_document_id is not null;
create temp view wk11 as select r.name, r.tahun, r.agihan, r.rpt, w.id as wid, w.week_no,
    (select count(*) from public.rpt_week_items i where i.weekly_plan_id = w.id) as n,
    (select count(distinct i.snapshot_type) from public.rpt_week_items i where i.weekly_plan_id = w.id) as jenis
  from rpt11 r join public.rpt_weekly_plans w on w.rpt_id = r.rpt where w.week_type = 'persekolahan';
select tests.eq((select count(*)::int from rpt11), 96, '48 subjek x 2 kalendar dijana');
select tests.ok((select bool_and(n > 0) and count(*) = 4032 from wk11), 'semua 42 minggu mengajar berisi bagi setiap RPT');
select tests.ok((select bool_and((select count(distinct i.curriculum_item_id) from public.rpt_week_items i join public.rpt_weekly_plans w on w.id = i.weekly_plan_id where w.rpt_id = r.rpt)
  = (select count(*) from public.curriculum_items ci where ci.document_id = r.doc)) from rpt11 r), 'semua standard diliputi dalam setiap RPT');
select tests.ok((select bool_and(jenis = 3) from wk11 where name like 'Asas 3M%'), 'Asas 3M: ketiga-tiga komponen setiap minggu');
select tests.ok((select bool_and(jenis = 2) from wk11 where name like 'Pengurusan Kehidupan%' or name like 'Pendidikan Seni Kreatif%'), 'Pengurusan Kehidupan dan Seni Kreatif: dua komponen setiap minggu');
select tests.ok((select bool_and(exists (select 1 from public.rpt_week_items i where i.weekly_plan_id = w.wid and i.snapshot_type like '%: Pendidikan Kesihatan')) from wk11 w where w.name like 'Pendidikan Jasmani dan%'), 'PJPK: Pendidikan Kesihatan ada setiap minggu');
select tests.ok((select bool_and(turutan >= sebelum) from (select ci.sort_order turutan, lag(ci.sort_order, 1, 0) over (partition by w.rpt order by w.week_no, i.sort_order) sebelum
  from wk11 w join public.rpt_week_items i on i.weekly_plan_id = w.wid join public.curriculum_items ci on ci.id = i.curriculum_item_id where w.agihan = 'berturutan') s), 'urutan DSKP dikekalkan bagi subjek berturutan');
select wid as wk1 from wk11 where name like 'Asas 3M%' and tahun = 2 and week_no = 1 limit 1 \gset
select public.generate_rph(:'wk1', '2027-01-05', 'RPH Asas 3M') as rph \gset
select tests.eq((select template_type || ':' || (select string_agg(snapshot_type || ' ' || snapshot_code, ',' order by sort_order) from public.rph_curriculum_links where rph_id = d.id) from public.rph_documents d where id = :'rph'),
  'ppki:Standard Pembelajaran: Bahasa Melayu 1.1.1,Standard Pembelajaran: Bahasa Inggeris 1.1.1,Standard Pembelajaran: Matematik 1.1.1', 'RPH Asas 3M membezakan komponen yang berkongsi kod');
select tests.logout();
