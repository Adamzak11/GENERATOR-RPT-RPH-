-- DK Matematik Tahun 1 (KP2027) sebagai DRAF: 7 Tajuk, 12 Subtajuk, 30 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-801-1). Nombor muka surat ialah nombor bercetak.
-- Tajuk/Subtajuk mengikut halaman Kandungan (ms. vi). Guru tidak nampak data ini sehingga ia disemak dan diterbitkan.
-- Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '9552e86cdec70ff8f199b939aabccd8c840e34a88ef558f757ddf97289bd749d';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'DK Matematik Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Matematik Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-801-1', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Matematik Tahun 1', 'dokumen_kurikulum', 'perdana', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Tajuk, Subtajuk dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order)
  values ('perdana', 1, 'Matematik', v_doc, 20) returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Tajuk' else 'Subtajuk' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Nombor dan Operasi: Nombor Bulat hingga 100', 19),
    (2, '1.1', 'Nilai Nombor', 20),
    (3, '1.2', 'Ikatan Nombor', 32),
    (4, '2.0', 'Nombor dan Operasi: Operasi Asas', 39),
    (5, '2.1', 'Tambah hingga 30', 40),
    (6, '2.2', 'Tolak dalam Lingkungan 30', 51),
    (7, '3.0', 'Nombor dan Operasi: Wang', 65),
    (8, '3.1', 'Wang Kertas dan Duit Syiling', 66),
    (9, '3.2', 'Nilai Wang', 69),
    (10, '4.0', 'Sukatan dan Geometri: Ruang', 85),
    (11, '4.1', 'Bentuk Dua Dimensi', 86),
    (12, '5.0', 'Sukatan dan Geometri: Masa', 93),
    (13, '5.1', 'Masa dalam Sehari', 94),
    (14, '5.2', 'Tarikh, Hari, Minggu, Bulan dan Tahun', 100),
    (15, '6.0', 'Sukatan dan Geometri: Ukuran Panjang', 105),
    (16, '6.1', 'Unit Bukan Piawai', 106),
    (17, '6.2', 'Unit Piawai', 111),
    (18, '7.0', 'Statistik dan Kebarangkalian: Pengurusan Data', 121),
    (19, '7.1', 'Piktograf', 122)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subtajuk'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, 'Standard Pembelajaran', i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Menamakan nombor hingga 100.', 22),
    (2, '1.1.2', 'Membandingkan nilai nombor hingga 100.', 26),
    (3, '1.1.3', 'Mengenal susunan nombor.', 28),
    (4, '1.1.4', 'Mengenal pasti kedudukan nombor.', 31),
    (5, '1.2.1', 'Menyatakan ikatan nombor satu digit.', 33),
    (6, '2.1.1', 'Memahami operasi tambah.', 41),
    (7, '2.1.2', 'Menambah dua nombor dan hasil tambah hingga 30.', 43),
    (8, '2.1.3', 'Menyelesaikan masalah operasi tambah hingga 30.', 49),
    (9, '2.2.1', 'Memahami operasi tolak.', 52),
    (10, '2.2.2', 'Menolak dua nombor dalam lingkungan 30.', 55),
    (11, '2.2.3', 'Menyelesaikan masalah operasi tolak dalam lingkungan 30.', 61),
    (12, '3.1.1', 'Mengenal wang kertas dan duit syiling.', 67),
    (13, '3.2.1', E'Menentukan nilai:\n(i) wang kertas hingga RM10,\n(ii) duit syiling hingga RM1.', 70),
    (14, '3.2.2', E'Menukar:\n(i) wang kertas hingga RM10; dan\n(ii) duit syiling hingga RM1.', 77),
    (15, '3.2.3', E'Membandingkan nilai wang melibatkan:\n(i) wang kertas dengan wang kertas; dan\n(ii) duit syiling dengan duit syiling.', 80),
    (16, '4.1.1', 'Mengenal bentuk segi empat sama, segi empat tepat, segi tiga dan bulatan serta ciri-cirinya.', 87),
    (17, '4.1.2', 'Menyusun bentuk dua dimensi mengikut pola.', 89),
    (18, '4.1.3', 'Mengenal pasti bentuk asas daripada gabungan bentuk.', 90),
    (19, '5.1.1', 'Menyatakan masa dalam jam.', 95),
    (20, '5.1.2', 'Mengenal pasti urutan masa dalam sehari.', 98),
    (21, '5.2.1', 'Membaca dan memahami maklumat dalam kalendar Masihi.', 101),
    (22, '6.1.1', 'Mengukur panjang menggunakan unit bukan piawai dan objek bukan piawai.', 107),
    (23, '6.1.2', 'Membanding ukuran panjang menggunakan objek bukan piawai.', 110),
    (24, '6.2.1', 'Mengenal unit panjang.', 112),
    (25, '6.2.2', 'Mengukur unit panjang.', 114),
    (26, '6.2.3', 'Membandingkan ukuran panjang hingga tiga objek.', 117),
    (27, '7.1.1', 'Mengumpul maklumat berdasarkan situasi harian.', 123),
    (28, '7.1.2', 'Memahami piktograf.', 123),
    (29, '7.1.3', 'Membaca dan mendapatkan maklumat daripada piktograf.', 125),
    (30, '7.1.4', 'Menyelesaikan masalah yang melibatkan situasi harian.', 129)
  ) as i(susun, kod, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
end $$;
