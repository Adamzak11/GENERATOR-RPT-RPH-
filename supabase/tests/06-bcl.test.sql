-- Ujian 6: Padanan bayaran BCL (apply_bcl_payment)
\set QUIET on
select tests.create_user('guru.a@ujian.test', 'Guru A') as ua \gset
select tests.create_user('Guru.B@Ujian.test', 'Guru B') as ub \gset
select tests.create_user('kembar@ujian.test', 'Kembar 1') as k1 \gset
update public.subscription_plans set bcl_form_id = 26005 where code = 'pro';
select id as pro_plan from public.subscription_plans where code = 'pro' \gset

-- Guru/anon TIDAK boleh memanggil fungsi ini.
select tests.login(:'ua');
select tests.throws('select public.apply_bcl_payment(''LINK-1'', ''t'', 1500, ''MYR'', ''guru.a@ujian.test'', now(), 26005, true)',
  'guru tidak boleh memanggil apply_bcl_payment', 'permission denied');
select tests.logout();
select tests.login_anon();
select tests.throws('select public.apply_bcl_payment(''LINK-1'', ''t'', 1500, ''MYR'', ''guru.a@ujian.test'', now(), 26005, true)',
  'anon tidak boleh memanggil apply_bcl_payment', 'permission denied');
select tests.logout();

-- Guru A mencipta checkout (rekod pending) kemudian membayar.
insert into public.payments (user_id, plan_id, amount_sen) values (:'ua', :'pro_plan', 1500) returning id as pa \gset
select tests.login_service();
select public.apply_bcl_payment('LINK-10001', 'tx-a', 1500, 'MYR', 'GURU.A@ujian.test', now() - interval '5 minutes', 26005, true) as r \gset
select tests.eq((:'r'::jsonb) ->> 'result', 'processed', 'bayaran sah dipadankan dan diproses');
select tests.eq(((:'r'::jsonb) ->> 'payment_id')::uuid, :'pa'::uuid, 'rekod pending guru digunakan semula (bukan rekod baharu)');
select tests.ok((select pro_expires_at > now() + interval '11 months' from public.profiles where id = :'ua'), 'PRO guru A aktif');

-- Webhook / semakan berulang: idempoten.
select tests.eq(public.apply_bcl_payment('LINK-10001', 'tx-a', 1500, 'MYR', 'guru.a@ujian.test', now(), 26005, true) ->> 'result',
  'already_processed', 'pesanan yang sama tidak diproses dua kali');
select tests.eq((select count(*)::int from public.subscriptions where user_id = :'ua'), 1, 'hanya satu tempoh PRO untuk guru A');

-- Guru B membayar tanpa rekod pending (contoh: buka borang terus) → rekod dicipta, e-mel tidak sensitif huruf.
select public.apply_bcl_payment('LINK-10002', 'tx-b', 1500, 'MYR', 'guru.b@ujian.test', now() - interval '1 minute', 26005, true) ->> 'result' as rb \gset
select tests.eq(:'rb'::text, 'processed', 'bayaran tanpa rekod pending dipadankan melalui e-mel');
select tests.ok((select pro_expires_at > now() from public.profiles where id = :'ub'), 'PRO guru B aktif');

-- Jumlah salah → needs_review, PRO TIDAK diaktifkan.
select public.apply_bcl_payment('LINK-10003', 'tx-c', 100, 'MYR', 'kembar@ujian.test', now(), 26005, true) as rc \gset
select tests.eq((:'rc'::jsonb) ->> 'result', 'needs_review', 'jumlah salah dihantar untuk semakan');
select tests.ok((select pro_expires_at is null from public.profiles where id = :'k1'), 'PRO tidak aktif untuk jumlah salah');

-- Borang lain → needs_review.
select tests.eq(public.apply_bcl_payment('LINK-10004', 'tx-d', 1500, 'MYR', 'kembar@ujian.test', now(), 99999, true) ->> 'result',
  'needs_review', 'borang BCL lain dihantar untuk semakan');
-- Transaksi mod ujian → needs_review.
select tests.eq(public.apply_bcl_payment('LINK-10005', 'tx-e', 1500, 'MYR', 'kembar@ujian.test', now(), 26005, false) ->> 'result',
  'needs_review', 'transaksi mod ujian dihantar untuk semakan');
select tests.ok((select pro_expires_at is null from public.profiles where id = :'k1'), 'PRO masih tidak aktif');

-- E-mel tidak dikenali → needs_review dengan user_id kosong.
select public.apply_bcl_payment('LINK-10006', 'tx-f', 1500, 'MYR', 'orang.lain@contoh.test', now(), 26005, true) as rf \gset
select tests.eq((:'rf'::jsonb) ->> 'result', 'needs_review', 'e-mel tidak dikenali dihantar untuk semakan');
select tests.ok((select user_id is null and status = 'needs_review' from public.payments where bcl_order_number = 'LINK-10006'),
  'bayaran tanpa padanan disimpan tanpa guru');
select tests.throws('select public.apply_bcl_payment(''bad order!'', ''t'', 1500, ''MYR'', ''x@y.z'', now(), 26005, true)',
  'nombor pesanan tidak sah ditolak', 'tidak sah');
select tests.logout();

-- Admin menyelesaikan bayaran tanpa padanan → diproses sekali sahaja.
select tests.create_user('admin@ujian.test', 'Admin') as adm \gset
insert into public.admin_users (user_id, role) values (:'adm', 'super_admin');
select id as pf from public.payments where bcl_order_number = 'LINK-10006' \gset
select tests.login(:'adm');
select tests.eq(public.admin_resolve_payment(:'pf', true, :'k1', 'Disemak di papan pemuka BCL') ->> 'result', 'processed',
  'admin memadankan bayaran kepada guru yang betul');
select tests.logout();
select tests.ok((select pro_expires_at > now() from public.profiles where id = :'k1'), 'PRO aktif selepas semakan admin');
select tests.login_service();
select tests.eq(public.apply_bcl_payment('LINK-10006', 'tx-f', 1500, 'MYR', 'orang.lain@contoh.test', now(), 26005, true) ->> 'result',
  'already_processed', 'webhook lewat selepas semakan admin tidak memproses semula');

-- Semakan oleh guru sendiri: e-mel mesti sepadan dengan akaun yang meminta.
select tests.throws(format('select public.apply_bcl_payment(''LINK-10007'', ''tx-g'', 1500, ''MYR'', ''guru.a@ujian.test'', now(), 26005, true, %L)', :'ub'),
  'guru tidak boleh menuntut bayaran orang lain', 'tidak sepadan');
select tests.ok(not exists (select 1 from public.payments where bcl_order_number = 'LINK-10007'),
  'tuntutan yang ditolak tidak mencipta rekod');
select tests.throws(format('select public.apply_bcl_payment(''LINK-10001'', ''tx-a'', 1500, ''MYR'', ''guru.a@ujian.test'', now(), 26005, true, %L)', :'ub'),
  'guru tidak boleh menuntut bayaran yang sudah diproses milik orang lain', 'bukan milik');

-- Bayaran pending lama tamat tempoh.
insert into public.payments (user_id, plan_id, amount_sen, created_at) values (:'ub', :'pro_plan', 1500, now() - interval '8 days');
select tests.eq(public.expire_stale_payments(), 1, 'bayaran pending lama ditanda tamat');
select tests.logout();
