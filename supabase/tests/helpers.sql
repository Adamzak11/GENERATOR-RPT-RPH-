-- Fungsi pembantu ujian (pangkalan data ujian setempat SAHAJA).
create schema tests;
grant usage on schema tests to public;

create function tests.create_user(p_email text, p_name text default 'Guru Ujian')
returns uuid language plpgsql as $$
declare v uuid;
begin
  insert into auth.users (email, raw_user_meta_data) values (p_email, jsonb_build_object('full_name', p_name)) returning id into v;
  return v;
end $$;

-- Log masuk sebagai pengguna (meniru JWT Supabase).
create function tests.login(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, false);
  perform set_config('role', 'authenticated', false);
end $$;

create function tests.login_anon() returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"role":"anon"}', false);
  perform set_config('role', 'anon', false);
end $$;

create function tests.login_service() returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', false);
  perform set_config('role', 'service_role', false);
end $$;

create function tests.logout() returns void language plpgsql as $$
begin
  perform set_config('role', 'postgres', false);
  perform set_config('request.jwt.claims', '', false);
end $$;

-- Jadikan pengguna sebagai "pelaku" (auth.uid) tanpa menukar peranan (untuk persediaan data).
create function tests.act_as(p_user uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', p_user, 'role', 'authenticated')::text, false);
end $$;

create function tests.ok(p_cond boolean, p_msg text) returns void language plpgsql as $$
begin
  if p_cond is not true then raise exception 'GAGAL: %', p_msg; end if;
  raise notice 'lulus: %', p_msg;
end $$;

create function tests.eq(p_actual anyelement, p_expected anyelement, p_msg text) returns void language plpgsql as $$
begin
  if p_actual is distinct from p_expected then
    raise exception 'GAGAL: % (dapat: %, dijangka: %)', p_msg, p_actual, p_expected;
  end if;
  raise notice 'lulus: %', p_msg;
end $$;

-- Pernyataan mesti GAGAL (dengan corak mesej pilihan).
create function tests.throws(p_sql text, p_msg text, p_pattern text default null) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when others then
    if p_pattern is not null and sqlerrm !~* p_pattern then
      raise exception 'GAGAL: % — ralat salah: %', p_msg, sqlerrm;
    end if;
    raise notice 'lulus: % (%)', p_msg, left(sqlerrm, 90);
    return;
  end;
  raise exception 'GAGAL: % — sepatutnya ditolak tetapi berjaya', p_msg;
end $$;

-- Pernyataan mesti BERJAYA.
create function tests.lives(p_sql text, p_msg text) returns void language plpgsql as $$
begin
  begin
    execute p_sql;
  exception when others then
    raise exception 'GAGAL: % — ralat: %', p_msg, sqlerrm;
  end;
  raise notice 'lulus: %', p_msg;
end $$;

-- Bilangan baris yang terjejas.
create function tests.affected(p_sql text) returns integer language plpgsql as $$
declare n integer;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
end $$;

create function tests.count_rows(p_sql text) returns bigint language plpgsql as $$
declare n bigint;
begin
  execute 'select count(*) from (' || p_sql || ') q' into n;
  return n;
end $$;

-- Sediakan kurikulum ujian lengkap yang DITERBITKAN (data rekaan, ujian sahaja).
-- Pulangkan: subject_id, calendar_id, item ids.
create function tests.setup_published_curriculum(p_admin uuid, p_items integer default 6)
returns jsonb language plpgsql as $$
declare
  v_src uuid; v_doc uuid; v_tdoc uuid; v_subj uuid; v_unit1 uuid; v_unit2 uuid; v_cal uuid; v_item uuid;
  v_items uuid[] := '{}'; i integer; d date;
begin
  perform tests.act_as(p_admin);
  insert into public.curriculum_sources (name, issuing_body) values ('SUMBER UJIAN', 'UJIAN') returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, official_url)
    values (v_src, 'DOKUMEN UJIAN', 'dokumen_kurikulum', 'perdana', '{1}', 'https://contoh.test/dk.pdf') returning id into v_doc;
  insert into public.curriculum_reviews (target_type, target_id, reviewer_id, decision) values ('document', v_doc, p_admin, 'lulus');
  update public.curriculum_documents set status = 'disahkan' where id = v_doc;

  insert into public.subjects (education_category, year_level, name, governing_document_id) values ('perdana', 1, 'SUBJEK UJIAN', v_doc) returning id into v_subj;
  insert into public.curriculum_reviews (target_type, target_id, reviewer_id, decision) values ('subject', v_subj, p_admin, 'lulus');
  update public.subjects set status = 'disahkan' where id = v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, title, sort_order) values (v_subj, v_doc, 'Unit', 'UNIT UJIAN 1', 1) returning id into v_unit1;
  insert into public.curriculum_units (subject_id, document_id, unit_type, title, sort_order) values (v_subj, v_doc, 'Unit', 'UNIT UJIAN 2', 2) returning id into v_unit2;
  insert into public.curriculum_reviews (target_type, target_id, reviewer_id, decision) values ('unit', v_unit1, p_admin, 'lulus'), ('unit', v_unit2, p_admin, 'lulus');
  update public.curriculum_units set status = 'diterbitkan' where id in (v_unit1, v_unit2);

  for i in 1 .. p_items loop
    insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, sort_order)
      values (case when i <= p_items / 2 then v_unit1 else v_unit2 end, v_doc, 'Item', 'UJ' || i, 'TEKS UJIAN ' || i, i)
      returning id into v_item;
    insert into public.curriculum_reviews (target_type, target_id, reviewer_id, decision) values ('item', v_item, p_admin, 'lulus');
    update public.curriculum_items set status = 'diterbitkan' where id = v_item;
    v_items := v_items || v_item;
  end loop;

  insert into public.curriculum_documents (source_id, title, document_type, education_category, official_url)
    values (v_src, 'TAKWIM UJIAN', 'takwim', 'umum', 'https://contoh.test/takwim.pdf') returning id into v_tdoc;
  insert into public.curriculum_reviews (target_type, target_id, reviewer_id, decision) values ('document', v_tdoc, p_admin, 'lulus');
  update public.curriculum_documents set status = 'disahkan' where id = v_tdoc;
  insert into public.academic_calendars (academic_year, state_group, name, source_document_id) values (2027, 'Kumpulan Ujian', 'KALENDAR UJIAN', v_tdoc) returning id into v_cal;
  -- 6 minggu: minggu 3 cuti penggal, minggu 5 bukan minggu sekolah
  d := date '2027-01-04';
  for i in 1 .. 6 loop
    insert into public.calendar_weeks (calendar_id, week_no, start_date, end_date, is_school_week) values (v_cal, i, d, d + 4, i <> 5);
    d := d + 7;
  end loop;
  insert into public.calendar_events (calendar_id, event_type, name, start_date, end_date) values (v_cal, 'cuti_penggal', 'CUTI UJIAN', date '2027-01-18', date '2027-01-22');
  insert into public.curriculum_reviews (target_type, target_id, reviewer_id, decision) values ('calendar', v_cal, p_admin, 'lulus');
  update public.academic_calendars set status = 'diterbitkan' where id = v_cal;
  perform set_config('request.jwt.claims', '', false);
  return jsonb_build_object('subject', v_subj, 'calendar', v_cal, 'doc', v_doc, 'unit1', v_unit1, 'items', to_jsonb(v_items));
end $$;

grant execute on all functions in schema tests to public;
