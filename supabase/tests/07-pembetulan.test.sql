-- Ujian 7: Pembetulan kekangan storage_path (corak regex sah, laluan berbahaya ditolak)
\set QUIET on
select tests.create_user('admin7@ujian.test', 'Admin 7') as uadm \gset
insert into public.admin_users (user_id, role) values (:'uadm', 'curriculum_admin');
select tests.login(:'uadm');
insert into public.curriculum_sources (name, issuing_body) values ('SUMBER 7', 'UJIAN') returning id as src \gset
insert into public.curriculum_documents (source_id, title, document_type, education_category, storage_path)
  values (:'src', 'DOK 7', 'dokumen_kurikulum', 'perdana', 'dokumen/' || repeat('a', 64) || '.pdf') returning id as d7 \gset
select tests.ok(exists (select 1 from public.curriculum_documents where id = :'d7'), 'laluan fail sah diterima');
select tests.throws($$insert into public.curriculum_documents (source_id, title, document_type, education_category, storage_path)
  values ('$$ || :'src' || $$', 'DOK X', 'lain', 'umum', '../rahsia.pdf')$$, 'laluan dengan .. ditolak', 'storage_path');
select tests.throws($$insert into public.curriculum_documents (source_id, title, document_type, education_category, storage_path)
  values ('$$ || :'src' || $$', 'DOK Y', 'lain', 'umum', 'a b.pdf')$$, 'laluan dengan ruang ditolak', 'storage_path');
select tests.throws($$insert into public.curriculum_documents (source_id, title, document_type, education_category, storage_path)
  values ('$$ || :'src' || $$', 'DOK Z', 'lain', 'umum', repeat('a', 301))$$, 'laluan melebihi 300 aksara ditolak', 'storage_path');
select tests.logout();
