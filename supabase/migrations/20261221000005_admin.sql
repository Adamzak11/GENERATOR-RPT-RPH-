-- =====================================================================
-- RPT & RPH Generator 2027 — Migrasi 5: Fungsi admin
-- Semua fungsi menyemak peranan di dalam pangkalan data dan menulis log audit.
-- =====================================================================

create or replace function private.require_admin(p_roles text[])
returns void
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_admin(p_roles) then
    raise exception 'Akses ditolak: peranan admin diperlukan.' using errcode = '42501';
  end if;
end;
$$;
revoke all on function private.require_admin(text[]) from public;
grant execute on function private.require_admin(text[]) to authenticated;

-- Super admin pertama: e-mel ditetapkan dalam system_settings.bootstrap_admin_email
-- (diisi terus dalam pangkalan data, tidak dalam kod). Hanya berfungsi jika belum ada super_admin.
create or replace function private.maybe_bootstrap_admin()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text := lower(coalesce(private.setting('bootstrap_admin_email') #>> '{}', ''));
begin
  if v_email <> '' and lower(new.email) = v_email
     and not exists (select 1 from public.admin_users where role = 'super_admin') then
    insert into public.admin_users (user_id, role) values (new.id, 'super_admin');
    perform private.write_audit('bootstrap_super_admin', 'admin_users', new.id::text, '{}'::jsonb);
  end if;
  return new;
end;
$$;
revoke all on function private.maybe_bootstrap_admin() from public;
create trigger profiles_bootstrap_admin
  after insert or update of email on public.profiles
  for each row execute function private.maybe_bootstrap_admin();

-- Statistik papan pemuka
create or replace function public.admin_dashboard_stats()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform private.require_admin(null);
  return jsonb_build_object(
    'teachers_total', (select count(*) from public.profiles),
    'teachers_suspended', (select count(*) from public.profiles where is_suspended),
    'pro_active', (select count(*) from public.profiles where pro_expires_at > now()),
    'pro_expired', (select count(*) from public.profiles where pro_expires_at <= now()),
    'payments_paid', (select count(*) from public.payments where status = 'paid'),
    'payments_pending', (select count(*) from public.payments where status = 'pending'),
    'payments_needs_review', (select count(*) from public.payments where status = 'needs_review'),
    'revenue_paid_sen', (select coalesce(sum(amount_sen), 0) from public.payments where status = 'paid'),
    'rpt_total', (select count(*) from public.rpt_documents),
    'rph_total', (select count(*) from public.rph_documents),
    'schools_pending', (select count(*) from public.schools where status = 'menunggu'),
    'subjects_ready', (select count(*) from public.subjects s where public.subject_generation_ready(s.id)),
    'subjects_unverified', (select count(*) from public.subjects where status = 'belum_disahkan')
  );
end;
$$;
revoke all on function public.admin_dashboard_stats() from public, anon;
grant execute on function public.admin_dashboard_stats() to authenticated;

-- Senarai guru (tanpa kandungan dokumen — privasi)
create or replace function public.admin_list_teachers(p_search text default '', p_limit integer default 50, p_offset integer default 0)
returns table (
  id uuid, email text, full_name text, pro_expires_at timestamptz, is_pro boolean, is_suspended boolean,
  admin_role text, rpt_count bigint, rph_count bigint, schools text, created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_q text := '%' || replace(replace(replace(left(coalesce(p_search, ''), 100), '\', '\\'), '%', '\%'), '_', '\_') || '%';
begin
  perform private.require_admin(null);
  return query
  select p.id, p.email, p.full_name, p.pro_expires_at, coalesce(p.pro_expires_at > now(), false), p.is_suspended,
         a.role,
         (select count(*) from public.rpt_documents r where r.owner_id = p.id),
         (select count(*) from public.rph_documents r where r.owner_id = p.id),
         (select string_agg(s.name, ', ') from public.school_members m join public.schools s on s.id = m.school_id where m.user_id = p.id),
         p.created_at
    from public.profiles p
    left join public.admin_users a on a.user_id = p.id
   where p.email ilike v_q or p.full_name ilike v_q
   order by p.created_at desc
   limit least(greatest(coalesce(p_limit, 50), 1), 200) offset greatest(coalesce(p_offset, 0), 0);
end;
$$;
revoke all on function public.admin_list_teachers(text, integer, integer) from public, anon;
grant execute on function public.admin_list_teachers(text, integer, integer) to authenticated;

-- Beri PRO secara manual (contoh: bayaran bermasalah yang disahkan secara manual)
create or replace function public.admin_grant_pro(p_user uuid, p_months integer, p_notes text)
returns timestamptz
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_current timestamptz;
  v_start   timestamptz;
  v_end     timestamptz;
  v_plan    uuid;
begin
  perform private.require_admin(array['super_admin']);
  if p_months is null or p_months < 1 or p_months > 24 then
    raise exception 'Bilangan bulan mesti antara 1 dan 24.';
  end if;
  if char_length(trim(coalesce(p_notes, ''))) < 5 then
    raise exception 'Sila nyatakan sebab (sekurang-kurangnya 5 aksara).';
  end if;
  select pro_expires_at into v_current from public.profiles where id = p_user for update;
  if not found then
    raise exception 'Guru tidak dijumpai.';
  end if;
  select id into v_plan from public.subscription_plans where code = 'pro';
  v_start := greatest(coalesce(v_current, now()), now());
  v_end := v_start + make_interval(months => p_months);
  insert into public.subscriptions (user_id, plan_id, period_start, period_end, source, granted_by, notes)
  values (p_user, v_plan, v_start, v_end, 'admin_grant', auth.uid(), left(p_notes, 1000));
  update public.profiles set pro_expires_at = v_end where id = p_user;
  perform private.write_audit('admin_grant_pro', 'profiles', p_user::text,
    jsonb_build_object('months', p_months, 'notes', left(p_notes, 1000), 'previous_expiry', v_current, 'new_expiry', v_end));
  return v_end;
end;
$$;
revoke all on function public.admin_grant_pro(uuid, integer, text) from public, anon;
grant execute on function public.admin_grant_pro(uuid, integer, text) to authenticated;

-- Gantung / aktifkan semula akaun guru
create or replace function public.admin_set_suspended(p_user uuid, p_suspended boolean, p_reason text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin(array['super_admin', 'support']);
  if p_user = auth.uid() then
    raise exception 'Anda tidak boleh menggantung akaun sendiri.';
  end if;
  if char_length(trim(coalesce(p_reason, ''))) < 5 then
    raise exception 'Sila nyatakan sebab (sekurang-kurangnya 5 aksara).';
  end if;
  update public.profiles set is_suspended = coalesce(p_suspended, false) where id = p_user;
  if not found then
    raise exception 'Guru tidak dijumpai.';
  end if;
  perform private.write_audit(case when p_suspended then 'admin_suspend' else 'admin_unsuspend' end,
                              'profiles', p_user::text, jsonb_build_object('reason', left(p_reason, 1000)));
end;
$$;
revoke all on function public.admin_set_suspended(uuid, boolean, text) from public, anon;
grant execute on function public.admin_set_suspended(uuid, boolean, text) to authenticated;

-- Selesaikan bayaran "needs_review" selepas admin menyemak di papan pemuka BCL.
create or replace function public.admin_resolve_payment(p_payment uuid, p_approve boolean, p_user uuid, p_notes text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pay    public.payments%rowtype;
  v_result jsonb;
begin
  perform private.require_admin(array['super_admin']);
  if char_length(trim(coalesce(p_notes, ''))) < 5 then
    raise exception 'Sila nyatakan catatan semakan (sekurang-kurangnya 5 aksara).';
  end if;
  select * into v_pay from public.payments where id = p_payment for update;
  if not found then
    raise exception 'Bayaran tidak dijumpai.';
  end if;
  if v_pay.status not in ('needs_review', 'pending', 'failed', 'expired') then
    raise exception 'Bayaran ini tidak memerlukan semakan (status: %).', v_pay.status;
  end if;

  if not coalesce(p_approve, false) then
    update public.payments set status = 'rejected', review_notes = left(p_notes, 2000) where id = p_payment;
    perform private.write_audit('admin_reject_payment', 'payments', p_payment::text, jsonb_build_object('notes', left(p_notes, 1000)));
    return jsonb_build_object('result', 'rejected');
  end if;

  if v_pay.bcl_order_number is null then
    raise exception 'Bayaran tiada nombor pesanan BCL. Gunakan "Beri PRO manual" jika perlu.';
  end if;
  if p_user is not null then
    if not exists (select 1 from public.profiles where id = p_user) then
      raise exception 'Guru tidak dijumpai.';
    end if;
    update public.payments set user_id = p_user where id = p_payment;
  end if;
  update public.payments set review_notes = left(p_notes, 2000) where id = p_payment;

  v_result := public.process_verified_payment(p_payment, v_pay.bcl_order_number, v_pay.bcl_transaction_id,
                                              v_pay.amount_sen, v_pay.payer_email, coalesce(v_pay.paid_at, now()));
  perform private.write_audit('admin_approve_payment', 'payments', p_payment::text,
    jsonb_build_object('notes', left(p_notes, 1000), 'result', v_result));
  return v_result;
end;
$$;
revoke all on function public.admin_resolve_payment(uuid, boolean, uuid, text) from public, anon;
grant execute on function public.admin_resolve_payment(uuid, boolean, uuid, text) to authenticated;

-- Tukar peranan admin (super_admin sahaja; melalui RLS jadual admin_users juga dilindungi)
create or replace function public.admin_set_role(p_user uuid, p_role text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_admin(array['super_admin']);
  if p_user = auth.uid() then
    raise exception 'Anda tidak boleh menukar peranan sendiri.';
  end if;
  if p_role is null then
    delete from public.admin_users where user_id = p_user;
  else
    if p_role not in ('super_admin', 'curriculum_admin', 'support') then
      raise exception 'Peranan tidak sah.';
    end if;
    insert into public.admin_users (user_id, role, granted_by) values (p_user, p_role, auth.uid())
    on conflict (user_id) do update set role = excluded.role, granted_by = excluded.granted_by, granted_at = now();
  end if;
end;
$$;
revoke all on function public.admin_set_role(uuid, text) from public, anon;
grant execute on function public.admin_set_role(uuid, text) to authenticated;

-- Fungsi pembantu yang tidak sepatutnya boleh dipanggil oleh sesiapa melalui API.
revoke all on function private.consume_quota(uuid, text, uuid) from authenticated, anon;
