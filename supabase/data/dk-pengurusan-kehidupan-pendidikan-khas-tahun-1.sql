-- Dokumen Kurikulum Pengurusan Kehidupan (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 5 Bidang Pembelajaran, 10 Subbidang Pembelajaran, 45 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-827-1). Nombor muka surat ialah nombor bercetak.
-- Tiada laluan ditetapkan: DK ini tidak menamakan laluan kurikulum tertentu.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '5e2cacdf72b6f0db5f91b00ae232df4d26c8d6044e78deb9ca6b8139c41c19d2';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Pengurusan Kehidupan (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Pengurusan Kehidupan (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-827-1', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Pengurusan Kehidupan (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Bidang, Subbidang dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. DK tidak menamakan laluan khusus.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Pengurusan Kehidupan (Pendidikan Khas)', v_doc, 60, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Bidang Pembelajaran' else 'Subbidang Pembelajaran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Pengurusan Diri', 15),
    (2, '1.1', 'Makan dan Minum', 16),
    (3, '1.2', 'Pakaian', 19),
    (4, '1.3', 'Kemudahan di Sekolah', 22),
    (5, '1.4', 'Mengurus Wang Saku', 25),
    (6, '2.0', 'Kebersihan dan Keselamatan Diri', 29),
    (7, '2.1', 'Menjaga Kebersihan dan Keselamatan Oral', 30),
    (8, '2.2', 'Menjaga Kebersihan dan Keselamatan Anggota Seksual', 33),
    (9, '2.3', 'Menjaga Kebersihan dan Keselamatan Diri di Tandas', 36),
    (10, '3.0', 'Pengurusan Tempat Tinggal', 39),
    (11, '3.1', 'Kemahiran Mengurus Tempat Tinggal', 40),
    (12, '4.0', 'Komunikasi dan Sosial', 43),
    (13, '4.1', 'Kemahiran Sosial', 44),
    (14, '5.0', 'Riadah', 49),
    (15, '5.1', 'Permainan Secara Individu', 50)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subbidang Pembelajaran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Mengenal alatan yang digunakan untuk makan dan minum.', 17),
    (2, '1.1.2', 'Standard Pembelajaran', 'Menyatakan kegunaan alatan makan dan minum.', 17),
    (3, '1.1.3', 'Standard Pembelajaran', 'Melakukan pergerakan motor kasar, motor halus dan pengamatan untuk menggunakan alatan makan dan minum.', 17),
    (4, '1.1.4', 'Standard Pembelajaran', 'Menunjukkan kebolehan menggunakan alatan makan dan minum.', 17),
    (5, '1.1.5', 'Standard Pembelajaran', 'Menunjukkan kebolehan membersih tangan dan mulut sebelum dan selepas makan.', 17),
    (6, '1.1.6', 'Standard Pembelajaran', 'Menunjukkan kebolehan membersih dan menyimpan alatan makan dan minum ke tempat penyimpanan.', 17),
    (7, '1.2.1', 'Standard Pembelajaran', 'Menyatakan jenis pakaian harian.', 20),
    (8, '1.2.2', 'Standard Pembelajaran', 'Mengenal pasti pakaian harian mengikut jantina.', 20),
    (9, '1.2.3', 'Standard Pembelajaran', 'Melakukan pergerakan motor kasar, motor halus dan pengamatan untuk memakai pakaian.', 20),
    (10, '1.2.4', 'Standard Pembelajaran', E'Menunjukkan kebolehan menanggal dan memakai pakaian.\ni. Bersarung\nii. Berbutang\niii. Berpinggang getah\niv. Berzip', 20),
    (11, '1.3.1', 'Standard Pembelajaran', 'Menyatakan kemudahan yang terdapat di kawasan sekolah.', 23),
    (12, '1.3.2', 'Standard Pembelajaran', 'Mengenal pasti cara menggunakan kemudahan yang ada di kawasan sekolah.', 23),
    (13, '1.3.3', 'Standard Pembelajaran', 'Menggunakan kemudahan di kawasan sekolah dengan betul dan selamat.', 23),
    (14, '1.3.4', 'Standard Pembelajaran', 'Mempraktikkan cara menjaga keselamatan diri semasa menggunakan kemudahan di kawasan sekolah.', 23),
    (15, '1.4.1', 'Standard Pembelajaran', 'Mengenal wang saku.', 26),
    (16, '1.4.2', 'Standard Pembelajaran', 'Mengenal pasti kegunaan wang saku.', 26),
    (17, '1.4.3', 'Standard Pembelajaran', 'Menjelaskan cara menjaga wang saku dengan selamat.', 26),
    (18, '1.4.4', 'Standard Pembelajaran', 'Menunjuk cara menggunakan wang saku untuk berbelanja.', 26),
    (19, '2.1.1', 'Standard Pembelajaran', 'Menyatakan alatan dan bahan untuk menjaga kebersihan oral.', 31),
    (20, '2.1.2', 'Standard Pembelajaran', 'Menjelaskan cara menjaga kebersihan dan keselamatan oral dengan betul.', 31),
    (21, '2.1.3', 'Standard Pembelajaran', 'Menerangkan keperluan menjaga kebersihan dan keselamatan oral.', 31),
    (22, '2.1.4', 'Standard Pembelajaran', 'Melakukan pergerakan motor kasar, motor halus dan pengamatan bagi menjaga kebersihan dan keselamatan oral.', 31),
    (23, '2.1.5', 'Standard Pembelajaran', 'Mengaplikasikan cara menjaga kebersihan dan keselamatan oral.', 31),
    (24, '2.2.1', 'Standard Pembelajaran', 'Mengenal jantina dan anggota seksual diri dan rakan.', 34),
    (25, '2.2.2', 'Standard Pembelajaran', 'Mengenal pasti cara menjaga kebersihan anggota seksual.', 34),
    (26, '2.2.3', 'Standard Pembelajaran', 'Menerangkan keperluan menjaga kebersihan dan keselamatan anggota seksual.', 34),
    (27, '2.2.4', 'Standard Pembelajaran', 'Melakukan pergerakan motor kasar dan motor halus bagi menjaga kebersihan dan keselamatan anggota seksual.', 34),
    (28, '2.2.5', 'Standard Pembelajaran', 'Mempraktikkan cara menjaga kebersihan dan keselamatan anggota seksual.', 34),
    (29, '2.3.1', 'Standard Pembelajaran', 'Mengenal pasti cara mengurus diri sebelum, semasa dan selepas masuk ke tandas.', 37),
    (30, '2.3.2', 'Standard Pembelajaran', 'Menunjukkan kebolehan menjaga kebersihan dan kekemasan pakaian selepas mengurus diri di tandas.', 37),
    (31, '2.3.3', 'Standard Pembelajaran', 'Mempraktikkan cara mengurus diri sebelum, semasa dan selepas menggunakan tandas.', 37),
    (32, '2.3.4', 'Standard Pembelajaran', 'Mengamalkan keselamatan semasa mengurus diri di tandas.', 37),
    (33, '3.1.1', 'Standard Pembelajaran', E'Mengenal ruang dan bilik di tempat tinggal serta fungsinya.\ni. Tandas\nii. Bilik tidur\niii. Dapur\niv. Ruang tamu', 41),
    (34, '3.1.2', 'Standard Pembelajaran', 'Menerangkan fungsi alatan, bahan dan perabot yang terdapat di setiap ruang dan bilik di tempat tinggal.', 41),
    (35, '3.1.3', 'Standard Pembelajaran', 'Menerangkan cara menjaga kekemasan ruang dan bilik di tempat tinggal.', 41),
    (36, '3.1.4', 'Standard Pembelajaran', 'Melakukan pergerakan motor kasar, motor halus dan pengamatan untuk mengurus ruang dan bilik di tempat tinggal.', 41),
    (37, '3.1.5', 'Standard Pembelajaran', 'Menunjukkan kebolehan menggunakan alatan, bahan dan perabot di dalam ruang atau bilik dengan betul dan selamat.', 41),
    (38, '4.1.1', 'Standard Pembelajaran', 'Mengenal pasti emosi diri.', 46),
    (39, '4.1.2', 'Standard Pembelajaran', 'Menerangkan perasaan dan keperluan diri.', 46),
    (40, '4.1.3', 'Standard Pembelajaran', 'Mengenal pasti individu yang boleh dipercayai untuk berkongsi perasaan dan mendapatkan bantuan.', 46),
    (41, '4.1.4', 'Standard Pembelajaran', 'Mempraktikkan kemahiran berinteraksi secara positif dan sopan dalam pelbagai situasi.', 46),
    (42, '5.1.1', 'Standard Pembelajaran', 'Mengenal jenis permainan secara individu.', 51),
    (43, '5.1.2', 'Standard Pembelajaran', 'Menyenaraikan alatan dan bahan berdasarkan jenis permainan.', 51),
    (44, '5.1.3', 'Standard Pembelajaran', 'Melakukan pergerakan yang melibatkan motor halus, motor kasar dan pengamatan berdasarkan jenis permainan.', 51),
    (45, '5.1.4', 'Standard Pembelajaran', 'Memberi respons tentang permainan yang telah dijalankan.', 51)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 45 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
