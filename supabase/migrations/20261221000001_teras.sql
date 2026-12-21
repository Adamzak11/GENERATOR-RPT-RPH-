-- =====================================================================
-- RPT & RPH Generator 2027 — Migrasi 1: Teras
-- Skema private, fungsi pembantu, profil, admin, log audit, tetapan,
-- sekolah dan keahlian sekolah.
-- =====================================================================

-- Skema "private" TIDAK didedahkan melalui API (PostgREST hanya mendedahkan "public").
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated, service_role;

-- ---------------------------------------------------------------------
-- Fungsi pembantu umum
-- ---------------------------------------------------------------------
create or replace function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------
-- PROFILES
-- ---------------------------------------------------------------------
create table public.profiles (
  id             uuid primary key references auth.users (id) on delete cascade,
  email          text not null check (char_length(email) between 3 and 320),
  full_name      text not null default '' check (char_length(full_name) <= 120),
  pro_expires_at timestamptz,
  is_suspended   boolean not null default false,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);
create index profiles_email_lower_idx on public.profiles (lower(email));
create index profiles_pro_expires_idx on public.profiles (pro_expires_at);

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function private.set_updated_at();

-- ---------------------------------------------------------------------
-- ADMIN USERS (peranan)
-- ---------------------------------------------------------------------
create table public.admin_users (
  user_id    uuid primary key references public.profiles (id) on delete cascade,
  role       text not null check (role in ('super_admin', 'curriculum_admin', 'support')),
  granted_by uuid references public.profiles (id) on delete set null,
  granted_at timestamptz not null default now()
);

-- Adakah pengguna semasa admin (dengan salah satu peranan diberi)?
create or replace function private.is_admin(p_roles text[] default null)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.admin_users a
    where a.user_id = auth.uid()
      and (p_roles is null or a.role = any (p_roles))
  );
$$;

-- Pengguna semasa log masuk dan tidak digantung?
create or replace function private.can_write()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = auth.uid() and not p.is_suspended
  );
$$;

revoke all on function private.is_admin(text[]) from public;
revoke all on function private.can_write() from public;
grant execute on function private.is_admin(text[]) to anon, authenticated, service_role;
grant execute on function private.can_write() to authenticated, service_role;

-- ---------------------------------------------------------------------
-- AUDIT LOGS (tambah sahaja)
-- ---------------------------------------------------------------------
create table public.audit_logs (
  id           bigint generated always as identity primary key,
  actor_id     uuid,
  action       text not null check (char_length(action) <= 80),
  target_table text check (char_length(target_table) <= 80),
  target_id    text check (char_length(target_id) <= 200),
  details      jsonb not null default '{}'::jsonb,
  created_at   timestamptz not null default now()
);
create index audit_logs_created_idx on public.audit_logs (created_at desc);
create index audit_logs_actor_idx on public.audit_logs (actor_id, created_at desc);
create index audit_logs_target_idx on public.audit_logs (target_table, target_id);

-- Log audit tidak boleh diubah atau dipadam oleh sesiapa melalui API.
create or replace function private.audit_logs_immutable()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  raise exception 'Log audit tidak boleh diubah atau dipadam.' using errcode = '42501';
end;
$$;

create trigger audit_logs_no_update
  before update or delete on public.audit_logs
  for each row execute function private.audit_logs_immutable();

-- Tulis log audit (dipanggil oleh trigger & fungsi pelayan sahaja).
create or replace function private.write_audit(
  p_action text, p_table text, p_target text, p_details jsonb default '{}'::jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.audit_logs (actor_id, action, target_table, target_id, details)
  values (auth.uid(), left(p_action, 80), left(p_table, 80), left(p_target, 200), coalesce(p_details, '{}'::jsonb));
end;
$$;
revoke all on function private.write_audit(text, text, text, jsonb) from public;

-- Trigger audit generik.
create or replace function private.audit_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_old jsonb;
  v_new jsonb;
  v_id  text;
begin
  if tg_op in ('UPDATE', 'DELETE') then v_old := to_jsonb(old); end if;
  if tg_op in ('INSERT', 'UPDATE') then v_new := to_jsonb(new); end if;
  v_id := coalesce(v_new ->> 'id', v_old ->> 'id', v_new ->> 'key', v_old ->> 'key',
                   v_new ->> 'user_id', v_old ->> 'user_id', v_new ->> 'code', v_old ->> 'code');
  perform private.write_audit(lower(tg_op), tg_table_name, v_id,
                              jsonb_strip_nulls(jsonb_build_object('old', v_old, 'new', v_new)));
  return coalesce(new, old);
end;
$$;
revoke all on function private.audit_trigger() from public;

create trigger admin_users_audit
  after insert or update or delete on public.admin_users
  for each row execute function private.audit_trigger();

create trigger profiles_audit_protected
  after update of pro_expires_at, is_suspended on public.profiles
  for each row
  when (old.pro_expires_at is distinct from new.pro_expires_at
        or old.is_suspended is distinct from new.is_suspended)
  execute function private.audit_trigger();

-- ---------------------------------------------------------------------
-- Perlindungan lajur sensitif profil (lapisan kedua selepas GRANT lajur)
-- ---------------------------------------------------------------------
create or replace function private.protect_profile_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  -- "authenticated"/"anon" = permintaan terus dari pelayar.
  -- Fungsi SECURITY DEFINER dan service_role berjalan sebagai peranan lain.
  if current_user in ('authenticated', 'anon') then
    if new.pro_expires_at is distinct from old.pro_expires_at
       or new.is_suspended is distinct from old.is_suspended
       or new.email is distinct from old.email
       or new.id is distinct from old.id
       or new.created_at is distinct from old.created_at then
      raise exception 'Lajur ini hanya boleh diubah oleh pelayan.' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

create trigger profiles_protect_columns
  before update on public.profiles
  for each row execute function private.protect_profile_columns();

-- Profil dicipta automatik apabila pengguna baharu mendaftar.
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, email, full_name)
  values (
    new.id,
    coalesce(new.email, ''),
    left(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', ''), 120)
  )
  on conflict (id) do nothing;
  return new;
end;
$$;
revoke all on function private.handle_new_user() from public;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- E-mel profil diselaraskan apabila e-mel log masuk berubah.
create or replace function private.handle_user_email_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.email is distinct from old.email then
    update public.profiles set email = coalesce(new.email, '') where id = new.id;
  end if;
  return new;
end;
$$;
revoke all on function private.handle_user_email_change() from public;

create trigger on_auth_user_email_changed
  after update of email on auth.users
  for each row execute function private.handle_user_email_change();

-- ---------------------------------------------------------------------
-- SYSTEM SETTINGS
-- ---------------------------------------------------------------------
create table public.system_settings (
  key         text primary key check (key ~ '^[a-z0-9_]{2,60}$'),
  value       jsonb not null,
  description text not null default '' check (char_length(description) <= 500),
  is_public   boolean not null default false,
  updated_by  uuid references public.profiles (id) on delete set null,
  updated_at  timestamptz not null default now()
);
create trigger system_settings_set_updated_at
  before update on public.system_settings
  for each row execute function private.set_updated_at();
create trigger system_settings_audit
  after insert or update or delete on public.system_settings
  for each row execute function private.audit_trigger();

insert into public.system_settings (key, value, description, is_public) values
  ('require_two_person_review', 'false'::jsonb,
   'Jika true, penyemak kandungan kurikulum mesti berbeza daripada pemasuk data.', false),
  ('quota_timezone', '"Asia/Kuala_Lumpur"'::jsonb,
   'Zon masa untuk mengira kuota tahunan dan had harian.', false);

create or replace function private.setting(p_key text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select value from public.system_settings where key = p_key;
$$;
revoke all on function private.setting(text) from public;

-- ---------------------------------------------------------------------
-- SCHOOLS & SCHOOL MEMBERS
-- ---------------------------------------------------------------------
create table public.schools (
  id          uuid primary key default gen_random_uuid(),
  school_code text not null unique check (school_code ~ '^[A-Z]{3}[0-9]{4}$'),
  name        text not null check (char_length(name) between 3 and 150),
  state       text not null check (state in (
                'Johor', 'Kedah', 'Kelantan', 'Melaka', 'Negeri Sembilan', 'Pahang', 'Perak', 'Perlis',
                'Pulau Pinang', 'Sabah', 'Sarawak', 'Selangor', 'Terengganu',
                'W.P. Kuala Lumpur', 'W.P. Labuan', 'W.P. Putrajaya')),
  district    text not null default '' check (char_length(district) <= 80),
  status      text not null default 'menunggu' check (status in ('menunggu', 'disahkan', 'ditolak')),
  created_by  uuid default auth.uid() references public.profiles (id) on delete set null,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index schools_name_idx on public.schools (lower(name));
create trigger schools_set_updated_at
  before update on public.schools
  for each row execute function private.set_updated_at();
create trigger schools_audit
  after update or delete on public.schools
  for each row execute function private.audit_trigger();

create table public.school_members (
  id         uuid primary key default gen_random_uuid(),
  school_id  uuid not null references public.schools (id) on delete cascade,
  user_id    uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (school_id, user_id)
);
create index school_members_user_idx on public.school_members (user_id);

-- ---------------------------------------------------------------------
-- GRANTS (Supabase memberi hak lalai yang luas; kita sempitkan)
-- ---------------------------------------------------------------------
revoke all on public.profiles, public.admin_users, public.audit_logs, public.system_settings,
              public.schools, public.school_members from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (full_name) on public.profiles to authenticated;
grant select on public.admin_users to authenticated;
grant insert, update, delete on public.admin_users to authenticated;          -- RLS: super_admin sahaja
grant select on public.audit_logs to authenticated;                           -- RLS: admin sahaja
grant select, insert, update, delete on public.system_settings to authenticated; -- RLS
grant select, insert, update, delete on public.schools to authenticated;      -- RLS
grant select, insert, delete on public.school_members to authenticated;       -- RLS

-- ---------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.admin_users enable row level security;
alter table public.audit_logs enable row level security;
alter table public.system_settings enable row level security;
alter table public.schools enable row level security;
alter table public.school_members enable row level security;

-- profiles
create policy profiles_select on public.profiles for select to authenticated
  using (id = (select auth.uid()) or (select private.is_admin()));
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = (select auth.uid()) and (select private.can_write()))
  with check (id = (select auth.uid()));

-- admin_users
create policy admin_users_select on public.admin_users for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin(array['super_admin'])));
create policy admin_users_insert on public.admin_users for insert to authenticated
  with check ((select private.is_admin(array['super_admin'])));
create policy admin_users_update on public.admin_users for update to authenticated
  using ((select private.is_admin(array['super_admin'])))
  with check ((select private.is_admin(array['super_admin'])));
create policy admin_users_delete on public.admin_users for delete to authenticated
  using ((select private.is_admin(array['super_admin'])) and user_id <> (select auth.uid()));

-- audit_logs
create policy audit_logs_select on public.audit_logs for select to authenticated
  using ((select private.is_admin()));

-- system_settings
create policy system_settings_select on public.system_settings for select to authenticated
  using (is_public or (select private.is_admin()));
create policy system_settings_write on public.system_settings for all to authenticated
  using ((select private.is_admin(array['super_admin'])))
  with check ((select private.is_admin(array['super_admin'])));

-- schools
create policy schools_select on public.schools for select to authenticated
  using (status = 'disahkan' or created_by = (select auth.uid()) or (select private.is_admin()));
create policy schools_insert on public.schools for insert to authenticated
  with check (created_by = (select auth.uid()) and status = 'menunggu' and (select private.can_write()));
create policy schools_admin_update on public.schools for update to authenticated
  using ((select private.is_admin(array['super_admin', 'support'])))
  with check ((select private.is_admin(array['super_admin', 'support'])));
create policy schools_admin_delete on public.schools for delete to authenticated
  using ((select private.is_admin(array['super_admin'])));

-- school_members
create policy school_members_select on public.school_members for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin()));
create policy school_members_insert on public.school_members for insert to authenticated
  with check (user_id = (select auth.uid()) and (select private.can_write()));
create policy school_members_delete on public.school_members for delete to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin(array['super_admin', 'support'])));
