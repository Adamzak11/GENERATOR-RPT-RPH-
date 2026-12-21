-- Ujian 1: RLS asas, profil, perlindungan lajur, log audit
\set QUIET on
select tests.create_user('guru.a@ujian.test', 'Guru A') as ua \gset
select tests.create_user('guru.b@ujian.test', 'Guru B') as ub \gset

-- Setiap jadual dalam skema public MESTI mempunyai RLS.
select tests.eq(
  (select count(*)::int from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity),
  0, 'semua jadual public mempunyai RLS');

-- Setiap fungsi SECURITY DEFINER mesti menetapkan search_path.
select tests.eq(
  (select count(*)::int from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private') and p.prosecdef
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')),
  0, 'semua fungsi SECURITY DEFINER menetapkan search_path');

-- Profil dicipta automatik.
select tests.eq((select count(*)::int from public.profiles), 2, 'profil dicipta automatik untuk pengguna baharu');
select tests.eq((select full_name from public.profiles where id = :'ua'), 'Guru A', 'nama penuh diambil daripada metadata');

-- Pelawat tanpa log masuk
select tests.login_anon();
select tests.throws('select * from public.profiles', 'anon tidak boleh membaca profiles', 'permission denied');
select tests.throws('select * from public.rpt_documents', 'anon tidak boleh membaca rpt_documents', 'permission denied');
select tests.throws('select public.my_subscription()', 'anon tidak boleh memanggil my_subscription', 'permission denied');
select tests.eq((select count(*)::int from public.subscription_plans), 2, 'anon boleh melihat pelan harga');
select tests.logout();

-- Guru A
select tests.login(:'ua');
select tests.eq((select count(*)::int from public.profiles), 1, 'guru A hanya nampak profil sendiri');
select tests.eq(tests.affected(format('update public.profiles set full_name = %L where id = %L', 'Cikgu A', :'ua')), 1,
  'guru A boleh menukar nama sendiri');
select tests.eq(tests.affected(format('update public.profiles set full_name = %L where id = %L', 'Diceroboh', :'ub')), 0,
  'guru A TIDAK boleh menukar profil guru B');
select tests.throws(format('update public.profiles set pro_expires_at = now() + interval ''10 years'' where id = %L', :'ua'),
  'guru A TIDAK boleh menukar pro_expires_at sendiri', 'permission denied');
select tests.throws(format('update public.profiles set is_suspended = false where id = %L', :'ua'),
  'guru A TIDAK boleh menukar is_suspended', 'permission denied');
select tests.throws(format('update public.profiles set email = %L where id = %L', 'lain@ujian.test', :'ua'),
  'guru A TIDAK boleh menukar e-mel profil terus', 'permission denied');
select tests.throws(format('insert into public.admin_users (user_id, role) values (%L, ''super_admin'')', :'ua'),
  'guru A TIDAK boleh melantik diri sebagai admin', 'row-level security');
select tests.eq((select count(*)::int from public.audit_logs), 0, 'guru A tidak nampak log audit');
select tests.throws('select public.process_verified_payment(gen_random_uuid(), ''X'', null, 1500, ''a@b.c'', now())',
  'guru A TIDAK boleh memanggil process_verified_payment', 'permission denied');
select tests.throws(format('select private.consume_quota(%L, ''rpt_created'', null)', :'ua'),
  'guru A TIDAK boleh memanggil consume_quota', 'permission denied');
select tests.eq(tests.affected('update public.subscription_plans set rpt_quota = 9999'), 0, 'guru A TIDAK boleh mengubah kuota pelan');
select tests.eq(tests.affected('update public.subscription_plans set name = name'), 0, 'kemas kini pelan oleh guru tidak menjejaskan baris');
select tests.throws('insert into public.system_settings (key, value) values (''x_test'', ''1'')', 'guru A TIDAK boleh menulis tetapan', 'row-level security');
select tests.eq((select count(*)::int from public.system_settings), 0, 'guru A tidak nampak tetapan bukan awam');
select tests.logout();

-- Perlindungan lapisan kedua: trigger menolak walaupun GRANT tersilap diberi.
grant update (pro_expires_at) on public.profiles to authenticated;
select tests.login(:'ua');
select tests.throws(format('update public.profiles set pro_expires_at = now() + interval ''1 year'' where id = %L', :'ua'),
  'trigger menolak perubahan pro_expires_at walaupun GRANT tersilap diberi', 'hanya boleh diubah oleh pelayan');
select tests.logout();
revoke update (pro_expires_at) on public.profiles from authenticated;

-- Sekolah
select tests.login(:'ua');
select tests.lives('insert into public.schools (school_code, name, state) values (''ABC1234'', ''SK Ujian'', ''Selangor'')',
  'guru boleh mencadangkan sekolah');
select tests.throws('insert into public.schools (school_code, name, state, status) values (''ABC9999'', ''SK Palsu'', ''Selangor'', ''disahkan'')',
  'guru TIDAK boleh mencipta sekolah berstatus disahkan', 'row-level security');
select tests.throws('insert into public.schools (school_code, name, state) values (''abc'', ''SK X'', ''Selangor'')',
  'kod sekolah tidak sah ditolak', 'check');
select tests.lives('insert into public.school_members (school_id) select id from public.schools where school_code = ''ABC1234''',
  'guru boleh menyertai sekolah');
select tests.logout();
select tests.login(:'ub');
select tests.eq((select count(*)::int from public.schools), 0, 'guru B tidak nampak sekolah yang belum disahkan milik A');
select tests.eq((select count(*)::int from public.school_members), 0, 'guru B tidak nampak keahlian guru A');
select tests.logout();

-- Log audit tidak boleh diubah walaupun oleh service_role.
select private.write_audit('ujian', 'x', '1', '{}');
select tests.login_service();
select tests.throws('delete from public.audit_logs', 'service_role TIDAK boleh memadam log audit', 'tidak boleh diubah');
select tests.throws('update public.audit_logs set action = ''x''', 'service_role TIDAK boleh mengubah log audit', 'tidak boleh diubah');
select tests.logout();
