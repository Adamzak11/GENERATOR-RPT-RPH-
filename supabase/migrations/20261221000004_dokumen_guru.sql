-- =====================================================================
-- RPT & RPH Generator 2027 — Migrasi 4: Kelas, RPT dan RPH guru
-- Setiap baris mempunyai owner_id. Kunci asing komposit (id, owner_id)
-- memastikan anak dan induk dimiliki guru yang SAMA.
-- Teks rasmi disalin oleh pelayan (trigger) — guru tidak boleh memalsukannya.
-- =====================================================================

-- ---------------------------------------------------------------------
-- KELAS GURU (tiada data murid)
-- ---------------------------------------------------------------------
create table public.teacher_classes (
  id                 uuid primary key default gen_random_uuid(),
  owner_id           uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  school_id          uuid references public.schools (id) on delete set null,
  name               text not null check (char_length(name) between 1 and 60),
  education_category text not null check (education_category in ('perdana', 'ppki')),
  year_level         smallint not null check (year_level between 1 and 6),
  pathway_id         uuid references public.curriculum_pathways (id) on delete restrict,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (id, owner_id),
  check (education_category <> 'perdana' or year_level = 1),
  check (education_category = 'ppki' or pathway_id is null)
);
create index teacher_classes_owner_idx on public.teacher_classes (owner_id);
create trigger teacher_classes_set_updated_at before update on public.teacher_classes
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------
-- RPT
-- ---------------------------------------------------------------------
create table public.rpt_documents (
  id                     uuid primary key default gen_random_uuid(),
  owner_id               uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  title                  text not null check (char_length(title) between 3 and 200),
  academic_year          smallint not null check (academic_year between 2026 and 2100),
  education_category     text not null check (education_category in ('perdana', 'ppki')),
  year_level             smallint not null check (year_level between 1 and 6),
  pathway_id             uuid references public.curriculum_pathways (id) on delete restrict,
  subject_id             uuid not null references public.subjects (id) on delete restrict,
  class_id               uuid,
  calendar_id            uuid not null references public.academic_calendars (id) on delete restrict,
  curriculum_document_id uuid references public.curriculum_documents (id) on delete restrict,
  status                 text not null default 'draf' check (status in ('draf', 'muktamad')),
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  unique (id, owner_id),
  foreign key (class_id, owner_id) references public.teacher_classes (id, owner_id) on delete set null (class_id)
);
create index rpt_documents_owner_idx on public.rpt_documents (owner_id, updated_at desc);
create trigger rpt_documents_set_updated_at before update on public.rpt_documents
  for each row execute function private.set_updated_at();

create table public.teacher_calendar_events (
  id               uuid primary key default gen_random_uuid(),
  owner_id         uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  rpt_id           uuid,
  name             text not null check (char_length(name) between 2 and 150),
  start_date       date not null,
  end_date         date not null,
  affects_teaching boolean not null default true,
  created_at       timestamptz not null default now(),
  check (end_date >= start_date and end_date - start_date <= 366),
  foreign key (rpt_id, owner_id) references public.rpt_documents (id, owner_id) on delete cascade
);
create index teacher_calendar_events_owner_idx on public.teacher_calendar_events (owner_id, start_date);

create table public.rpt_weekly_plans (
  id                 uuid primary key default gen_random_uuid(),
  rpt_id             uuid not null,
  owner_id           uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  week_no            smallint not null check (week_no between 1 and 60),
  start_date         date not null,
  end_date           date not null,
  week_type          text not null default 'persekolahan' check (week_type in ('persekolahan', 'cuti', 'peperiksaan', 'acara')),
  week_label         text not null default '' check (char_length(week_label) <= 200),
  curriculum_unit_id uuid references public.curriculum_units (id) on delete restrict,
  teacher_notes      text not null default '' check (char_length(teacher_notes) <= 3000),
  unique (rpt_id, week_no),
  unique (id, owner_id),
  check (end_date >= start_date),
  foreign key (rpt_id, owner_id) references public.rpt_documents (id, owner_id) on delete cascade
);

create table public.rpt_week_items (
  id                 uuid primary key default gen_random_uuid(),
  weekly_plan_id     uuid not null,
  owner_id           uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  curriculum_item_id uuid not null references public.curriculum_items (id) on delete restrict,
  snapshot_code      text,
  snapshot_text      text not null default '',
  snapshot_type      text not null default '',
  snapshot_version   integer not null default 1,
  snapshot_page_ref  text not null default '',
  sort_order         integer not null default 0,
  unique (weekly_plan_id, curriculum_item_id),
  foreign key (weekly_plan_id, owner_id) references public.rpt_weekly_plans (id, owner_id) on delete cascade
);
create index rpt_week_items_plan_idx on public.rpt_week_items (weekly_plan_id, sort_order);

-- ---------------------------------------------------------------------
-- RPH
-- ---------------------------------------------------------------------
create table public.rph_documents (
  id                 uuid primary key default gen_random_uuid(),
  owner_id           uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  rpt_id             uuid,
  rpt_weekly_plan_id uuid,
  class_id           uuid,
  subject_id         uuid not null references public.subjects (id) on delete restrict,
  lesson_date        date not null check (lesson_date between date '2026-01-01' and date '2100-12-31'),
  start_time         time,
  end_time           time,
  template_type      text not null check (template_type in ('perdana', 'ppki')),
  title              text not null check (char_length(title) between 3 and 200),
  objectives         text not null default '' check (char_length(objectives) <= 3000),
  success_criteria   text not null default '' check (char_length(success_criteria) <= 3000),
  adaptations        text not null default '' check (char_length(adaptations) <= 3000),
  status             text not null default 'draf' check (status in ('draf', 'muktamad')),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  unique (id, owner_id),
  check (end_time is null or start_time is null or end_time > start_time),
  foreign key (rpt_id, owner_id) references public.rpt_documents (id, owner_id) on delete set null (rpt_id),
  foreign key (rpt_weekly_plan_id, owner_id) references public.rpt_weekly_plans (id, owner_id) on delete set null (rpt_weekly_plan_id),
  foreign key (class_id, owner_id) references public.teacher_classes (id, owner_id) on delete set null (class_id)
);
create index rph_documents_owner_date_idx on public.rph_documents (owner_id, lesson_date desc);
create index rph_documents_owner_subject_idx on public.rph_documents (owner_id, subject_id);
create trigger rph_documents_set_updated_at before update on public.rph_documents
  for each row execute function private.set_updated_at();

create table public.rph_curriculum_links (
  id                 uuid primary key default gen_random_uuid(),
  rph_id             uuid not null,
  owner_id           uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  curriculum_item_id uuid not null references public.curriculum_items (id) on delete restrict,
  snapshot_code      text,
  snapshot_text      text not null default '',
  snapshot_type      text not null default '',
  snapshot_version   integer not null default 1,
  snapshot_page_ref  text not null default '',
  sort_order         integer not null default 0,
  unique (rph_id, curriculum_item_id),
  foreign key (rph_id, owner_id) references public.rph_documents (id, owner_id) on delete cascade
);

create table public.rph_activities (
  id               uuid primary key default gen_random_uuid(),
  rph_id           uuid not null,
  owner_id         uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  stage            text not null check (stage in ('permulaan', 'perkembangan', 'penutup')),
  description      text not null default '' check (char_length(description) <= 3000),
  duration_minutes smallint check (duration_minutes is null or duration_minutes between 1 and 300),
  sort_order       integer not null default 0,
  foreign key (rph_id, owner_id) references public.rph_documents (id, owner_id) on delete cascade
);
create index rph_activities_rph_idx on public.rph_activities (rph_id, stage, sort_order);

create table public.rph_materials (
  id          uuid primary key default gen_random_uuid(),
  rph_id      uuid not null,
  owner_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  description text not null check (char_length(description) between 1 and 500),
  sort_order  integer not null default 0,
  foreign key (rph_id, owner_id) references public.rph_documents (id, owner_id) on delete cascade
);
create index rph_materials_rph_idx on public.rph_materials (rph_id, sort_order);

create table public.rph_reflections (
  id              uuid primary key default gen_random_uuid(),
  rph_id          uuid not null unique,
  owner_id        uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  pupils_achieved smallint check (pupils_achieved is null or pupils_achieved between 0 and 100),
  pupils_total    smallint check (pupils_total is null or pupils_total between 0 and 100),
  notes           text not null default '' check (char_length(notes) <= 3000),
  follow_up       text not null default '' check (char_length(follow_up) <= 3000),
  updated_at      timestamptz not null default now(),
  check (pupils_achieved is null or pupils_total is null or pupils_achieved <= pupils_total),
  foreign key (rph_id, owner_id) references public.rph_documents (id, owner_id) on delete cascade
);
create trigger rph_reflections_set_updated_at before update on public.rph_reflections
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------
-- TRIGGER PERATURAN
-- ---------------------------------------------------------------------

-- Kelas: laluan PPKI mesti disahkan.
create or replace function private.guard_teacher_class()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.pathway_id is not null and not exists (
    select 1 from public.curriculum_pathways p
    where p.id = new.pathway_id and p.status = 'disahkan' and p.education_category = new.education_category) then
    raise exception 'Laluan kurikulum tidak sah untuk kelas ini.';
  end if;
  return new;
end;
$$;
revoke all on function private.guard_teacher_class() from public;
create trigger teacher_classes_guard before insert or update on public.teacher_classes
  for each row execute function private.guard_teacher_class();

-- RPT: subjek mesti sedia; maklumat kategori diambil daripada subjek; kuota digunakan.
create or replace function private.guard_rpt_document()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_subject public.subjects%rowtype;
begin
  if tg_op = 'UPDATE' then
    if (new.subject_id, new.calendar_id, new.owner_id, new.curriculum_document_id, new.education_category,
        new.year_level, new.pathway_id, new.created_at)
       is distinct from
       (old.subject_id, old.calendar_id, old.owner_id, old.curriculum_document_id, old.education_category,
        old.year_level, old.pathway_id, old.created_at) then
      raise exception 'Subjek, kalendar dan kategori RPT tidak boleh diubah. Jana RPT baharu.';
    end if;
    return new;
  end if;

  select * into v_subject from public.subjects where id = new.subject_id;
  if not found or not public.subject_generation_ready(new.subject_id) then
    raise exception 'KURIKULUM_BELUM_DISAHKAN: Dokumen kurikulum belum disahkan — penjanaan rasmi belum tersedia.'
      using errcode = 'P0001';
  end if;
  if not exists (select 1 from public.academic_calendars c where c.id = new.calendar_id and c.status = 'diterbitkan') then
    raise exception 'Kalendar akademik belum diterbitkan.';
  end if;

  new.owner_id := auth.uid();
  new.education_category := v_subject.education_category;
  new.year_level := v_subject.year_level;
  new.pathway_id := v_subject.pathway_id;
  new.curriculum_document_id := v_subject.governing_document_id;

  perform private.consume_quota(new.owner_id, 'rpt_created', new.id);
  return new;
end;
$$;
revoke all on function private.guard_rpt_document() from public;
create trigger rpt_documents_guard before insert or update on public.rpt_documents
  for each row execute function private.guard_rpt_document();

-- Unit minggu mesti diterbitkan dan milik subjek RPT.
create or replace function private.guard_weekly_plan()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.curriculum_unit_id is not null then
    if not private.unit_is_published(new.curriculum_unit_id)
       or not exists (select 1 from public.curriculum_units u join public.rpt_documents r on r.subject_id = u.subject_id
                      where u.id = new.curriculum_unit_id and r.id = new.rpt_id) then
      raise exception 'Unit kurikulum tidak sah untuk RPT ini.';
    end if;
  end if;
  return new;
end;
$$;
revoke all on function private.guard_weekly_plan() from public;
create trigger rpt_weekly_plans_guard before insert or update of curriculum_unit_id on public.rpt_weekly_plans
  for each row execute function private.guard_weekly_plan();

-- Salinan teks rasmi diisi oleh pelayan.
create or replace function private.snapshot_curriculum_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_item    public.curriculum_items%rowtype;
  v_subject uuid;
  v_doc_subject uuid;
begin
  if tg_op = 'UPDATE' and new.curriculum_item_id = old.curriculum_item_id then
    -- Salinan tidak boleh diubah oleh guru.
    new.snapshot_code := old.snapshot_code;
    new.snapshot_text := old.snapshot_text;
    new.snapshot_type := old.snapshot_type;
    new.snapshot_version := old.snapshot_version;
    new.snapshot_page_ref := old.snapshot_page_ref;
    return new;
  end if;

  if not private.item_is_published(new.curriculum_item_id) then
    raise exception 'Kandungan kurikulum ini tidak diterbitkan.';
  end if;
  select * into v_item from public.curriculum_items where id = new.curriculum_item_id;
  select u.subject_id into v_subject from public.curriculum_units u where u.id = v_item.unit_id;

  if tg_table_name = 'rpt_week_items' then
    select r.subject_id into v_doc_subject
      from public.rpt_weekly_plans w join public.rpt_documents r on r.id = w.rpt_id
     where w.id = new.weekly_plan_id;
  else
    select subject_id into v_doc_subject from public.rph_documents where id = new.rph_id;
  end if;
  if v_doc_subject is distinct from v_subject then
    raise exception 'Kandungan kurikulum bukan daripada subjek dokumen ini.';
  end if;

  new.snapshot_code := v_item.official_code;
  new.snapshot_text := v_item.official_text;
  new.snapshot_type := v_item.item_type;
  new.snapshot_version := v_item.version;
  new.snapshot_page_ref := v_item.page_ref;
  return new;
end;
$$;
revoke all on function private.snapshot_curriculum_item() from public;
create trigger rpt_week_items_snapshot before insert or update on public.rpt_week_items
  for each row execute function private.snapshot_curriculum_item();
create trigger rph_curriculum_links_snapshot before insert or update on public.rph_curriculum_links
  for each row execute function private.snapshot_curriculum_item();

-- RPH: subjek sepadan dengan RPT; kuota digunakan.
create or replace function private.guard_rph_document()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rpt public.rpt_documents%rowtype;
  v_cat text;
begin
  if tg_op = 'UPDATE' and (new.owner_id, new.created_at, new.subject_id) is distinct from (old.owner_id, old.created_at, old.subject_id) then
    raise exception 'Pemilik dan subjek RPH tidak boleh diubah.';
  end if;

  -- RPT dipadam (pautan dikosongkan) → pautan minggu juga dikosongkan.
  if new.rpt_id is null then
    new.rpt_weekly_plan_id := null;
  else
    select * into v_rpt from public.rpt_documents where id = new.rpt_id;
    if v_rpt.subject_id <> new.subject_id then
      raise exception 'Subjek RPH mesti sama dengan subjek RPT.';
    end if;
  end if;
  if new.rpt_weekly_plan_id is not null and (new.rpt_id is null or not exists (
       select 1 from public.rpt_weekly_plans w where w.id = new.rpt_weekly_plan_id and w.rpt_id = new.rpt_id)) then
    raise exception 'Minggu RPT tidak sepadan dengan RPT.';
  end if;

  if tg_op = 'INSERT' then
    select education_category into v_cat from public.subjects where id = new.subject_id and status in ('belum_disahkan', 'disahkan');
    if v_cat is null then
      raise exception 'Subjek tidak sah.';
    end if;
    new.owner_id := auth.uid();
    perform private.consume_quota(new.owner_id, 'rph_created', new.id);
  end if;
  return new;
end;
$$;
revoke all on function private.guard_rph_document() from public;
create trigger rph_documents_guard before insert or update on public.rph_documents
  for each row execute function private.guard_rph_document();

-- ---------------------------------------------------------------------
-- PENJANA RPT (berasaskan peraturan; tiada AI)
-- Susun item kurikulum yang DITERBITKAN mengikut urutan, diagihkan sama rata
-- ke minggu persekolahan yang bukan cuti/acara.
-- ---------------------------------------------------------------------
create or replace function public.generate_rpt(
  p_title          text,
  p_subject_id     uuid,
  p_calendar_id    uuid,
  p_class_id       uuid default null,
  p_teacher_events jsonb default '[]'::jsonb
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_rpt      uuid;
  v_year     smallint;
  v_ev       jsonb;
  v_weeks    uuid[];
  v_week     record;
  v_type     text;
  v_label    text;
  v_n_items  integer;
  v_n_weeks  integer;
  v_items    uuid[];
  v_units    uuid[];
  v_idx      integer;
  v_target   uuid;
begin
  if auth.uid() is null then
    raise exception 'Sila log masuk.' using errcode = '42501';
  end if;
  if jsonb_typeof(coalesce(p_teacher_events, '[]'::jsonb)) <> 'array' or jsonb_array_length(coalesce(p_teacher_events, '[]'::jsonb)) > 60 then
    raise exception 'Senarai acara sekolah tidak sah (maksimum 60).';
  end if;

  select academic_year into v_year from public.academic_calendars where id = p_calendar_id and status = 'diterbitkan';
  if v_year is null then
    raise exception 'Kalendar akademik tidak dijumpai.';
  end if;

  insert into public.rpt_documents (title, academic_year, education_category, year_level, subject_id, class_id, calendar_id)
  values (trim(p_title), v_year, 'perdana', 1, p_subject_id, p_class_id, p_calendar_id)
  returning id into v_rpt;
  -- (kategori/tahun/laluan sebenar ditetapkan oleh trigger daripada subjek)

  for v_ev in select * from jsonb_array_elements(coalesce(p_teacher_events, '[]'::jsonb)) loop
    insert into public.teacher_calendar_events (rpt_id, name, start_date, end_date, affects_teaching)
    values (v_rpt, left(trim(v_ev ->> 'name'), 150), (v_ev ->> 'start_date')::date, (v_ev ->> 'end_date')::date,
            coalesce((v_ev ->> 'affects_teaching')::boolean, true));
  end loop;

  -- Cipta setiap minggu kalendar dan tentukan jenisnya.
  for v_week in
    select w.* from public.calendar_weeks w where w.calendar_id = p_calendar_id order by w.week_no
  loop
    v_type := 'persekolahan';
    v_label := v_week.label;
    if not v_week.is_school_week then
      v_type := 'cuti';
    elsif exists (select 1 from public.calendar_events e
                  where e.calendar_id = p_calendar_id and e.event_type in ('cuti_umum', 'cuti_penggal', 'cuti_perayaan')
                    and e.start_date <= v_week.start_date and e.end_date >= v_week.end_date) then
      v_type := 'cuti';
      select string_agg(e.name, '; ') into v_label from public.calendar_events e
       where e.calendar_id = p_calendar_id and e.start_date <= v_week.end_date and e.end_date >= v_week.start_date;
    elsif exists (select 1 from public.calendar_events e
                  where e.calendar_id = p_calendar_id and e.event_type = 'peperiksaan'
                    and e.start_date <= v_week.end_date and e.end_date >= v_week.start_date) then
      v_type := 'peperiksaan';
      select string_agg(e.name, '; ') into v_label from public.calendar_events e
       where e.calendar_id = p_calendar_id and e.event_type = 'peperiksaan'
         and e.start_date <= v_week.end_date and e.end_date >= v_week.start_date;
    elsif exists (select 1 from public.teacher_calendar_events t
                  where t.rpt_id = v_rpt and t.affects_teaching
                    and t.start_date <= v_week.start_date and t.end_date >= v_week.end_date) then
      v_type := 'acara';
      select string_agg(t.name, '; ') into v_label from public.teacher_calendar_events t
       where t.rpt_id = v_rpt and t.start_date <= v_week.end_date and t.end_date >= v_week.start_date;
    end if;

    insert into public.rpt_weekly_plans (rpt_id, week_no, start_date, end_date, week_type, week_label)
    values (v_rpt, v_week.week_no, v_week.start_date, v_week.end_date, v_type, coalesce(left(v_label, 200), ''));
  end loop;

  select array_agg(id order by week_no) into v_weeks
    from public.rpt_weekly_plans where rpt_id = v_rpt and week_type = 'persekolahan';
  v_n_weeks := coalesce(array_length(v_weeks, 1), 0);
  if v_n_weeks = 0 then
    raise exception 'Tiada minggu persekolahan dalam kalendar ini.';
  end if;

  -- Item diterbitkan, mengikut susunan unit (termasuk sub-unit) kemudian item.
  with recursive unit_tree as (
    select u.id, array[u.sort_order] as path_sort, array[u.id::text] as path_ids
      from public.curriculum_units u
     where u.subject_id = p_subject_id and u.parent_id is null and u.status = 'diterbitkan'
    union all
    select c.id, t.path_sort || c.sort_order, t.path_ids || c.id::text
      from public.curriculum_units c join unit_tree t on c.parent_id = t.id
     where c.status = 'diterbitkan'
  )
  select array_agg(i.id order by t.path_sort, t.path_ids, i.sort_order, i.id),
         array_agg(i.unit_id order by t.path_sort, t.path_ids, i.sort_order, i.id)
    into v_items, v_units
    from unit_tree t join public.curriculum_items i on i.unit_id = t.id
   where i.status = 'diterbitkan' and private.unit_is_published(t.id);

  v_n_items := coalesce(array_length(v_items, 1), 0);
  if v_n_items = 0 then
    raise exception 'KURIKULUM_BELUM_DISAHKAN: Tiada kandungan kurikulum diterbitkan untuk subjek ini.' using errcode = 'P0001';
  end if;

  -- Agihan sama rata dengan susunan dikekalkan: item ke-k → minggu ke-floor(k × W / N).
  for v_idx in 0 .. v_n_items - 1 loop
    v_target := v_weeks[1 + ((v_idx * v_n_weeks) / v_n_items)];
    insert into public.rpt_week_items (weekly_plan_id, curriculum_item_id, sort_order)
    values (v_target, v_items[v_idx + 1], v_idx);
    update public.rpt_weekly_plans set curriculum_unit_id = v_units[v_idx + 1]
     where id = v_target and curriculum_unit_id is null;
  end loop;

  return v_rpt;
end;
$$;
revoke all on function public.generate_rpt(text, uuid, uuid, uuid, jsonb) from public, anon;
grant execute on function public.generate_rpt(text, uuid, uuid, uuid, jsonb) to authenticated;

-- ---------------------------------------------------------------------
-- PENJANA RPH daripada minggu RPT
-- ---------------------------------------------------------------------
create or replace function public.generate_rph(
  p_weekly_plan_id uuid,
  p_lesson_date    date,
  p_title          text,
  p_class_id       uuid default null,
  p_start_time     time default null,
  p_end_time       time default null
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_plan public.rpt_weekly_plans%rowtype;
  v_rpt  public.rpt_documents%rowtype;
  v_rph  uuid;
begin
  if auth.uid() is null then
    raise exception 'Sila log masuk.' using errcode = '42501';
  end if;
  select * into v_plan from public.rpt_weekly_plans where id = p_weekly_plan_id;  -- RLS: milik sendiri sahaja
  if not found then
    raise exception 'Minggu RPT tidak dijumpai.';
  end if;
  select * into v_rpt from public.rpt_documents where id = v_plan.rpt_id;

  insert into public.rph_documents (rpt_id, rpt_weekly_plan_id, class_id, subject_id, lesson_date,
                                    start_time, end_time, template_type, title)
  values (v_rpt.id, v_plan.id, coalesce(p_class_id, v_rpt.class_id), v_rpt.subject_id, p_lesson_date,
          p_start_time, p_end_time, v_rpt.education_category, trim(p_title))
  returning id into v_rph;

  insert into public.rph_curriculum_links (rph_id, curriculum_item_id, sort_order)
  select v_rph, wi.curriculum_item_id, wi.sort_order
    from public.rpt_week_items wi
   where wi.weekly_plan_id = v_plan.id and private.item_is_published(wi.curriculum_item_id)
   order by wi.sort_order;

  return v_rph;
end;
$$;
revoke all on function public.generate_rph(uuid, date, text, uuid, time, time) from public, anon;
grant execute on function public.generate_rph(uuid, date, text, uuid, time, time) to authenticated;

-- ---------------------------------------------------------------------
-- SALIN (duplicate) RPT & RPH — dikira dalam kuota
-- ---------------------------------------------------------------------
create or replace function public.duplicate_rpt(p_rpt_id uuid, p_title text default null)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_src  public.rpt_documents%rowtype;
  v_new  uuid;
  v_plan record;
  v_np   uuid;
begin
  select * into v_src from public.rpt_documents where id = p_rpt_id;  -- RLS
  if not found then
    raise exception 'RPT tidak dijumpai.';
  end if;
  insert into public.rpt_documents (title, academic_year, education_category, year_level, subject_id, class_id, calendar_id)
  values (left(coalesce(nullif(trim(p_title), ''), v_src.title || ' (salinan)'), 200), v_src.academic_year,
          v_src.education_category, v_src.year_level, v_src.subject_id, v_src.class_id, v_src.calendar_id)
  returning id into v_new;

  insert into public.teacher_calendar_events (rpt_id, name, start_date, end_date, affects_teaching)
  select v_new, name, start_date, end_date, affects_teaching from public.teacher_calendar_events where rpt_id = v_src.id;

  for v_plan in select * from public.rpt_weekly_plans where rpt_id = v_src.id order by week_no loop
    insert into public.rpt_weekly_plans (rpt_id, week_no, start_date, end_date, week_type, week_label, curriculum_unit_id, teacher_notes)
    values (v_new, v_plan.week_no, v_plan.start_date, v_plan.end_date, v_plan.week_type, v_plan.week_label,
            case when v_plan.curriculum_unit_id is not null and private.unit_is_published(v_plan.curriculum_unit_id)
                 then v_plan.curriculum_unit_id end,
            v_plan.teacher_notes)
    returning id into v_np;
    insert into public.rpt_week_items (weekly_plan_id, curriculum_item_id, sort_order)
    select v_np, wi.curriculum_item_id, wi.sort_order from public.rpt_week_items wi
     where wi.weekly_plan_id = v_plan.id and private.item_is_published(wi.curriculum_item_id);
  end loop;
  return v_new;
end;
$$;
revoke all on function public.duplicate_rpt(uuid, text) from public, anon;
grant execute on function public.duplicate_rpt(uuid, text) to authenticated;

create or replace function public.duplicate_rph(p_rph_id uuid, p_lesson_date date default null)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $$
declare
  v_src public.rph_documents%rowtype;
  v_new uuid;
begin
  select * into v_src from public.rph_documents where id = p_rph_id;  -- RLS
  if not found then
    raise exception 'RPH tidak dijumpai.';
  end if;
  insert into public.rph_documents (rpt_id, rpt_weekly_plan_id, class_id, subject_id, lesson_date, start_time, end_time,
                                    template_type, title, objectives, success_criteria, adaptations)
  values (v_src.rpt_id, v_src.rpt_weekly_plan_id, v_src.class_id, v_src.subject_id, coalesce(p_lesson_date, v_src.lesson_date),
          v_src.start_time, v_src.end_time, v_src.template_type, left(v_src.title || ' (salinan)', 200),
          v_src.objectives, v_src.success_criteria, v_src.adaptations)
  returning id into v_new;
  insert into public.rph_curriculum_links (rph_id, curriculum_item_id, sort_order)
  select v_new, curriculum_item_id, sort_order from public.rph_curriculum_links
   where rph_id = v_src.id and private.item_is_published(curriculum_item_id);
  insert into public.rph_activities (rph_id, stage, description, duration_minutes, sort_order)
  select v_new, stage, description, duration_minutes, sort_order from public.rph_activities where rph_id = v_src.id;
  insert into public.rph_materials (rph_id, description, sort_order)
  select v_new, description, sort_order from public.rph_materials where rph_id = v_src.id;
  return v_new;
end;
$$;
revoke all on function public.duplicate_rph(uuid, date) from public, anon;
grant execute on function public.duplicate_rph(uuid, date) to authenticated;

-- ---------------------------------------------------------------------
-- GRANTS & RLS (pemilik sahaja; admin TIDAK membaca dokumen guru)
-- ---------------------------------------------------------------------
revoke all on public.teacher_classes, public.teacher_calendar_events, public.rpt_documents, public.rpt_weekly_plans,
              public.rpt_week_items, public.rph_documents, public.rph_curriculum_links, public.rph_activities,
              public.rph_materials, public.rph_reflections from anon, authenticated;

grant select, insert, update, delete on public.teacher_classes, public.teacher_calendar_events, public.rpt_documents,
  public.rpt_weekly_plans, public.rpt_week_items, public.rph_documents, public.rph_curriculum_links,
  public.rph_activities, public.rph_materials, public.rph_reflections to authenticated;

do $$
declare
  t text;
begin
  foreach t in array array['teacher_classes', 'teacher_calendar_events', 'rpt_documents', 'rpt_weekly_plans',
                           'rpt_week_items', 'rph_documents', 'rph_curriculum_links', 'rph_activities',
                           'rph_materials', 'rph_reflections']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('create policy %I on public.%I for select to authenticated using (owner_id = (select auth.uid()))',
                   t || '_owner_select', t);
    execute format('create policy %I on public.%I for insert to authenticated with check (owner_id = (select auth.uid()) and (select private.can_write()))',
                   t || '_owner_insert', t);
    execute format('create policy %I on public.%I for update to authenticated using (owner_id = (select auth.uid()) and (select private.can_write())) with check (owner_id = (select auth.uid()))',
                   t || '_owner_update', t);
    execute format('create policy %I on public.%I for delete to authenticated using (owner_id = (select auth.uid()))',
                   t || '_owner_delete', t);
  end loop;
end;
$$;
