-- =====================================================================
-- RPT & RPH Generator 2027 — Migrasi 6: Padanan bayaran BCL
-- Dipanggil oleh Edge Function SELEPAS transaksi disahkan terus dengan API BCL.
-- Hanya service_role boleh memanggilnya.
-- =====================================================================

create or replace function public.apply_bcl_payment(
  p_order        text,
  p_txn_id       text,
  p_amount_sen   integer,
  p_currency     text,
  p_payer_email  text,
  p_paid_at      timestamptz,
  p_form_id      integer,
  p_is_live      boolean,
  p_requested_by uuid default null   -- diisi jika guru sendiri meminta semakan
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_plan    public.subscription_plans%rowtype;
  v_pay     public.payments%rowtype;
  v_email   text := lower(trim(coalesce(p_payer_email, '')));
  v_user    uuid;
  v_matches integer;
  v_reasons text[] := '{}';
  v_result  jsonb;
begin
  if p_order is null or p_order !~ '^[A-Za-z0-9_-]{3,60}$' then
    raise exception 'Nombor pesanan BCL tidak sah.';
  end if;
  if p_txn_id is not null and char_length(p_txn_id) > 100 then
    raise exception 'ID transaksi BCL tidak sah.';
  end if;

  select * into v_plan from public.subscription_plans where code = 'pro';

  -- Sudah diproses? (idempoten)
  select * into v_pay from public.payments where bcl_order_number = p_order for update;
  if found and v_pay.status = 'paid' then
    if p_requested_by is not null and v_pay.user_id is distinct from p_requested_by then
      raise exception 'Bayaran ini bukan milik akaun anda.';
    end if;
    return jsonb_build_object('result', 'already_processed', 'payment_id', v_pay.id);
  end if;
  if found and v_pay.status = 'rejected' then
    return jsonb_build_object('result', 'rejected', 'payment_id', v_pay.id);
  end if;

  -- Padankan e-mel pembayar dengan TEPAT satu akaun.
  select count(*), min(id::text)::uuid into v_matches, v_user
    from public.profiles where lower(email) = v_email and v_email <> '';
  if v_matches <> 1 then
    v_user := null;
  end if;

  if p_requested_by is not null and (v_user is null or v_user <> p_requested_by) then
    raise exception 'E-mel pembayar tidak sepadan dengan e-mel akaun anda. Sila hubungi admin.';
  end if;

  -- Semakan yang mesti lulus sebelum PRO diaktifkan.
  if v_plan.bcl_form_id is null or p_form_id is distinct from v_plan.bcl_form_id then
    v_reasons := array_append(v_reasons, 'Borang BCL tidak sepadan dengan borang PRO.');
  end if;
  if not coalesce(p_is_live, false) then
    v_reasons := array_append(v_reasons, 'Transaksi mod ujian (bukan live).');
  end if;
  if coalesce(p_currency, '') <> 'MYR' then
    v_reasons := array_append(v_reasons, 'Mata wang bukan MYR.');
  end if;
  if p_amount_sen is distinct from v_plan.price_sen then
    v_reasons := array_append(v_reasons, format('Jumlah %s sen tidak sepadan dengan harga %s sen.', p_amount_sen, v_plan.price_sen));
  end if;
  if v_user is null then
    v_reasons := array_append(v_reasons, case when v_matches = 0 then 'Tiada akaun dengan e-mel pembayar.'
                                   else 'Lebih daripada satu akaun dengan e-mel pembayar.' end);
  end if;

  -- Pilih rekod bayaran: sedia ada (ikut pesanan) → pending terkini guru → baharu.
  if v_pay.id is null and v_user is not null then
    select * into v_pay from public.payments
     where user_id = v_user and plan_id = v_plan.id and status = 'pending' and bcl_order_number is null
       and created_at > now() - interval '30 days'
     order by created_at desc limit 1
     for update;
  end if;
  if v_pay.id is null then
    insert into public.payments (user_id, plan_id, amount_sen, status, bcl_order_number, payer_email, paid_at)
    values (v_user, v_plan.id, greatest(coalesce(p_amount_sen, 0), 0), 'pending', p_order, left(v_email, 320), p_paid_at)
    returning * into v_pay;
  else
    update public.payments
       set bcl_order_number = p_order,
           user_id = coalesce(user_id, v_user),
           payer_email = left(v_email, 320),
           paid_at = coalesce(p_paid_at, paid_at)
     where id = v_pay.id
     returning * into v_pay;
  end if;

  if array_length(v_reasons, 1) is not null then
    update public.payments
       set status = 'needs_review',
           review_notes = left(array_to_string(v_reasons, ' '), 2000)
     where id = v_pay.id;
    return jsonb_build_object('result', 'needs_review', 'payment_id', v_pay.id, 'reasons', to_jsonb(v_reasons));
  end if;

  begin
    v_result := public.process_verified_payment(v_pay.id, p_order, p_txn_id, p_amount_sen, v_email, p_paid_at);
  exception when others then
    update public.payments
       set status = 'needs_review', review_notes = left('Ralat pemprosesan: ' || sqlerrm, 2000)
     where id = v_pay.id;
    return jsonb_build_object('result', 'needs_review', 'payment_id', v_pay.id, 'reasons', jsonb_build_array(sqlerrm));
  end;
  return v_result;
end;
$$;
revoke all on function public.apply_bcl_payment(text, text, integer, text, text, timestamptz, integer, boolean, uuid)
  from public, anon, authenticated;
grant execute on function public.apply_bcl_payment(text, text, integer, text, text, timestamptz, integer, boolean, uuid)
  to service_role;

-- Bayaran pending yang lama (> 7 hari, tiada nombor pesanan) ditanda "expired".
create or replace function public.expire_stale_payments()
returns integer
language sql
security definer
set search_path = ''
as $$
  with x as (
    update public.payments set status = 'expired'
     where status = 'pending' and bcl_order_number is null and created_at < now() - interval '7 days'
    returning 1
  )
  select count(*)::integer from x;
$$;
revoke all on function public.expire_stale_payments() from public, anon, authenticated;
grant execute on function public.expire_stale_payments() to service_role;
