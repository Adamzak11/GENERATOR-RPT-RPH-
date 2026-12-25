-- Dokumen Kurikulum Pendidikan Asas Individu Ketidakupayaan Penglihatan Tahun 1 (KP2027) sebagai DRAF: 6 Bidang Pembelajaran, 12 Subbidang Pembelajaran, 52 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-826-4). Nombor muka surat ialah nombor bercetak.
-- DK menyatakan mata pelajaran ini wajib bagi MBPK ketidakupayaan penglihatan (ms. 11). Guru memilih sendiri; sistem tidak menetapkannya.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '9bdd5823994d2130ad704cd0748538eaf07e3e0ae87236eab9b0343722936d62';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Pendidikan Asas Individu Ketidakupayaan Penglihatan Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Pendidikan Asas Individu Ketidakupayaan Penglihatan Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-826-4', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Pendidikan Asas Individu Ketidakupayaan Penglihatan Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Bidang, Subbidang dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. Mata pelajaran wajib bagi MBPK ketidakupayaan penglihatan (ms. 11).')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Pendidikan Asas Individu Ketidakupayaan Penglihatan', v_doc, 70, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Bidang Pembelajaran' else 'Subbidang Pembelajaran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Kemahiran Hidup Harian', 15),
    (2, '1.1', 'Penjagaan Kebersihan Diri', 16),
    (3, '1.2', 'Jenis Pakaian dan Cara Memakai Pakaian', 19),
    (4, '1.3', 'Penggunaan Bilik Air', 22),
    (5, '2.0', 'Orientasi dan Mobiliti', 25),
    (6, '2.1', 'Kepekaan Deria dan Pergerakan Anggota Badan', 26),
    (7, '2.2', 'Mercu Tanda dan Petanda', 30),
    (8, '2.3', 'Teknik Asas Mobiliti', 33),
    (9, '3.0', 'Kod Braille', 37),
    (10, '3.1', 'Prabraille', 38),
    (11, '3.2', 'Asas Literasi Braille', 41),
    (12, '4.0', 'Grafik Taktil', 45),
    (13, '4.1', 'Asas Grafik Taktil', 46),
    (14, '5.0', 'Peralatan Khas', 49),
    (15, '5.1', 'Mesin Braille', 50),
    (16, '5.2', 'Kanta Pembesar', 53),
    (17, '6.0', 'Asas Teknologi Digital', 57),
    (18, '6.1', 'Perkakasan Komputer', 58)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subbidang Pembelajaran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Menamakan anggota badan manusia.', 17),
    (2, '1.1.2', 'Standard Pembelajaran', 'Mengenal pasti peralatan kebersihan diri.', 17),
    (3, '1.1.3', 'Standard Pembelajaran', 'Menerangkan cara membersihkan diri.', 17),
    (4, '1.1.4', 'Standard Pembelajaran', 'Mengaplikasikan cara yang betul untuk membersihkan diri.', 17),
    (5, '1.2.1', 'Standard Pembelajaran', 'Menamakan pakaian mengikut situasi.', 20),
    (6, '1.2.2', 'Standard Pembelajaran', 'Mengenal pasti ciri-ciri pakaian.', 20),
    (7, '1.2.3', 'Standard Pembelajaran', 'Menunjuk cara memakai dan menanggalkan pakaian.', 20),
    (8, '1.2.4', 'Standard Pembelajaran', 'Mengaplikasikan cara berpakaian yang betul mengikut situasi.', 20),
    (9, '1.3.1', 'Standard Pembelajaran', 'Mengenal pasti jenis tandas.', 23),
    (10, '1.3.2', 'Standard Pembelajaran', 'Menyatakan peralatan di dalam bilik air.', 23),
    (11, '1.3.3', 'Standard Pembelajaran', 'Menamakan bahagian bilik air.', 23),
    (12, '1.3.4', 'Standard Pembelajaran', 'Menerangkan cara menggunakan bilik air.', 23),
    (13, '1.3.5', 'Standard Pembelajaran', 'Mengaplikasikan cara yang betul dan selamat menggunakan bilik air.', 23),
    (14, '2.1.1', 'Standard Pembelajaran', 'Menyatakan anggota badan yang berkaitan dengan deria.', 27),
    (15, '2.1.2', 'Standard Pembelajaran', 'Menamakan jenis deria manusia.', 27),
    (16, '2.1.3', 'Standard Pembelajaran', 'Menerangkan fungsi deria manusia.', 27),
    (17, '2.1.4', 'Standard Pembelajaran', E'Menunjuk cara menentukan:\ni. arah\nii. ruang\niii. saiz\niv. bentuk\nv. permukaan\nvi. bau\nvii. suhu', 27),
    (18, '2.1.5', 'Standard Pembelajaran', 'Menggunakan deria dan anggota badan untuk bergerak untuk di persekitaran dengan selamat.', 27),
    (19, '2.2.1', 'Standard Pembelajaran', 'Menyatakan mercu tanda dan petanda.', 31),
    (20, '2.2.2', 'Standard Pembelajaran', 'Membezakan mercu tanda dan petanda.', 31),
    (21, '2.2.3', 'Standard Pembelajaran', 'Menerangkan cara menggunakan mercu tanda dan petanda.', 31),
    (22, '2.2.4', 'Standard Pembelajaran', 'Menggunakan mercu tanda dan petanda untuk bergerak di persekitaran dengan selamat.', 31),
    (23, '2.3.1', 'Standard Pembelajaran', 'Menyatakan bahagian tongkat.', 34),
    (24, '2.3.2', 'Standard Pembelajaran', 'Mengenal pasti cara memegang tongkat.', 34),
    (25, '2.3.3', 'Standard Pembelajaran', E'Menerangkan teknik bergerak:\ni. menggunakan tongkat\nii. dengan pemandu celik\niii. tanpa pemandu celik', 34),
    (26, '2.3.4', 'Standard Pembelajaran', E'Mengaplikasikan teknik bergerak:\ni. menggunakan tongkat.\nii. dengan pemandu celik.\niii. tanpa pemandu celik', 34),
    (27, '3.1.1', 'Standard Pembelajaran', E'Menyatakan konsep prabraille iaitu:\ni. kuantiti\nii. kesedaran ruang\niii. masa\niv. saiz\nv. sentuhan', 39),
    (28, '3.1.2', 'Standard Pembelajaran', 'Membezakan objek secara taktil.', 39),
    (29, '3.1.3', 'Standard Pembelajaran', 'Memadankan objek secara taktil.', 39),
    (30, '3.1.4', 'Standard Pembelajaran', 'Meneroka maklumat daripada bahan taktil.', 39),
    (31, '3.1.5', 'Standard Pembelajaran', 'Menjejak titik Braille daripada bahan bacaan Braille.', 39),
    (32, '3.2.1', 'Standard Pembelajaran', 'Menamakan huruf dan nombor kod Braille.', 42),
    (33, '3.2.2', 'Standard Pembelajaran', 'Menjelaskan cara membaca kod Braille.', 42),
    (34, '3.2.3', 'Standard Pembelajaran', E'Membaca kod Braille dengan menggunakan teknik menjejak baris Braille iaitu:\ni. huruf\nii. perkataan\niii. ayat\niv. nombor', 42),
    (35, '3.2.4', 'Standard Pembelajaran', 'Menghasilkan tulisan kod Braille.', 42),
    (36, '4.1.1', 'Standard Pembelajaran', 'Menyatakan nama objek dalam grafik taktil.', 47),
    (37, '4.1.2', 'Standard Pembelajaran', 'Mengenal pasti petunjuk dalam grafik taktil.', 47),
    (38, '4.1.3', 'Standard Pembelajaran', 'Membezakan objek dan petunjuk dalam grafik taktil.', 47),
    (39, '4.1.4', 'Standard Pembelajaran', 'Mentafsir objek dan petunjuk dalam pelbagai grafik taktil.', 47),
    (40, '5.1.1', 'Standard Pembelajaran', 'Menamakan bahagian asas mesin Braille.', 51),
    (41, '5.1.2', 'Standard Pembelajaran', 'Menyatakan fungsi bahagian asas mesin Braille.', 51),
    (42, '5.1.3', 'Standard Pembelajaran', 'Menerangkan cara menggunakan mesin Braille.', 51),
    (43, '5.1.4', 'Standard Pembelajaran', 'Menggunakan mesin Braille dengan cara yang betul.', 51),
    (44, '5.2.1', 'Standard Pembelajaran', 'Menamakan bahagian kanta pembesar.', 54),
    (45, '5.2.2', 'Standard Pembelajaran', 'Menyatakan fungsi kanta pembesar.', 54),
    (46, '5.2.3', 'Standard Pembelajaran', 'Menerangkan cara menggunakan kanta pembesar.', 54),
    (47, '5.2.4', 'Standard Pembelajaran', 'Menggunakan kanta pembesar dengan cara yang betul untuk mendapatkan dan menyampaikan maklumat.', 54),
    (48, '6.1.1', 'Standard Pembelajaran', 'Menamakan perkakasan komputer.', 59),
    (49, '6.1.2', 'Standard Pembelajaran', 'Menyatakan fungsi perkakasan komputer.', 59),
    (50, '6.1.3', 'Standard Pembelajaran', 'Menerangkan cara menggunakan perkakasan komputer.', 59),
    (51, '6.1.4', 'Standard Pembelajaran', 'Menunjuk cara menghidupkan dan mematikan komputer.', 59),
    (52, '6.1.5', 'Standard Pembelajaran', 'Menggunakan perkakasan komputer dengan cara yang betul untuk mengakses maklumat.', 59)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 52 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
