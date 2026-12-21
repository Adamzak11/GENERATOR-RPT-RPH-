-- =====================================================================
-- RPT & RPH Generator 2027 — Migrasi 3: Kurikulum rasmi & kalendar
-- Prinsip: kandungan rasmi hanya kelihatan kepada guru selepas disemak
-- dan diterbitkan. Kandungan yang diterbitkan tidak boleh diedit terus.
-- =====================================================================

create table public.curriculum_sources (
  id            uuid primary key default gen_random_uuid(),
  name          text not null check (char_length(name) between 3 and 200),
  issuing_body  text not null check (char_length(issuing_body) between 2 and 200),
  reference_no  text not null default '' check (char_length(reference_no) <= 120),
  official_url  text not null default '' check (official_url = '' or official_url ~ '^https://'),
  notes         text not null default '' check (char_length(notes) <= 2000),
  created_by    uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table public.curriculum_documents (
  id                 uuid primary key default gen_random_uuid(),
  source_id          uuid not null references public.curriculum_sources (id) on delete restrict,
  title              text not null check (char_length(title) between 3 and 300),
  document_type      text not null check (document_type in ('dokumen_kurikulum', 'surat_siaran', 'takwim', 'garis_panduan', 'lain')),
  education_category text not null check (education_category in ('perdana', 'ppki', 'umum')),
  year_levels        smallint[] not null default '{}' check (year_levels <@ array[1, 2, 3, 4, 5, 6]::smallint[]),
  version_label      text not null default '' check (char_length(version_label) <= 60),
  issued_date        date,
  official_url       text not null default '' check (official_url = '' or official_url ~ '^https://'),
  storage_path       text check (storage_path is null or storage_path ~ '^[A-Za-z0-9/_.-]{3,300}$'),
  file_sha256        text unique check (file_sha256 is null or file_sha256 ~ '^[a-f0-9]{64}$'),
  status             text not null default 'diterima' check (status in ('diterima', 'sedang_disemak', 'disahkan', 'ditarik_balik')),
  notes              text not null default '' check (char_length(notes) <= 2000),
  uploaded_by        uuid default auth.uid() references public.profiles (id) on delete set null,
  verified_by        uuid references public.profiles (id) on delete set null,
  verified_at        timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index curriculum_documents_status_idx on public.curriculum_documents (status);

create table public.curriculum_pathways (
  id                 uuid primary key default gen_random_uuid(),
  education_category text not null check (education_category in ('perdana', 'ppki')),
  name               text not null check (char_length(name) between 2 and 150),
  description        text not null default '' check (char_length(description) <= 2000),
  source_document_id uuid references public.curriculum_documents (id) on delete restrict,
  status             text not null default 'draf' check (status in ('draf', 'disahkan', 'ditarik')),
  sort_order         integer not null default 0,
  created_by         uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (education_category, name)
);

create table public.subjects (
  id                    uuid primary key default gen_random_uuid(),
  education_category    text not null check (education_category in ('perdana', 'ppki')),
  pathway_id            uuid references public.curriculum_pathways (id) on delete restrict,
  year_level            smallint not null check (year_level between 1 and 6),
  name                  text not null check (char_length(name) between 2 and 150),
  official_code         text check (official_code is null or char_length(official_code) between 1 and 40),
  governing_document_id uuid references public.curriculum_documents (id) on delete restrict,
  status                text not null default 'belum_disahkan' check (status in ('belum_disahkan', 'disahkan', 'ditarik')),
  sort_order            integer not null default 0,
  created_by            uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at            timestamptz not null default now(),
  updated_at            timestamptz not null default now(),
  -- Kelas Perdana V1: Tahun 1 sahaja.
  check (education_category <> 'perdana' or year_level = 1)
);
create unique index subjects_unique_idx
  on public.subjects (education_category, coalesce(pathway_id, '00000000-0000-0000-0000-000000000000'::uuid), year_level, lower(name));

create table public.curriculum_units (
  id            uuid primary key default gen_random_uuid(),
  subject_id    uuid not null references public.subjects (id) on delete restrict,
  document_id   uuid not null references public.curriculum_documents (id) on delete restrict,
  parent_id     uuid references public.curriculum_units (id) on delete restrict,
  unit_type     text not null check (char_length(unit_type) between 2 and 60),
  official_code text check (official_code is null or char_length(official_code) between 1 and 40),
  title         text not null check (char_length(title) between 1 and 500),
  page_ref      text not null default '' check (char_length(page_ref) <= 40),
  sort_order    integer not null default 0,
  status        text not null default 'draf' check (status in ('draf', 'disemak', 'diterbitkan', 'ditarik')),
  version       integer not null default 1 check (version >= 1),
  supersedes_id uuid references public.curriculum_units (id) on delete restrict,
  created_by    uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index curriculum_units_subject_idx on public.curriculum_units (subject_id, sort_order);

create table public.curriculum_items (
  id            uuid primary key default gen_random_uuid(),
  unit_id       uuid not null references public.curriculum_units (id) on delete restrict,
  document_id   uuid not null references public.curriculum_documents (id) on delete restrict,
  item_type     text not null check (char_length(item_type) between 2 and 60),
  official_code text check (official_code is null or char_length(official_code) between 1 and 40),
  official_text text not null check (char_length(official_text) between 1 and 5000),
  page_ref      text not null default '' check (char_length(page_ref) <= 40),
  sort_order    integer not null default 0,
  status        text not null default 'draf' check (status in ('draf', 'disemak', 'diterbitkan', 'ditarik')),
  version       integer not null default 1 check (version >= 1),
  supersedes_id uuid references public.curriculum_items (id) on delete restrict,
  created_by    uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index curriculum_items_unit_idx on public.curriculum_items (unit_id, sort_order);

create table public.curriculum_reviews (
  id          uuid primary key default gen_random_uuid(),
  target_type text not null check (target_type in ('document', 'pathway', 'subject', 'unit', 'item', 'calendar')),
  target_id   uuid not null,
  reviewer_id uuid not null default auth.uid() references public.profiles (id) on delete restrict,
  decision    text not null check (decision in ('lulus', 'tolak', 'minta_pembetulan')),
  notes       text not null default '' check (char_length(notes) <= 2000),
  created_at  timestamptz not null default now()
);
create index curriculum_reviews_target_idx on public.curriculum_reviews (target_type, target_id, created_at desc);

-- ---------------------------------------------------------------------
-- KALENDAR AKADEMIK
-- ---------------------------------------------------------------------
create table public.academic_calendars (
  id                 uuid primary key default gen_random_uuid(),
  academic_year      smallint not null check (academic_year between 2026 and 2100),
  state_group        text not null check (char_length(state_group) between 1 and 80),
  name               text not null check (char_length(name) between 3 and 150),
  source_document_id uuid references public.curriculum_documents (id) on delete restrict,
  status             text not null default 'draf' check (status in ('draf', 'diterbitkan', 'ditarik')),
  created_by         uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (academic_year, state_group)
);

create table public.calendar_weeks (
  id             uuid primary key default gen_random_uuid(),
  calendar_id    uuid not null references public.academic_calendars (id) on delete cascade,
  week_no        smallint not null check (week_no between 1 and 60),
  start_date     date not null,
  end_date       date not null,
  is_school_week boolean not null default true,
  label          text not null default '' check (char_length(label) <= 120),
  unique (calendar_id, week_no),
  check (end_date >= start_date and end_date - start_date <= 7)
);

create table public.calendar_events (
  id          uuid primary key default gen_random_uuid(),
  calendar_id uuid not null references public.academic_calendars (id) on delete cascade,
  event_type  text not null check (event_type in ('cuti_umum', 'cuti_penggal', 'cuti_perayaan', 'peperiksaan', 'lain')),
  name        text not null check (char_length(name) between 2 and 150),
  start_date  date not null,
  end_date    date not null,
  check (end_date >= start_date)
);
create index calendar_events_calendar_idx on public.calendar_events (calendar_id, start_date);

-- updated_at
create trigger curriculum_sources_set_updated_at before update on public.curriculum_sources for each row execute function private.set_updated_at();
create trigger curriculum_documents_set_updated_at before update on public.curriculum_documents for each row execute function private.set_updated_at();
create trigger curriculum_pathways_set_updated_at before update on public.curriculum_pathways for each row execute function private.set_updated_at();
create trigger subjects_set_updated_at before update on public.subjects for each row execute function private.set_updated_at();
create trigger curriculum_units_set_updated_at before update on public.curriculum_units for each row execute function private.set_updated_at();
create trigger curriculum_items_set_updated_at before update on public.curriculum_items for each row execute function private.set_updated_at();
create trigger academic_calendars_set_updated_at before update on public.academic_calendars for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------
-- PERATURAN SEMAKAN & PENERBITAN
-- ---------------------------------------------------------------------

-- Semakan terkini untuk sasaran mestilah "lulus". Jika tetapan dua-orang aktif,
-- penyemak mestilah berbeza daripada pencipta.
create or replace function private.require_approved_review(p_type text, p_id uuid, p_creator uuid)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_review public.curriculum_reviews%rowtype;
begin
  select * into v_review from public.curriculum_reviews
   where target_type = p_type and target_id = p_id
   order by created_at desc, id desc limit 1;
  if not found or v_review.decision <> 'lulus' then
    raise exception 'SEMAKAN_DIPERLUKAN: Kandungan ini mesti disemak dan diluluskan sebelum diterbitkan.' using errcode = 'P0001';
  end if;
  if coalesce((private.setting('require_two_person_review'))::boolean, false)
     and p_creator is not null and v_review.reviewer_id = p_creator then
    raise exception 'SEMAKAN_DIPERLUKAN: Penyemak mestilah berbeza daripada pemasuk data.' using errcode = 'P0001';
  end if;
end;
$$;
revoke all on function private.require_approved_review(text, uuid, uuid) from public;

create or replace function private.document_is_verified(p_doc uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.curriculum_documents d where d.id = p_doc and d.status = 'disahkan');
$$;
revoke all on function private.document_is_verified(uuid) from public;
grant execute on function private.document_is_verified(uuid) to authenticated, service_role;

-- Dokumen
create or replace function private.guard_curriculum_document()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'DELETE' then
    if old.status = 'disahkan' or exists (select 1 from public.subjects where governing_document_id = old.id)
       or exists (select 1 from public.curriculum_units where document_id = old.id) then
      raise exception 'Dokumen yang telah disahkan atau digunakan tidak boleh dipadam. Tarik balik sahaja.';
    end if;
    return old;
  end if;

  if old.status = 'disahkan' then
    -- Hanya boleh ditarik balik; metadata lain kekal.
    if new.status not in ('disahkan', 'ditarik_balik')
       or (new.title, new.document_type, new.education_category, new.year_levels, new.version_label,
           new.issued_date, new.official_url, new.storage_path, new.file_sha256, new.source_id)
          is distinct from
          (old.title, old.document_type, old.education_category, old.year_levels, old.version_label,
           old.issued_date, old.official_url, old.storage_path, old.file_sha256, old.source_id) then
      raise exception 'Dokumen yang telah disahkan tidak boleh diubah. Tambah versi baharu.';
    end if;
  elsif old.status = 'ditarik_balik' then
    raise exception 'Dokumen yang ditarik balik tidak boleh diubah.';
  end if;

  if new.status = 'disahkan' and old.status <> 'disahkan' then
    if new.storage_path is null and new.official_url = '' then
      raise exception 'Dokumen mesti mempunyai fail sumber atau pautan rasmi sebelum disahkan.';
    end if;
    perform private.require_approved_review('document', new.id, new.uploaded_by);
    new.verified_by := auth.uid();
    new.verified_at := now();
  end if;
  return new;
end;
$$;
revoke all on function private.guard_curriculum_document() from public;
create trigger curriculum_documents_guard
  before update or delete on public.curriculum_documents
  for each row execute function private.guard_curriculum_document();

-- Laluan kurikulum
create or replace function private.guard_curriculum_pathway()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'disahkan' and (tg_op = 'INSERT' or old.status <> 'disahkan') then
    if new.source_document_id is null or not private.document_is_verified(new.source_document_id) then
      raise exception 'Laluan mesti merujuk dokumen rasmi yang telah disahkan.';
    end if;
    perform private.require_approved_review('pathway', new.id, new.created_by);
  end if;
  return new;
end;
$$;
revoke all on function private.guard_curriculum_pathway() from public;
create trigger curriculum_pathways_guard
  before insert or update on public.curriculum_pathways
  for each row execute function private.guard_curriculum_pathway();

-- Subjek
create or replace function private.guard_subject()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'disahkan' and (tg_op = 'INSERT' or old.status <> 'disahkan') then
    if new.governing_document_id is null or not private.document_is_verified(new.governing_document_id) then
      raise exception 'Subjek hanya boleh disahkan selepas Dokumen Kurikulumnya disahkan.';
    end if;
    perform private.require_approved_review('subject', new.id, new.created_by);
  end if;
  if new.education_category = 'ppki' and new.pathway_id is not null
     and not exists (select 1 from public.curriculum_pathways p where p.id = new.pathway_id and p.education_category = 'ppki') then
    raise exception 'Laluan tidak sepadan dengan kategori pendidikan.';
  end if;
  return new;
end;
$$;
revoke all on function private.guard_subject() from public;
create trigger subjects_guard
  before insert or update on public.subjects
  for each row execute function private.guard_subject();

-- Unit & item: diterbitkan = tidak boleh diubah (kecuali ditarik).
create or replace function private.guard_curriculum_content()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_type text := case tg_table_name when 'curriculum_units' then 'unit' else 'item' end;
  v_old  jsonb;
  v_new  jsonb;
begin
  if tg_op = 'DELETE' then
    if old.status in ('diterbitkan', 'ditarik') then
      raise exception 'Kandungan yang pernah diterbitkan tidak boleh dipadam. Tarik balik sahaja.';
    end if;
    return old;
  end if;

  if tg_op = 'UPDATE' then
    if old.status = 'ditarik' then
      raise exception 'Kandungan yang ditarik tidak boleh diubah.';
    end if;
    if old.status = 'diterbitkan' then
      v_old := to_jsonb(old) - 'status' - 'updated_at';
      v_new := to_jsonb(new) - 'status' - 'updated_at';
      if v_old is distinct from v_new or new.status not in ('diterbitkan', 'ditarik') then
        raise exception 'Kandungan yang telah diterbitkan tidak boleh diedit. Cipta versi baharu.';
      end if;
    end if;
  end if;

  if new.status = 'diterbitkan' and (tg_op = 'INSERT' or old.status <> 'diterbitkan') then
    if not private.document_is_verified(new.document_id) then
      raise exception 'Dokumen sumber belum disahkan.';
    end if;
    perform private.require_approved_review(v_type, new.id, new.created_by);
  end if;
  return new;
end;
$$;
revoke all on function private.guard_curriculum_content() from public;
create trigger curriculum_units_guard
  before insert or update or delete on public.curriculum_units
  for each row execute function private.guard_curriculum_content();
create trigger curriculum_items_guard
  before insert or update or delete on public.curriculum_items
  for each row execute function private.guard_curriculum_content();

-- Item mesti berada dalam unit dan dokumen yang sama subjek.
create or replace function private.check_item_unit_document()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not exists (select 1 from public.curriculum_units u where u.id = new.unit_id and u.document_id = new.document_id) then
    raise exception 'Item mesti merujuk dokumen yang sama dengan unitnya.';
  end if;
  return new;
end;
$$;
revoke all on function private.check_item_unit_document() from public;
create trigger curriculum_items_check_unit
  before insert or update of unit_id, document_id on public.curriculum_items
  for each row execute function private.check_item_unit_document();

-- Kalendar diterbitkan hanya jika takwim sumber disahkan.
create or replace function private.guard_calendar()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'diterbitkan' and (tg_op = 'INSERT' or old.status <> 'diterbitkan') then
    if new.source_document_id is null or not private.document_is_verified(new.source_document_id) then
      raise exception 'Kalendar mesti merujuk takwim rasmi yang telah disahkan.';
    end if;
    perform private.require_approved_review('calendar', new.id, new.created_by);
  end if;
  return new;
end;
$$;
revoke all on function private.guard_calendar() from public;
create trigger academic_calendars_guard
  before insert or update on public.academic_calendars
  for each row execute function private.guard_calendar();

-- Semakan tidak boleh diubah/dipadam (rekod sejarah).
create trigger curriculum_reviews_immutable
  before update or delete on public.curriculum_reviews
  for each row execute function private.audit_logs_immutable();

-- Audit perubahan status
create trigger curriculum_documents_audit after insert or update of status or delete on public.curriculum_documents for each row execute function private.audit_trigger();
create trigger curriculum_pathways_audit after update of status on public.curriculum_pathways for each row execute function private.audit_trigger();
create trigger subjects_audit after update of status on public.subjects for each row execute function private.audit_trigger();
create trigger curriculum_units_audit after update of status on public.curriculum_units for each row execute function private.audit_trigger();
create trigger curriculum_items_audit after update of status on public.curriculum_items for each row execute function private.audit_trigger();
create trigger curriculum_reviews_audit after insert on public.curriculum_reviews for each row execute function private.audit_trigger();
create trigger academic_calendars_audit after update of status on public.academic_calendars for each row execute function private.audit_trigger();

-- ---------------------------------------------------------------------
-- Keterlihatan kepada guru
-- ---------------------------------------------------------------------
create or replace function private.unit_is_published(p_unit uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.curriculum_units u
    join public.curriculum_documents d on d.id = u.document_id
    join public.subjects s on s.id = u.subject_id
    where u.id = p_unit and u.status = 'diterbitkan' and d.status = 'disahkan' and s.status = 'disahkan'
  );
$$;

create or replace function private.item_is_published(p_item uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.curriculum_items i
    where i.id = p_item and i.status = 'diterbitkan' and private.unit_is_published(i.unit_id)
  );
$$;

-- Subjek sedia untuk penjanaan rasmi?
create or replace function public.subject_generation_ready(p_subject uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.subjects s
    where s.id = p_subject and s.status = 'disahkan'
      and private.document_is_verified(s.governing_document_id)
      and exists (select 1 from public.curriculum_items i
                  join public.curriculum_units u on u.id = i.unit_id
                  where u.subject_id = s.id and i.status = 'diterbitkan' and private.unit_is_published(u.id))
  );
$$;
revoke all on function private.unit_is_published(uuid) from public;
revoke all on function private.item_is_published(uuid) from public;
revoke all on function public.subject_generation_ready(uuid) from public, anon;
grant execute on function private.unit_is_published(uuid) to authenticated, service_role;
grant execute on function private.item_is_published(uuid) to authenticated, service_role;
grant execute on function public.subject_generation_ready(uuid) to authenticated, service_role;

-- ---------------------------------------------------------------------
-- GRANTS & RLS
-- ---------------------------------------------------------------------
revoke all on public.curriculum_sources, public.curriculum_documents, public.curriculum_pathways,
              public.subjects, public.curriculum_units, public.curriculum_items, public.curriculum_reviews,
              public.academic_calendars, public.calendar_weeks, public.calendar_events
  from anon, authenticated;

grant select, insert, update, delete on public.curriculum_sources, public.curriculum_documents,
  public.curriculum_pathways, public.subjects, public.curriculum_units, public.curriculum_items,
  public.academic_calendars, public.calendar_weeks, public.calendar_events to authenticated;
grant select, insert on public.curriculum_reviews to authenticated;

alter table public.curriculum_sources enable row level security;
alter table public.curriculum_documents enable row level security;
alter table public.curriculum_pathways enable row level security;
alter table public.subjects enable row level security;
alter table public.curriculum_units enable row level security;
alter table public.curriculum_items enable row level security;
alter table public.curriculum_reviews enable row level security;
alter table public.academic_calendars enable row level security;
alter table public.calendar_weeks enable row level security;
alter table public.calendar_events enable row level security;

-- Pentadbir kurikulum: akses penuh (tertakluk kepada trigger peraturan).
create policy curriculum_sources_admin on public.curriculum_sources for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_documents_admin on public.curriculum_documents for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_pathways_admin on public.curriculum_pathways for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy subjects_admin on public.subjects for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_units_admin on public.curriculum_units for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_items_admin on public.curriculum_items for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_reviews_admin_select on public.curriculum_reviews for select to authenticated
  using ((select private.is_admin()));
create policy curriculum_reviews_admin_insert on public.curriculum_reviews for insert to authenticated
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])) and reviewer_id = (select auth.uid()));
create policy academic_calendars_admin on public.academic_calendars for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy calendar_weeks_admin on public.calendar_weeks for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy calendar_events_admin on public.calendar_events for all to authenticated
  using ((select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check ((select private.is_admin(array['super_admin', 'curriculum_admin'])));

-- Guru: baca kandungan yang disahkan/diterbitkan SAHAJA.
create policy curriculum_sources_read on public.curriculum_sources for select to authenticated using (true);
create policy curriculum_documents_read on public.curriculum_documents for select to authenticated
  using (status = 'disahkan');
create policy curriculum_pathways_read on public.curriculum_pathways for select to authenticated
  using (status = 'disahkan');
-- Semua subjek kelihatan supaya guru nampak label "belum disahkan".
create policy subjects_read on public.subjects for select to authenticated
  using (status in ('belum_disahkan', 'disahkan'));
create policy curriculum_units_read on public.curriculum_units for select to authenticated
  using (status = 'diterbitkan' and (select private.unit_is_published(id)));
create policy curriculum_items_read on public.curriculum_items for select to authenticated
  using (status = 'diterbitkan' and (select private.unit_is_published(unit_id)));
create policy academic_calendars_read on public.academic_calendars for select to authenticated
  using (status = 'diterbitkan');
create policy calendar_weeks_read on public.calendar_weeks for select to authenticated
  using (exists (select 1 from public.academic_calendars c where c.id = calendar_id and c.status = 'diterbitkan'));
create policy calendar_events_read on public.calendar_events for select to authenticated
  using (exists (select 1 from public.academic_calendars c where c.id = calendar_id and c.status = 'diterbitkan'));

-- ---------------------------------------------------------------------
-- STORAGE: baldi peribadi untuk fail dokumen kurikulum
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('curriculum-sources', 'curriculum-sources', false, 52428800,
        array['application/pdf', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'])
on conflict (id) do update set public = false;

create policy curriculum_files_admin_select on storage.objects for select to authenticated
  using (bucket_id = 'curriculum-sources' and (select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_files_admin_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'curriculum-sources' and (select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_files_admin_update on storage.objects for update to authenticated
  using (bucket_id = 'curriculum-sources' and (select private.is_admin(array['super_admin', 'curriculum_admin'])))
  with check (bucket_id = 'curriculum-sources' and (select private.is_admin(array['super_admin', 'curriculum_admin'])));
create policy curriculum_files_admin_delete on storage.objects for delete to authenticated
  using (bucket_id = 'curriculum-sources' and (select private.is_admin(array['super_admin'])));
