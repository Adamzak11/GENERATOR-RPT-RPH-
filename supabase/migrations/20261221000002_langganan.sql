-- =====================================================================
-- RPT & RPH Generator 2027 — Migrasi 2: Langganan, pembayaran, kuota
-- =====================================================================

-- ---------------------------------------------------------------------
-- SUBSCRIPTION PLANS
-- ---------------------------------------------------------------------
create table public.subscription_plans (
  id               uuid primary key default gen_random_uuid(),
  code             text not null unique check (code in ('free', 'pro')),
  name             text not null check (char_length(name) between 2 and 60),
  price_sen        integer not null check (price_sen >= 0 and price_sen <= 100000),
  duration_months  integer not null check (duration_months between 0 and 36),
  rpt_quota        integer check (rpt_quota is null or rpt_quota >= 0),   -- setahun; null = tiada had
  rph_quota        integer check (rph_quota is null or rph_quota >= 0),   -- setahun; null = tiada had
  daily_doc_limit  integer not null default 50 check (daily_doc_limit between 1 and 10000), -- polisi penggunaan wajar
  bcl_form_id      integer,
  bcl_form_url     text check (bcl_form_url is null or bcl_form_url ~ '^https://[a-z0-9.-]+\.bcl\.my/form/[A-Za-z0-9_-]+$'),
  is_active        boolean not null default true,
  updated_at       timestamptz not null default now()
);
create trigger subscription_plans_set_updated_at
  before update on public.subscription_plans
  for each row execute function private.set_updated_at();
create trigger subscription_plans_audit
  after insert or update or delete on public.subscription_plans
  for each row execute function private.audit_trigger();

-- Nilai awal. KUOTA PERCUMA ialah nilai sementara — admin boleh ubah di papan pemuka.
insert into public.subscription_plans (code, name, price_sen, duration_months, rpt_quota, rph_quota, daily_doc_limit) values
  ('free', 'Percuma', 0,    0,  3,    30,   20),
  ('pro',  'PRO',     1500, 12, null, null, 50);

-- ---------------------------------------------------------------------
-- PAYMENTS
-- ---------------------------------------------------------------------
create table public.payments (
  id                 uuid primary key default gen_random_uuid(),
  user_id            uuid references public.profiles (id) on delete set null,
  plan_id            uuid not null references public.subscription_plans (id),
  reference          text not null unique default replace(gen_random_uuid()::text, '-', ''),
  status             text not null default 'pending'
                       check (status in ('pending', 'paid', 'failed', 'expired', 'needs_review', 'rejected')),
  amount_sen         integer not null check (amount_sen >= 0),
  currency           text not null default 'MYR' check (currency = 'MYR'),
  bcl_order_number   text unique check (bcl_order_number is null or bcl_order_number ~ '^[A-Za-z0-9_-]{3,60}$'),
  bcl_transaction_id text unique check (bcl_transaction_id is null or char_length(bcl_transaction_id) <= 100),
  payer_email        text check (payer_email is null or char_length(payer_email) <= 320),
  paid_at            timestamptz,
  verified_at        timestamptz,
  review_notes       text not null default '' check (char_length(review_notes) <= 2000),
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now()
);
create index payments_user_idx on public.payments (user_id, created_at desc);
create index payments_status_idx on public.payments (status, created_at desc);
create trigger payments_set_updated_at
  before update on public.payments
  for each row execute function private.set_updated_at();
create trigger payments_audit
  after update of status on public.payments
  for each row when (old.status is distinct from new.status)
  execute function private.audit_trigger();

-- ---------------------------------------------------------------------
-- SUBSCRIPTIONS (lejar tempoh PRO)
-- ---------------------------------------------------------------------
create table public.subscriptions (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid not null references public.profiles (id) on delete cascade,
  plan_id      uuid not null references public.subscription_plans (id),
  payment_id   uuid unique references public.payments (id) on delete restrict, -- SATU bayaran = SATU lanjutan
  period_start timestamptz not null,
  period_end   timestamptz not null,
  source       text not null check (source in ('payment', 'admin_grant')),
  granted_by   uuid references public.profiles (id) on delete set null,
  notes        text not null default '' check (char_length(notes) <= 1000),
  created_at   timestamptz not null default now(),
  check (period_end > period_start),
  check ((source = 'payment') = (payment_id is not null))
);
create index subscriptions_user_idx on public.subscriptions (user_id, period_end desc);
create trigger subscriptions_audit
  after insert on public.subscriptions
  for each row execute function private.audit_trigger();

-- ---------------------------------------------------------------------
-- WEBHOOK EVENTS (idempotensi)
-- ---------------------------------------------------------------------
create table public.webhook_events (
  id            uuid primary key default gen_random_uuid(),
  provider      text not null default 'bcl' check (provider in ('bcl')),
  event_type    text not null check (char_length(event_type) <= 60),
  external_id   text not null check (char_length(external_id) <= 100),
  dedupe_key    text not null unique check (char_length(dedupe_key) <= 200),
  payload       jsonb not null,
  outcome       text not null default 'received'
                  check (outcome in ('received', 'processed', 'duplicate', 'ignored', 'rejected', 'needs_review', 'error')),
  error_message text not null default '' check (char_length(error_message) <= 2000),
  payment_id    uuid references public.payments (id) on delete set null,
  received_at   timestamptz not null default now(),
  processed_at  timestamptz
);
create index webhook_events_received_idx on public.webhook_events (received_at desc);

-- ---------------------------------------------------------------------
-- USAGE EVENTS (asas pengiraan kuota)
-- ---------------------------------------------------------------------
create table public.usage_events (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  kind        text not null check (kind in ('rpt_created', 'rph_created', 'export')),
  document_id uuid,
  created_at  timestamptz not null default now()
);
create index usage_events_user_kind_idx on public.usage_events (user_id, kind, created_at desc);

-- ---------------------------------------------------------------------
-- FUNGSI: status pelan & kuota
-- ---------------------------------------------------------------------
create or replace function private.is_pro(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select p.pro_expires_at > now() from public.profiles p where p.id = p_user), false);
$$;
revoke all on function private.is_pro(uuid) from public;

create or replace function private.quota_tz()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(private.setting('quota_timezone') #>> '{}', 'Asia/Kuala_Lumpur');
$$;
revoke all on function private.quota_tz() from public;

-- Semak kuota & had harian, kemudian rekod penggunaan. Dipanggil oleh trigger dokumen.
create or replace function private.consume_quota(p_user uuid, p_kind text, p_document uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_plan       public.subscription_plans%rowtype;
  v_tz         text := private.quota_tz();
  v_year_start timestamptz;
  v_day_start  timestamptz;
  v_used       integer;
  v_today      integer;
  v_quota      integer;
begin
  if p_kind not in ('rpt_created', 'rph_created') then
    raise exception 'Jenis kuota tidak sah.';
  end if;

  -- Elak dua permintaan serentak memintas kuota.
  perform pg_advisory_xact_lock(hashtextextended('quota:' || p_user::text, 0));

  select * into v_plan from public.subscription_plans
   where code = case when private.is_pro(p_user) then 'pro' else 'free' end;
  if not found then
    raise exception 'Pelan langganan tidak dijumpai.';
  end if;

  v_year_start := (date_trunc('year', now() at time zone v_tz)) at time zone v_tz;
  v_day_start  := (date_trunc('day',  now() at time zone v_tz)) at time zone v_tz;

  select count(*) into v_today from public.usage_events
   where user_id = p_user and kind in ('rpt_created', 'rph_created') and created_at >= v_day_start;
  if v_today >= v_plan.daily_doc_limit then
    raise exception 'HAD_HARIAN: Had penggunaan harian (% dokumen) telah dicapai. Cuba lagi esok.', v_plan.daily_doc_limit
      using errcode = 'P0001';
  end if;

  v_quota := case p_kind when 'rpt_created' then v_plan.rpt_quota else v_plan.rph_quota end;
  if v_quota is not null then
    select count(*) into v_used from public.usage_events
     where user_id = p_user and kind = p_kind and created_at >= v_year_start;
    if v_used >= v_quota then
      raise exception 'KUOTA_HABIS: Kuota % tahun ini (% dokumen) telah habis. Naik taraf ke PRO untuk kuota lebih tinggi.',
        case p_kind when 'rpt_created' then 'RPT' else 'RPH' end, v_quota
        using errcode = 'P0001';
    end if;
  end if;

  insert into public.usage_events (user_id, kind, document_id) values (p_user, p_kind, p_document);
end;
$$;
revoke all on function private.consume_quota(uuid, text, uuid) from public;

-- Ringkasan langganan untuk pengguna semasa (dipaparkan di "Langganan Saya").
create or replace function public.my_subscription()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_pro  boolean;
  v_plan public.subscription_plans%rowtype;
  v_tz   text := private.quota_tz();
  v_ys   timestamptz;
  v_exp  timestamptz;
begin
  if v_uid is null then
    raise exception 'Sila log masuk.' using errcode = '42501';
  end if;
  v_pro := private.is_pro(v_uid);
  select * into v_plan from public.subscription_plans where code = case when v_pro then 'pro' else 'free' end;
  select pro_expires_at into v_exp from public.profiles where id = v_uid;
  v_ys := (date_trunc('year', now() at time zone v_tz)) at time zone v_tz;
  return jsonb_build_object(
    'plan', v_plan.code,
    'plan_name', v_plan.name,
    'is_pro', v_pro,
    'pro_expires_at', v_exp,
    'rpt_quota', v_plan.rpt_quota,
    'rph_quota', v_plan.rph_quota,
    'daily_doc_limit', v_plan.daily_doc_limit,
    'rpt_used', (select count(*) from public.usage_events where user_id = v_uid and kind = 'rpt_created' and created_at >= v_ys),
    'rph_used', (select count(*) from public.usage_events where user_id = v_uid and kind = 'rph_created' and created_at >= v_ys)
  );
end;
$$;
revoke all on function public.my_subscription() from public, anon;
grant execute on function public.my_subscription() to authenticated;

-- ---------------------------------------------------------------------
-- FUNGSI PELAYAN: lanjutkan PRO selepas bayaran DISAHKAN dengan API BCL.
-- Hanya service_role (Edge Function) boleh memanggilnya.
-- Idempoten: bayaran yang sama tidak akan melanjutkan dua kali.
-- ---------------------------------------------------------------------
create or replace function public.process_verified_payment(
  p_payment_id         uuid,
  p_bcl_order_number   text,
  p_bcl_transaction_id text,
  p_amount_sen         integer,
  p_payer_email        text,
  p_paid_at            timestamptz
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_pay       public.payments%rowtype;
  v_plan      public.subscription_plans%rowtype;
  v_current   timestamptz;
  v_start     timestamptz;
  v_end       timestamptz;
begin
  select * into v_pay from public.payments where id = p_payment_id for update;
  if not found then
    raise exception 'Rekod bayaran tidak dijumpai.';
  end if;
  if v_pay.status = 'paid' then
    return jsonb_build_object('result', 'already_processed', 'payment_id', v_pay.id);
  end if;
  if v_pay.status not in ('pending', 'needs_review', 'expired', 'failed') then
    raise exception 'Status bayaran tidak membenarkan pemprosesan: %', v_pay.status;
  end if;
  if v_pay.user_id is null then
    raise exception 'Bayaran belum dipadankan dengan mana-mana guru.';
  end if;
  if exists (select 1 from public.payments where bcl_order_number = p_bcl_order_number and id <> v_pay.id) then
    raise exception 'Nombor pesanan BCL ini telah digunakan untuk bayaran lain.';
  end if;

  select * into v_plan from public.subscription_plans where id = v_pay.plan_id;
  if v_plan.code <> 'pro' or v_plan.duration_months < 1 then
    raise exception 'Pelan bayaran tidak sah.';
  end if;
  if p_amount_sen <> v_plan.price_sen then
    raise exception 'Jumlah bayaran (% sen) tidak sepadan dengan harga pelan (% sen).', p_amount_sen, v_plan.price_sen;
  end if;
  if p_paid_at is null or p_paid_at > now() + interval '10 minutes' then
    raise exception 'Masa bayaran tidak sah.';
  end if;

  -- Kunci profil supaya pembaharuan serentak dikira dengan betul.
  select pro_expires_at into v_current from public.profiles where id = v_pay.user_id for update;

  -- Masih aktif → lanjut dari tarikh tamat. Sudah tamat → lanjut dari tarikh bayaran.
  v_start := greatest(coalesce(v_current, p_paid_at), p_paid_at);
  v_end   := v_start + make_interval(months => v_plan.duration_months);

  update public.payments
     set status = 'paid',
         bcl_order_number = p_bcl_order_number,
         bcl_transaction_id = p_bcl_transaction_id,
         payer_email = left(p_payer_email, 320),
         paid_at = p_paid_at,
         verified_at = now(),
         amount_sen = p_amount_sen
   where id = v_pay.id;

  insert into public.subscriptions (user_id, plan_id, payment_id, period_start, period_end, source)
  values (v_pay.user_id, v_plan.id, v_pay.id, v_start, v_end, 'payment');

  update public.profiles set pro_expires_at = v_end where id = v_pay.user_id;

  perform private.write_audit('payment_processed', 'payments', v_pay.id::text,
    jsonb_build_object('order', p_bcl_order_number, 'period_start', v_start, 'period_end', v_end, 'previous_expiry', v_current));

  return jsonb_build_object('result', 'processed', 'payment_id', v_pay.id, 'pro_expires_at', v_end);
end;
$$;
revoke all on function public.process_verified_payment(uuid, text, text, integer, text, timestamptz) from public, anon, authenticated;
grant execute on function public.process_verified_payment(uuid, text, text, integer, text, timestamptz) to service_role;

-- ---------------------------------------------------------------------
-- GRANTS & RLS
-- ---------------------------------------------------------------------
revoke all on public.subscription_plans, public.payments, public.subscriptions,
              public.webhook_events, public.usage_events from anon, authenticated;

grant select on public.subscription_plans to anon, authenticated;
grant update on public.subscription_plans to authenticated;   -- RLS: super_admin
grant select on public.payments to authenticated;
grant update (status, review_notes) on public.payments to authenticated;  -- RLS: admin; ubah status melalui fungsi admin
grant select on public.subscriptions to authenticated;
grant select on public.webhook_events to authenticated;       -- RLS: admin
grant select on public.usage_events to authenticated;

alter table public.subscription_plans enable row level security;
alter table public.payments enable row level security;
alter table public.subscriptions enable row level security;
alter table public.webhook_events enable row level security;
alter table public.usage_events enable row level security;

create policy plans_select on public.subscription_plans for select to anon, authenticated
  using (is_active or (select private.is_admin()));
create policy plans_admin_update on public.subscription_plans for update to authenticated
  using ((select private.is_admin(array['super_admin'])))
  with check ((select private.is_admin(array['super_admin'])));

create policy payments_select on public.payments for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin(array['super_admin', 'support'])));
create policy payments_admin_update on public.payments for update to authenticated
  using ((select private.is_admin(array['super_admin', 'support'])) and status <> 'paid')
  with check ((select private.is_admin(array['super_admin', 'support'])) and status in ('needs_review', 'rejected', 'expired', 'failed', 'pending'));

create policy subscriptions_select on public.subscriptions for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin(array['super_admin', 'support'])));

create policy webhook_events_select on public.webhook_events for select to authenticated
  using ((select private.is_admin(array['super_admin', 'support'])));

create policy usage_events_select on public.usage_events for select to authenticated
  using (user_id = (select auth.uid()) or (select private.is_admin()));
