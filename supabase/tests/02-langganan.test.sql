-- Ujian 2: Pembayaran, pembaharuan dan idempotensi
\set QUIET on
select tests.create_user('guru.a@ujian.test', 'Guru A') as ua \gset
select tests.create_user('guru.b@ujian.test', 'Guru B') as ub \gset
select id as pro_plan from public.subscription_plans where code = 'pro' \gset

-- Bayaran pertama (PRO belum pernah aktif): lanjut dari tarikh bayaran.
insert into public.payments (user_id, plan_id, amount_sen) values (:'ua', :'pro_plan', 1500) returning id as p1 \gset
select tests.login_service();
select public.process_verified_payment(:'p1', 'LINK-00001', 'tx1', 1500, 'guru.a@ujian.test', '2026-01-10 10:00+08') ->> 'result' as r1 \gset
select tests.eq(:'r1'::text, 'processed', 'bayaran sah diproses');
select tests.eq((select pro_expires_at from public.profiles where id = :'ua'), '2027-01-10 10:00+08'::timestamptz,
  'PRO tamat 12 bulan selepas tarikh bayaran');

-- Webhook berulang: TIDAK melanjutkan dua kali.
select public.process_verified_payment(:'p1', 'LINK-00001', 'tx1', 1500, 'guru.a@ujian.test', '2026-01-10 10:00+08') ->> 'result' as r2 \gset
select tests.eq(:'r2'::text, 'already_processed', 'pemprosesan kali kedua dikesan sebagai pendua');
select tests.eq((select pro_expires_at from public.profiles where id = :'ua'), '2027-01-10 10:00+08'::timestamptz,
  'tarikh tamat tidak berubah selepas pendua');
select tests.eq((select count(*)::int from public.subscriptions where user_id = :'ua'), 1, 'hanya satu rekod langganan');

-- Nombor pesanan BCL yang sama untuk bayaran lain ditolak.
select tests.logout();
insert into public.payments (user_id, plan_id, amount_sen) values (:'ua', :'pro_plan', 1500) returning id as p2 \gset
select tests.login_service();
select tests.throws(format('select public.process_verified_payment(%L, ''LINK-00001'', ''tx9'', 1500, ''a@b.c'', now())', :'p2'),
  'nombor pesanan BCL yang sama tidak boleh digunakan semula', 'telah digunakan');

-- Jumlah salah ditolak.
select tests.throws(format('select public.process_verified_payment(%L, ''LINK-00002'', ''tx2'', 100, ''a@b.c'', now())', :'p2'),
  'jumlah bayaran salah ditolak', 'tidak sepadan');

-- Pembaharuan SEMASA masih aktif: lanjut dari tarikh tamat sedia ada.
select tests.eq(public.process_verified_payment(:'p2', 'LINK-00002', 'tx2', 1500, 'guru.a@ujian.test', '2026-06-01 09:00+08') ->> 'result',
  'processed', 'pembaharuan semasa aktif diproses');
select tests.eq((select pro_expires_at from public.profiles where id = :'ua'), '2028-01-10 10:00+08'::timestamptz,
  'pembaharuan semasa aktif dilanjutkan dari tarikh tamat (bukan tarikh bayaran)');
select tests.logout();

-- Pembaharuan SELEPAS tamat: lanjut dari tarikh bayaran.
update public.profiles set pro_expires_at = '2026-12-01 00:00+08' where id = :'ub';
insert into public.payments (user_id, plan_id, amount_sen) values (:'ub', :'pro_plan', 1500) returning id as p3 \gset
select tests.login_service();
select public.process_verified_payment(:'p3', 'LINK-00003', 'tx3', 1500, 'guru.b@ujian.test', now() - interval '1 hour');
select tests.ok((select pro_expires_at from public.profiles where id = :'ub') between now() + interval '12 months' - interval '2 hours'
                                                                                 and now() + interval '12 months',
  'pembaharuan selepas tamat dilanjutkan dari tarikh bayaran');
select tests.logout();

-- Status PRO dikira daripada masa sebenar.
update public.profiles set pro_expires_at = now() - interval '1 second' where id = :'ub';
select tests.login(:'ub');
select tests.eq((public.my_subscription() ->> 'is_pro')::boolean, false, 'PRO yang tamat kembali ke PERCUMA secara automatik');
select tests.eq(public.my_subscription() ->> 'plan', 'free', 'pelan dipaparkan sebagai free');
select tests.eq((select count(*)::int from public.payments), 1, 'guru B hanya nampak bayaran sendiri');
select tests.eq((select count(*)::int from public.subscriptions), 1, 'guru B hanya nampak langganan sendiri');
select tests.eq((select count(*)::int from public.webhook_events), 0, 'guru tidak nampak webhook_events');
select tests.eq(tests.affected(format('update public.payments set status = ''needs_review'' where id = %L', :'p3')), 0,
  'guru TIDAK boleh menukar status bayaran sendiri');
select tests.logout();

select tests.login(:'ua');
select tests.eq((public.my_subscription() ->> 'is_pro')::boolean, true, 'guru A ialah PRO');
select tests.logout();

-- Webhook pendua: kunci unik
insert into public.webhook_events (event_type, external_id, dedupe_key, payload) values ('payment-success', 'LINK-1', 'payment-success:LINK-1', '{}');
select tests.throws('insert into public.webhook_events (event_type, external_id, dedupe_key, payload) values (''payment-success'', ''LINK-1'', ''payment-success:LINK-1'', ''{}'')',
  'acara webhook pendua ditolak oleh kunci unik', 'duplicate key');
