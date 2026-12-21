-- Ujian 3: Aliran semakan & penerbitan kurikulum
\set QUIET on
select tests.create_user('admin@ujian.test', 'Admin') as uadm \gset
select tests.create_user('admin2@ujian.test', 'Admin 2') as uadm2 \gset
select tests.create_user('guru.a@ujian.test', 'Guru A') as ua \gset
insert into public.admin_users (user_id, role) values (:'uadm', 'curriculum_admin'), (:'uadm2', 'curriculum_admin');

-- Guru tidak boleh menulis data kurikulum.
select tests.login(:'ua');
select tests.throws('insert into public.curriculum_sources (name, issuing_body) values (''Palsu'', ''Palsu'')',
  'guru TIDAK boleh menambah sumber kurikulum', 'row-level security');
select tests.logout();

-- Admin memasukkan dokumen + kandungan draf.
select tests.login(:'uadm');
insert into public.curriculum_sources (name, issuing_body) values ('SUMBER UJIAN', 'UJIAN') returning id as src \gset
insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels)
  values (:'src', 'DOKUMEN UJIAN', 'dokumen_kurikulum', 'perdana', '{1}') returning id as doc \gset

select tests.throws(format('update public.curriculum_documents set status = ''disahkan'' where id = %L', :'doc'),
  'dokumen tanpa fail/pautan tidak boleh disahkan', 'fail sumber atau pautan');
update public.curriculum_documents set official_url = 'https://contoh.test/dk.pdf' where id = :'doc';
select tests.throws(format('update public.curriculum_documents set status = ''disahkan'' where id = %L', :'doc'),
  'dokumen tidak boleh disahkan tanpa semakan lulus', 'SEMAKAN_DIPERLUKAN');
insert into public.curriculum_reviews (target_type, target_id, decision) values ('document', :'doc', 'lulus');
select tests.lives(format('update public.curriculum_documents set status = ''disahkan'' where id = %L', :'doc'),
  'dokumen disahkan selepas semakan lulus');
select tests.eq((select verified_by from public.curriculum_documents where id = :'doc'), :'uadm'::uuid, 'pengesah direkod');
select tests.throws(format('update public.curriculum_documents set title = ''Diubah'' where id = %L', :'doc'),
  'dokumen disahkan tidak boleh diubah', 'tidak boleh diubah');

insert into public.subjects (education_category, year_level, name, governing_document_id)
  values ('perdana', 1, 'SUBJEK UJIAN', :'doc') returning id as subj \gset
select tests.throws('insert into public.subjects (education_category, year_level, name) values (''perdana'', 2, ''Tahun 2'')',
  'Kelas Perdana selain Tahun 1 ditolak (skop V1)', 'check');
insert into public.curriculum_units (subject_id, document_id, unit_type, title) values (:'subj', :'doc', 'Unit', 'UNIT UJIAN') returning id as unit \gset
insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text)
  values (:'unit', :'doc', 'Item', 'UJ1', 'TEKS UJIAN ASAL') returning id as item \gset
select tests.throws(format('update public.curriculum_items set status = ''diterbitkan'' where id = %L', :'item'),
  'item tidak boleh diterbitkan tanpa semakan', 'SEMAKAN_DIPERLUKAN');
select tests.throws('insert into public.curriculum_reviews (target_type, target_id, reviewer_id, decision) values (''item'', gen_random_uuid(), gen_random_uuid(), ''lulus'')',
  'semakan tidak boleh dibuat atas nama orang lain', 'row-level security');
select tests.logout();

-- Guru tidak nampak draf.
select tests.login(:'ua');
select tests.eq((select count(*)::int from public.curriculum_items), 0, 'guru tidak nampak item draf');
select tests.eq((select count(*)::int from public.curriculum_units), 0, 'guru tidak nampak unit draf');
select tests.eq((select status from public.subjects where id = :'subj'), 'belum_disahkan', 'guru nampak subjek berlabel belum disahkan');
select tests.eq(public.subject_generation_ready(:'subj'), false, 'subjek belum sedia untuk penjanaan');
select tests.logout();

-- Peraturan dua orang
update public.system_settings set value = 'true' where key = 'require_two_person_review';
select tests.login(:'uadm');
insert into public.curriculum_reviews (target_type, target_id, decision) values ('item', :'item', 'lulus');
select tests.throws(format('update public.curriculum_items set status = ''diterbitkan'' where id = %L', :'item'),
  'dua-orang: pemasuk data tidak boleh meluluskan kandungan sendiri', 'berbeza');
select tests.logout();
select tests.login(:'uadm2');
insert into public.curriculum_reviews (target_type, target_id, decision) values ('item', :'item', 'lulus'), ('unit', :'unit', 'lulus'), ('subject', :'subj', 'lulus');
select tests.lives(format('update public.curriculum_items set status = ''diterbitkan'' where id = %L', :'item'), 'penyemak kedua boleh menerbitkan item');
select tests.lives(format('update public.curriculum_units set status = ''diterbitkan'' where id = %L', :'unit'), 'unit diterbitkan');
select tests.lives(format('update public.subjects set status = ''disahkan'' where id = %L', :'subj'), 'subjek disahkan');

-- Kandungan diterbitkan tidak boleh diedit atau dipadam.
select tests.throws(format('update public.curriculum_items set official_text = ''TEKS DIUBAH'' where id = %L', :'item'),
  'item diterbitkan tidak boleh diedit', 'tidak boleh diedit');
select tests.throws(format('delete from public.curriculum_items where id = %L', :'item'),
  'item diterbitkan tidak boleh dipadam', 'tidak boleh dipadam');
select tests.throws(format('delete from public.curriculum_reviews where target_id = %L', :'item'),
  'rekod semakan tidak boleh dipadam');
select tests.logout();

-- Guru kini nampak kandungan yang diterbitkan.
select tests.login(:'ua');
select tests.eq((select official_text from public.curriculum_items where id = :'item'), 'TEKS UJIAN ASAL', 'guru nampak item diterbitkan');
select tests.logout();

-- Tarik balik: hilang daripada pandangan guru, kekal dalam sejarah.
select tests.login(:'uadm2');
select tests.lives(format('update public.curriculum_items set status = ''ditarik'' where id = %L', :'item'), 'item boleh ditarik balik');
select tests.throws(format('update public.curriculum_items set status = ''diterbitkan'' where id = %L', :'item'),
  'item ditarik tidak boleh diterbitkan semula (perlu versi baharu)', 'ditarik');
select tests.logout();
select tests.login(:'ua');
select tests.eq((select count(*)::int from public.curriculum_items), 0, 'item ditarik tidak kelihatan kepada guru');
select tests.logout();

-- Storage: guru tidak boleh memuat naik ke baldi kurikulum; admin boleh.
select tests.login(:'ua');
select tests.throws('insert into storage.objects (bucket_id, name) values (''curriculum-sources'', ''x.pdf'')',
  'guru TIDAK boleh memuat naik fail kurikulum', 'row-level security');
select tests.logout();
select tests.login(:'uadm');
select tests.lives('insert into storage.objects (bucket_id, name) values (''curriculum-sources'', ''dk/x.pdf'')', 'admin kurikulum boleh memuat naik');
select tests.logout();
select tests.login(:'ua');
select tests.eq((select count(*)::int from storage.objects), 0, 'guru tidak nampak fail kurikulum mentah');
select tests.logout();
