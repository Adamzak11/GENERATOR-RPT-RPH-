-- Kalendar Akademik 2027 (Kumpulan A & B) sebagai DRAF.
-- Sumber: Surat Siaran KPM Bil. 1 Tahun 2026, ruj. KPM.100-1/3/2 JLD14(11), 2 Oktober 2026, Lampiran A, B dan C.
-- Guru tidak nampak data ini sehingga admin menyemak dan menerbitkannya. Selamat dijalankan semula.
do $$
declare
  v_url constant text := 'https://www.moe.gov.my/storage/files/shares/pekeliling_dan_garis_panduan/surat_siaran/SS%20KPM%20Bil.%201%20Tahun%202026%20-%20Kalendar%20Akademik%20Tahun%202027.pdf';
  v_sha constant text := 'f1d465bfed4c2bd43f5060ef9bde8f4bbfd9e2d7a6e1dbf0c9233eeb4e1d3ffb';
  v_src uuid; v_doc uuid; v_cal uuid; g record; b record; v_no int;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Takwim 2027 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Surat Siaran KPM Bil. 1 Tahun 2026: Kalendar Akademik Tahun 2027', 'Kementerian Pendidikan Malaysia',
          'KPM.100-1/3/2 JLD14(11)', 'https://www.moe.gov.my/surat-siaran-kpm-bil1-tahun-2027-kalendar-akademik',
          'PDF imbasan daripada moe.gov.my. Tarikh disalin daripada Lampiran A, B dan C.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, version_label, issued_date, official_url, file_sha256)
  values (v_src, 'Kalendar Akademik Tahun 2027 bagi Sekolah Kerajaan dan Sekolah Bantuan Kerajaan', 'takwim', 'umum',
          'Bil. 1 Tahun 2026', date '2026-10-02', v_url, v_sha)
  returning id into v_doc;

  for g in select * from (values
    ('A', 'Kumpulan A (Kedah, Kelantan, Terengganu)', 'Kalendar Akademik 2027 Kumpulan A'),
    ('B', 'Kumpulan B (negeri selain Kedah, Kelantan, Terengganu)', 'Kalendar Akademik 2027 Kumpulan B')
  ) as x(kod, kumpulan, nama) loop
    insert into public.academic_calendars (academic_year, state_group, name, source_document_id)
    values (2027, g.kumpulan, g.nama, v_doc) returning id into v_cal;

    -- Minggu dikira daripada blok persekolahan dalam lampiran (9 + 10 + 12 + 13 = 44 minggu).
    v_no := 0;
    for b in select * from (values
      ('A', date '2027-01-03', 9), ('A', date '2027-03-14', 10), ('A', date '2027-06-06', 12), ('A', date '2027-09-05', 13),
      ('B', date '2027-01-04', 9), ('B', date '2027-03-15', 10), ('B', date '2027-06-07', 12), ('B', date '2027-09-06', 13)
    ) as y(kod, mula, bil) where y.kod = g.kod order by mula loop
      insert into public.calendar_weeks (calendar_id, week_no, start_date, end_date)
      select v_cal, v_no + n, greatest(b.mula + (n - 1) * 7, date '2027-01-04'), b.mula + (n - 1) * 7 + 4
        from generate_series(1, b.bil) n;
      v_no := v_no + b.bil;
    end loop;

    insert into public.calendar_events (calendar_id, event_type, name, start_date, end_date)
    select v_cal, e.jenis, e.nama, e.mula, e.tamat from (values
      ('A', 'cuti_penggal', 'Cuti Penggal 1', date '2027-03-05', date '2027-03-13'),
      ('A', 'cuti_penggal', 'Cuti Pertengahan Tahun', date '2027-05-21', date '2027-06-05'),
      ('A', 'cuti_penggal', 'Cuti Penggal 2', date '2027-08-27', date '2027-09-04'),
      ('A', 'cuti_penggal', 'Cuti Akhir Persekolahan', date '2027-12-03', date '2027-12-31'),
      ('A', 'cuti_perayaan', 'Tahun Baharu Cina (termasuk cuti tambahan KPM)', date '2027-02-06', date '2027-02-11'),
      ('A', 'cuti_perayaan', 'Cuti tambahan KPM sempena Hari Raya Puasa', date '2027-03-14', date '2027-03-14'),
      ('A', 'cuti_perayaan', 'Hari Raya Korban dan Hari Wesak (termasuk cuti tambahan KPM)', date '2027-05-16', date '2027-05-20'),
      ('A', 'cuti_perayaan', 'Hari Deepavali (termasuk cuti tambahan KPM)', date '2027-10-27', date '2027-10-28'),
      ('B', 'cuti_penggal', 'Cuti Penggal 1', date '2027-03-06', date '2027-03-14'),
      ('B', 'cuti_penggal', 'Cuti Pertengahan Tahun', date '2027-05-22', date '2027-06-06'),
      ('B', 'cuti_penggal', 'Cuti Penggal 2', date '2027-08-28', date '2027-09-05'),
      ('B', 'cuti_penggal', 'Cuti Akhir Persekolahan', date '2027-12-04', date '2027-12-31'),
      ('B', 'cuti_perayaan', 'Tahun Baharu Cina (termasuk cuti tambahan KPM)', date '2027-02-05', date '2027-02-12'),
      ('B', 'cuti_perayaan', 'Hari Raya Korban dan Hari Wesak (termasuk cuti tambahan KPM)', date '2027-05-17', date '2027-05-21'),
      ('B', 'cuti_perayaan', 'Hari Deepavali (termasuk cuti tambahan KPM; Sarawak 28 Oktober sahaja)', date '2027-10-27', date '2027-10-29')
    ) as e(kod, jenis, nama, mula, tamat) where e.kod = g.kod;

    -- Minggu yang terjejas sebahagian: tunjukkan cutinya dalam label.
    update public.calendar_weeks w set label = left(s.teks, 120)
      from (select w2.id, string_agg(e.name || ': ' || to_char(greatest(e.start_date, w2.start_date), 'DD.MM')
                   || case when least(e.end_date, w2.end_date) > greatest(e.start_date, w2.start_date)
                           then '-' || to_char(least(e.end_date, w2.end_date), 'DD.MM') else '' end, '; ' order by e.start_date) as teks
              from public.calendar_weeks w2 join public.calendar_events e
                on e.calendar_id = w2.calendar_id and e.start_date <= w2.end_date and e.end_date >= w2.start_date
             where w2.calendar_id = v_cal group by w2.id) s
     where w.id = s.id;
  end loop;
end $$;
