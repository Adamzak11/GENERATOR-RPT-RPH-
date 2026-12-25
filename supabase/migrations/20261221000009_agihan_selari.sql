-- Agihan RPT mengikut subjek. Subjek bahasa menggabungkan kemahiran mendengar, bertutur, membaca dan menulis,
-- jadi agihan berturutan (satu kemahiran habis dahulu) tidak sesuai. Admin memilih agihan bagi setiap subjek.
alter table public.subjects
  add column agihan text not null default 'berturutan' check (agihan in ('berturutan', 'selari'));
comment on column public.subjects.agihan is
  'berturutan: item mengikut susunan DK sepanjang tahun; selari: setiap unit utama diagihkan ke semua minggu serentak.';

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
  v_agihan   text;
  v_strand   record;
  v_off      integer := 0;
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

  select agihan into v_agihan from public.subjects where id = p_subject_id;

  -- Item diterbitkan, mengikut susunan unit (termasuk sub-unit) kemudian item.
  -- 'berturutan': semua item dalam satu jalur. 'selari': setiap unit utama (cth. Kemahiran) ialah satu
  -- jalur, dan setiap jalur diagihkan ke seluruh tahun supaya setiap minggu meliputi semua kemahiran.
  for v_strand in
    with recursive unit_tree as (
      select u.id, u.id as root_id, array[u.sort_order] as path_sort, array[u.id::text] as path_ids
        from public.curriculum_units u
       where u.subject_id = p_subject_id and u.parent_id is null and u.status = 'diterbitkan'
      union all
      select c.id, t.root_id, t.path_sort || c.sort_order, t.path_ids || c.id::text
        from public.curriculum_units c join unit_tree t on c.parent_id = t.id
       where c.status = 'diterbitkan'
    )
    select array_agg(i.id order by t.path_sort, t.path_ids, i.sort_order, i.id) as items,
           array_agg(i.unit_id order by t.path_sort, t.path_ids, i.sort_order, i.id) as units
      from unit_tree t join public.curriculum_items i on i.unit_id = t.id
     where i.status = 'diterbitkan' and private.unit_is_published(t.id)
     group by case when v_agihan = 'selari' then t.root_id end
     order by min(t.path_sort)
  loop
    v_items := v_strand.items;
    v_units := v_strand.units;
    v_n_items := array_length(v_items, 1);

    -- Agihan sama rata dengan susunan dikekalkan.
    if v_n_items >= v_n_weeks then
      -- Item lebih banyak daripada minggu: item ke-k → minggu ke-floor(k × W / N).
      for v_idx in 0 .. v_n_items - 1 loop
        v_target := v_weeks[1 + ((v_idx * v_n_weeks) / v_n_items)];
        insert into public.rpt_week_items (weekly_plan_id, curriculum_item_id, sort_order)
        values (v_target, v_items[v_idx + 1], v_off + v_idx);
        update public.rpt_weekly_plans set curriculum_unit_id = v_units[v_idx + 1]
         where id = v_target and curriculum_unit_id is null;
      end loop;
    else
      -- Minggu lebih banyak daripada item: item bersambung ke minggu berikutnya supaya tiada
      -- minggu persekolahan tanpa kandungan. Minggu ke-w → item ke-floor(w × N / W).
      for v_idx in 0 .. v_n_weeks - 1 loop
        v_target := v_weeks[v_idx + 1];
        insert into public.rpt_week_items (weekly_plan_id, curriculum_item_id, sort_order)
        values (v_target, v_items[1 + ((v_idx * v_n_items) / v_n_weeks)], v_off + v_idx);
        update public.rpt_weekly_plans set curriculum_unit_id = v_units[1 + ((v_idx * v_n_items) / v_n_weeks)]
         where id = v_target and curriculum_unit_id is null;
      end loop;
    end if;
    v_off := v_off + greatest(v_n_items, v_n_weeks);
  end loop;

  if v_off = 0 then
    raise exception 'KURIKULUM_BELUM_DISAHKAN: Tiada kandungan kurikulum diterbitkan untuk subjek ini.' using errcode = 'P0001';
  end if;

  return v_rpt;
end;
$$;
