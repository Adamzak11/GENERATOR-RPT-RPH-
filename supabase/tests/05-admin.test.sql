-- Ujian 5: Fungsi admin dan kawalan peranan
\set QUIET on
insert into public.system_settings (key, value) values ('bootstrap_admin_email', '"bos@ujian.test"');
update public.system_settings set value = 'false' where key = 'require_two_person_review';

select tests.create_user('bos@ujian.test', 'Bos') as uboss \gset
select tests.create_user('sokongan@ujian.test', 'Sokongan') as usup \gset
select tests.create_user('guru.a@ujian.test', 'Guru A') as ua \gset
select tests.create_user('guru.b@ujian.test', 'Guru B') as ub \gset

select tests.eq((select role from public.admin_users where user_id = :'uboss'), 'super_admin', 'super admin pertama dilantik melalui e-mel bootstrap');
select tests.create_user('orang.lain@ujian.test', 'Lain') as uother \gset
select tests.eq((select count(*)::int from public.admin_users), 1, 'bootstrap hanya berlaku sekali');

-- Guru biasa tidak boleh memanggil fungsi admin.
select tests.login(:'ua');
select tests.throws('select public.admin_dashboard_stats()', 'guru TIDAK boleh melihat statistik admin', 'Akses ditolak');
select tests.throws('select * from public.admin_list_teachers()', 'guru TIDAK boleh menyenaraikan guru', 'Akses ditolak');
select tests.throws(format('select public.admin_grant_pro(%L, 12, ''cuba-cuba'')', :'ua'), 'guru TIDAK boleh memberi PRO kepada diri', 'Akses ditolak');
select tests.throws(format('select public.admin_set_role(%L, ''super_admin'')', :'ua'), 'guru TIDAK boleh menaikkan peranan', 'Akses ditolak');
select tests.throws(format('select public.admin_set_suspended(%L, true, ''cuba-cuba'')', :'ub'), 'guru TIDAK boleh menggantung guru lain', 'Akses ditolak');
select tests.logout();

-- Super admin melantik support.
select tests.login(:'uboss');
select tests.lives(format('select public.admin_set_role(%L, ''support'')', :'usup'), 'super admin melantik support');
select tests.throws(format('select public.admin_set_role(%L, null)', :'uboss'), 'super admin tidak boleh membuang peranan sendiri', 'sendiri');
select tests.ok((public.admin_dashboard_stats() ->> 'teachers_total')::int = 5, 'statistik admin berfungsi');
select tests.eq((select count(*)::int from public.admin_list_teachers('guru.')), 2, 'carian guru berfungsi');
select tests.eq((select count(*)::int from public.admin_list_teachers('%')), 0, 'aksara % dalam carian dilayan sebagai teks biasa');
select tests.throws(format('select public.admin_grant_pro(%L, 12, '''')', :'ua'), 'beri PRO tanpa sebab ditolak', 'sebab');
select public.admin_grant_pro(:'ua', 12, 'Bayaran manual disahkan') as exp \gset
select tests.ok((select pro_expires_at > now() + interval '11 months' from public.profiles where id = :'ua'), 'admin memberi PRO 12 bulan');
select tests.ok(exists (select 1 from public.audit_logs where action = 'admin_grant_pro' and target_id = :'ua'), 'pemberian PRO direkod dalam log audit');
select tests.ok(exists (select 1 from public.audit_logs where target_table = 'profiles' and action = 'update' and target_id = :'ua'), 'perubahan pro_expires_at direkod');
select tests.logout();

-- Support: boleh menggantung, tidak boleh memberi PRO.
select tests.login(:'usup');
select tests.throws(format('select public.admin_grant_pro(%L, 12, ''cuba support'')', :'ub'), 'support TIDAK boleh memberi PRO', 'Akses ditolak');
select tests.lives(format('select public.admin_set_suspended(%L, true, ''Penyalahgunaan sistem'')', :'ub'), 'support boleh menggantung akaun');
select tests.eq((select is_suspended from public.profiles where id = :'ub'), true, 'akaun digantung');
select tests.throws(format('insert into public.admin_users (user_id, role) values (%L, ''super_admin'')', :'usup'), 'support TIDAK boleh menaikkan peranan sendiri', 'row-level security');
select tests.logout();

-- Semakan bayaran bermasalah
select id as pro_plan from public.subscription_plans where code = 'pro' \gset
insert into public.payments (user_id, plan_id, amount_sen, status, bcl_order_number, payer_email, paid_at)
  values (null, :'pro_plan', 1500, 'needs_review', 'LINK-77777', 'emel.lain@ujian.test', now() - interval '1 day') returning id as pr \gset
select tests.login(:'usup');
select tests.throws(format('select public.admin_resolve_payment(%L, true, %L, ''Disahkan dalam BCL'')', :'pr', :'ub'),
  'support TIDAK boleh meluluskan bayaran', 'Akses ditolak');
select tests.logout();
select tests.login(:'uboss');
select tests.eq(public.admin_resolve_payment(:'pr', true, :'ub', 'Disahkan dalam papan pemuka BCL') ->> 'result', 'processed', 'super admin meluluskan bayaran bermasalah');
select tests.ok((select pro_expires_at > now() from public.profiles where id = :'ub'), 'guru B kini PRO');
select tests.throws(format('select public.admin_resolve_payment(%L, true, %L, ''Cuba lagi sekali'')', :'pr', :'ub'),
  'bayaran yang sudah diproses tidak boleh diluluskan semula', 'tidak memerlukan semakan');
select tests.eq((select count(*)::int from public.subscriptions where payment_id = :'pr'), 1, 'hanya satu lanjutan bagi bayaran tersebut');
select tests.logout();

-- Bayaran yang telah dibayar tidak boleh diubah status oleh admin.
select tests.login(:'uboss');
select tests.eq(tests.affected(format('update public.payments set status = ''pending'' where id = %L', :'pr')), 0,
  'status bayaran "paid" tidak boleh diubah oleh admin');
select tests.logout();
