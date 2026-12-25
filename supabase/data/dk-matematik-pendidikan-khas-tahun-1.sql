-- Dokumen Kurikulum Matematik (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 4 Tajuk, 8 Subtajuk, 20 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-819-6). Nombor muka surat ialah nombor bercetak.
-- Tiada laluan ditetapkan: DK ini tidak menamakan laluan kurikulum tertentu.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := 'fd0b3e82a56a80399a1cacb24573b87c0f6125099ce7d109c552b97727d8b92e';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Matematik (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Matematik (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-819-6', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Matematik (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Tajuk, Subtajuk dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. DK tidak menamakan laluan khusus. Tajuk 1.0 hingga 3.0 di bawah bidang Nombor dan Operasi; 4.0 di bawah Sukatan dan Geometri.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Matematik (Pendidikan Khas)', v_doc, 20, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Tajuk' else 'Subtajuk' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Pranombor', 19),
    (2, '1.1', 'Pemadanan Objek', 20),
    (3, '1.2', 'Perbandingan Kuantiti', 22),
    (4, '1.3', 'Perbandingan Objek Berdasarkan Sifat', 24),
    (5, '2.0', 'Nombor Bulat dalam Lingkungan 10', 27),
    (6, '2.1', 'Pengenalan Nombor', 28),
    (7, '2.2', 'Penyusunan Nombor', 32),
    (8, '3.0', 'Operasi Asas', 37),
    (9, '3.1', 'Tambah dalam Lingkungan 10', 38),
    (10, '3.2', 'Tolak dalam Lingkungan 10', 42),
    (11, '4.0', 'Masa', 47),
    (12, '4.1', 'Masa dalam Sehari', 48)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subtajuk'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', E'Mengenal dan memadankan objek berdasarkan kriteria:\ni. berpasangan yang sama;\nii. berpasangan yang tidak sama;\niii. warna;\niv. bentuk; dan\nv. saiz.', 21),
    (2, '1.1.2', 'Standard Pembelajaran', E'Mengelaskan objek berdasarkan:\ni. berpasangan yang sama;\nii. berpasangan yang tidak sama;\niii. warna;\niv. bentuk; dan\nv. saiz.', 21),
    (3, '1.2.1', 'Standard Pembelajaran', E'Mengenal pasti kuantiti:\ni. sedikit;\nii. banyak; dan\niii. sama banyak.', 23),
    (4, '1.2.2', 'Standard Pembelajaran', E'Membandingkan dua kuantiti:\ni. sama banyak;\nii. tidak sama banyak; serta\niii. banyak dan sedikit.', 23),
    (5, '1.3.1', 'Standard Pembelajaran', 'Mengenal pasti objek berdasarkan sifat.', 25),
    (6, '1.3.2', 'Standard Pembelajaran', E'Membandingkan dua objek berdasarkan sifat:\ni. kecil dan besar;\nii. rendah dan tinggi;\niii. pendek dan panjang; dan\niv. nipis dan tebal.', 25),
    (7, '2.1.1', 'Standard Pembelajaran', E'Menamakan nombor:\ni. 1 hingga 5;\nii. 1 hingga 10; dan\niii. 0.', 29),
    (8, '2.1.2', 'Standard Pembelajaran', E'Menulis nombor dalam angka bagi:\ni. 1 hingga 5;\nii. 1 hingga 10; dan\niii. 0.', 29),
    (9, '2.1.3', 'Standard Pembelajaran', E'Menulis nombor dalam perkataan bagi:\ni. 1 hingga 5;\nii. 1 hingga 10; dan\niii. sifar.', 29),
    (10, '2.1.4', 'Standard Pembelajaran', 'Membilang nombor 0 hingga 10.', 30),
    (11, '2.2.1', 'Standard Pembelajaran', 'Membandingkan nilai dua nombor dalam lingkungan 10.', 33),
    (12, '2.2.2', 'Standard Pembelajaran', 'Mengenal pasti tiga nombor mengikut tertib menaik dalam lingkungan 10.', 33),
    (13, '2.2.3', 'Standard Pembelajaran', 'Mengenal pasti tiga nombor mengikut tertib menurun dalam lingkungan 10.', 34),
    (14, '3.1.1', 'Standard Pembelajaran', 'Memahami operasi tambah dalam lingkungan 10.', 39),
    (15, '3.1.2', 'Standard Pembelajaran', 'Melakukan operasi tambah dua nombor dan hasil tambah dalam lingkungan 10.', 40),
    (16, '3.2.1', 'Standard Pembelajaran', 'Memahami operasi tolak dalam lingkungan 10.', 43),
    (17, '3.2.2', 'Standard Pembelajaran', 'Melakukan operasi tolak dua nombor dan hasil tolak dalam lingkungan 10.', 44),
    (18, '4.1.1', 'Standard Pembelajaran', E'Mengenal pasti masa dalam sehari:\ni. pagi;\nii. tengah hari;\niii. petang; dan\niv. malam.', 49),
    (19, '4.1.2', 'Standard Pembelajaran', E'Menyatakan aktiviti harian berdasarkan masa dalam sehari:\ni. pagi;\nii. tengah hari;\niii. petang; dan\niv. malam.', 49),
    (20, '4.1.3', 'Standard Pembelajaran', 'Menyusun aktiviti dalam sehari mengikut urutan masa.', 49)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 20 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
