-- Dokumen Kurikulum Pendidikan Islam (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 6 Bidang Pembelajaran, 8 Subbidang Pembelajaran, 31 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-821-9). Nombor muka surat ialah nombor bercetak.
-- DK tidak menamakan laluan tertentu, jadi tiada laluan direka.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '6ade0f17d2cf1cc680801c3d4c03139e9a5979bb71c1da11e78a9972d19b3bad';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Pendidikan Islam (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Pendidikan Islam (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-821-9', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Pendidikan Islam (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Bidang, Subbidang dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. Subtajuk Air Mutlak (3.1.1-3.1.3), Istinjak (3.1.4-3.1.6) dan Wuduk (3.1.7-3.1.9) dicatat di sini sahaja. DK tidak menyatakan laluan atau tahap kefungsian tertentu.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Pendidikan Islam (Pendidikan Khas)', v_doc, 45, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Bidang Pembelajaran' else 'Subbidang Pembelajaran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Al-Quran', 17),
    (2, '1.1', 'Asas Bacaan al-Quran', 18),
    (3, '1.2', 'Bacaan dan Hafazan Surah Pilihan', 21),
    (4, '2.0', 'Akidah', 25),
    (5, '2.1', 'Rukun Iman', 26),
    (6, '2.2', 'Rukun Islam', 29),
    (7, '3.0', 'Fiqah', 33),
    (8, '3.1', 'Konsep Bersuci', 34),
    (9, '4.0', 'Akhlak dan Tasawuf', 37),
    (10, '4.1', 'Akhlak Mulia Hidup Sejahtera', 38),
    (11, '5.0', 'Sirah', 41),
    (12, '5.1', 'Kelahiran Nabi Muhammad SAW', 42),
    (13, '6.0', 'Jawi', 45),
    (14, '6.1', 'Asas Kemahiran Jawi', 46)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subbidang Pembelajaran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Menyebut huruf hijaiyah tunggal.', 19),
    (2, '1.1.2', 'Standard Pembelajaran', 'Mengenal pasti huruf hijaiyah tunggal berbaris satu di atas, di bawah dan di hadapan.', 19),
    (3, '1.1.3', 'Standard Pembelajaran', 'Membaca huruf hijaiyah tunggal berbaris satu di atas, di bawah dan di hadapan dalam pembacaan al-Quran dengan betul.', 19),
    (4, '1.2.1', 'Standard Pembelajaran', 'Membaca kalimah daripada surah al-Fatihah.', 22),
    (5, '1.2.2', 'Standard Pembelajaran', 'Membaca potongan ayat 1 hingga 7 surah al-Fatihah.', 22),
    (6, '1.2.3', 'Standard Pembelajaran', 'Membaca keseluruhan ayat 1 hingga 7 surah al-Fatihah dengan betul.', 22),
    (7, '1.2.4', 'Standard Pembelajaran', 'Menghafaz ayat 1 hingga 7 surah al-Fatihah dengan betul dan lancar.', 22),
    (8, '2.1.1', 'Standard Pembelajaran', 'Menyatakan enam rukun iman.', 27),
    (9, '2.1.2', 'Standard Pembelajaran', 'Menunjukkan kefahaman terhadap rukun iman dalam kehidupan.', 27),
    (10, '2.1.3', 'Standard Pembelajaran', 'Melaksanakan amalan rukun iman dalam kehidupan.', 27),
    (11, '2.2.1', 'Standard Pembelajaran', 'Menyatakan lima rukun Islam.', 30),
    (12, '2.2.2', 'Standard Pembelajaran', 'Menunjukkan kefahaman terhadap rukun Islam dalam kehidupan.', 30),
    (13, '2.2.3', 'Standard Pembelajaran', 'Melaksanakan amalan rukun Islam dalam kehidupan.', 30),
    (14, '3.1.1', 'Standard Pembelajaran', 'Menyatakan hukum bersuci.', 35),
    (15, '3.1.2', 'Standard Pembelajaran', 'Memberi contoh jenis air mutlak yang boleh digunakan untuk bersuci.', 35),
    (16, '3.1.3', 'Standard Pembelajaran', 'Menggunakan air mutlak untuk bersuci', 35),
    (17, '3.1.4', 'Standard Pembelajaran', 'Menyenaraikan alat-alat istinjak.', 35),
    (18, '3.1.5', 'Standard Pembelajaran', 'Menerangkan cara menggunakan alat-alat istinjak.', 35),
    (19, '3.1.6', 'Standard Pembelajaran', 'Menunjukkan cara beristinjak menggunakan air mutlak.', 35),
    (20, '3.1.7', 'Standard Pembelajaran', 'Menyenaraikan rukun wuduk.', 35),
    (21, '3.1.8', 'Standard Pembelajaran', 'Menyebut anggota wuduk.', 35),
    (22, '3.1.9', 'Standard Pembelajaran', 'Menunjukkan cara berwuduk menggunakan air mutlak.', 35),
    (23, '4.1.1', 'Standard Pembelajaran', 'Menyatakan akhlak sebelum dan selepas bangun tidur serta akhlak makan dan minum.', 39),
    (24, '4.1.2', 'Standard Pembelajaran', 'Menerangkan akhlak sebelum dan selepas bangun tidur serta akhlak makan dan minum.', 39),
    (25, '4.1.3', 'Standard Pembelajaran', 'Menunjuk cara tidur serta makan dan minum mengikut sunah Rasulullah SAW.', 39),
    (26, '5.1.1', 'Standard Pembelajaran', 'Menyatakan kisah kelahiran Nabi Muhammad SAW.', 43),
    (27, '5.1.2', 'Standard Pembelajaran', 'Bercerita tentang salasilah keluarga Nabi Muhammad SAW (nasab Nabi Muhammad sebelah bapa dan ibu).', 43),
    (28, '5.1.3', 'Standard Pembelajaran', 'Menzahirkan rasa cinta terhadap Nabi Muhammad SAW dengan mengamalkan selawat dalam kehidupan.', 43),
    (29, '6.1.1', 'Standard Pembelajaran', 'Mengenal pasti huruf jawi tunggal.', 47),
    (30, '6.1.2', 'Standard Pembelajaran', 'Menyebut huruf jawi tunggal dengan betul.', 47),
    (31, '6.1.3', 'Standard Pembelajaran', 'Menulis huruf jawi tunggal dengan betul.', 47)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 31 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
