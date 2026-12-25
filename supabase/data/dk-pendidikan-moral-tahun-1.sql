-- Dokumen Kurikulum Pendidikan Moral Tahun 1 (KP2027) sebagai DRAF: 5 Bidang Pembelajaran, 19 Tajuk, 57 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-803-5). Nombor muka surat ialah nombor bercetak.
-- Fail bertarikh 17 Nov 2026, diperoleh daripada salinan di gurubesar.my kerana portal BPK tidak dapat dicapai.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '1109d648734bdc4655baab8e61dbd11ef3f64f71d5c1899f6ec4fa5d28dee76f';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Pendidikan Moral Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Pendidikan Moral Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-803-5', v_url,
          'Fail PDF diperoleh daripada salinan awam di gurubesar.my. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Pendidikan Moral Tahun 1', 'dokumen_kurikulum', 'perdana', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Bidang, Tajuk dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. Fail (bertarikh 17 Nov 2026) diperoleh daripada salinan di gurubesar.my, bukan terus dari portal BPK. Salinan DK Bahasa Inggeris SK di laman yang sama didapati sepadan 72/72 halaman dengan fail rasmi. Semak semula jika BPK mengeluarkan versi baharu.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('perdana', 1, 'Pendidikan Moral', v_doc, 50, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Bidang Pembelajaran' else 'Tajuk' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Pembentukan Diri', 17),
    (2, '1.1', 'Kenali Diri', 20),
    (3, '1.2', 'Sayangi Diri', 20),
    (4, '1.3', 'Disiplin Diri', 20),
    (5, '1.4', 'Hemat Berbelanja', 21),
    (6, '2.0', 'Keluarga Saya', 23),
    (7, '2.1', 'Kenali Peranan Ahli Keluarga', 26),
    (8, '2.2', 'Sayangi Ahli Keluarga', 27),
    (9, '2.3', 'Hormati Ahli Keluarga', 27),
    (10, '2.4', 'Amalan Agama atau Kepercayaan Keluarga', 27),
    (11, '3.0', 'Hubungan Saya dengan Sekolah', 29),
    (12, '3.1', 'Kenali Sekolah', 32),
    (13, '3.2', 'Sayangi Sekolah', 32),
    (14, '3.3', 'Hormati Warga Sekolah', 32),
    (15, '3.4', 'Patuhi Peraturan Sekolah', 33),
    (16, '4.0', 'Kemoralan Sosial', 35),
    (17, '4.1', 'Interaksi dalam Pergaulan', 38),
    (18, '4.2', 'Keprihatinan terhadap Haiwan', 38),
    (19, '4.3', 'Adab Penggunaan Peranti Digital', 39),
    (20, '5.0', 'Negaraku Malaysia', 41),
    (21, '5.1', 'Mengenali Kepelbagaian Bangsa', 44),
    (22, '5.2', 'Mengenali Kepelbagaian Bahasa', 44),
    (23, '5.3', 'Mengenali Kepelbagaian Budaya', 45),
    (24, '5.4', 'Mengenali Kepelbagaian Agama atau Kepercayaan', 45)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Tajuk'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Mengenal pasti maklumat diri.', 20),
    (2, '1.1.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menyatakan maklumat diri.', 20),
    (3, '1.1.3', 'Standard Pembelajaran', 'Mempamerkan keyakinan semasa berkongsi maklumat diri.', 20),
    (4, '1.2.1', 'Standard Pembelajaran', 'Menyatakan cara menyayangi diri daripada aspek kebersihan.', 20),
    (5, '1.2.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menyayangi diri.', 20),
    (6, '1.2.3', 'Standard Pembelajaran', 'Menjaga kebersihan diri.', 20),
    (7, '1.3.1', 'Standard Pembelajaran', 'Menyatakan cara mengurus masa dengan baik.', 20),
    (8, '1.3.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila mengurus masa dengan baik.', 20),
    (9, '1.3.3', 'Standard Pembelajaran', 'Mengurus masa dengan baik.', 20),
    (10, '1.4.1', 'Standard Pembelajaran', 'Menyatakan cara berbelanja secara berhemat.', 21),
    (11, '1.4.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila berbelanja secara berhemat.', 21),
    (12, '1.4.3', 'Standard Pembelajaran', 'Berbelanja secara berhemat.', 21),
    (13, '2.1.1', 'Standard Pembelajaran', 'Menyatakan peranan ahli keluarga.', 26),
    (14, '2.1.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan tentang peranan ahli keluarga.', 26),
    (15, '2.1.3', 'Standard Pembelajaran', 'Menunjukkan peranan sebagai ahli keluarga.', 26),
    (16, '2.2.1', 'Standard Pembelajaran', 'Menyatakan cara menyayangi ahli keluarga.', 27),
    (17, '2.2.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menyayangi ahli keluarga.', 27),
    (18, '2.2.3', 'Standard Pembelajaran', 'Mempamerkan cara menyayangi ahli keluarga.', 27),
    (19, '2.3.1', 'Standard Pembelajaran', 'Menjelaskan cara menghormati ahli keluarga.', 27),
    (20, '2.3.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menghormati ahli keluarga.', 27),
    (21, '2.3.3', 'Standard Pembelajaran', 'Menunjukkan cara menghormati ahli keluarga.', 27),
    (22, '2.4.1', 'Standard Pembelajaran', 'Menyatakan amalan agama atau kepercayaan keluarga yang dilaksanakan dalam kehidupan harian.', 27),
    (23, '2.4.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan terhadap amalan agama atau kepercayaan keluarga yang dilaksanakan dalam kehidupan harian.', 27),
    (24, '2.4.3', 'Standard Pembelajaran', 'Menunjukkan amalan agama atau kepercayaan keluarga dalam kehidupan harian.', 27),
    (25, '3.1.1', 'Standard Pembelajaran', 'Menyatakan cara menjaga kemudahan sekolah.', 32),
    (26, '3.1.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menjaga kemudahan sekolah.', 32),
    (27, '3.1.3', 'Standard Pembelajaran', 'Menjaga kemudahan sekolah.', 32),
    (28, '3.2.1', 'Standard Pembelajaran', 'Menyatakan cara menjaga kebersihan sekolah.', 32),
    (29, '3.2.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menjaga kebersihan sekolah.', 32),
    (30, '3.2.3', 'Standard Pembelajaran', 'Menjaga kebersihan sekolah.', 32),
    (31, '3.3.1', 'Standard Pembelajaran', 'Menyatakan cara menghormati warga sekolah.', 32),
    (32, '3.3.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menghormati warga sekolah.', 32),
    (33, '3.3.3', 'Standard Pembelajaran', 'Menghormati warga sekolah.', 32),
    (34, '3.4.1', 'Standard Pembelajaran', 'Menyatakan cara mematuhi peraturan sekolah.', 33),
    (35, '3.4.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila mematuhi peraturan sekolah.', 33),
    (36, '3.4.3', 'Standard Pembelajaran', 'Mematuhi peraturan sekolah.', 33),
    (37, '4.1.1', 'Standard Pembelajaran', 'Menyatakan cara berinteraksi dengan sopan.', 38),
    (38, '4.1.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila berinteraksi dengan sopan.', 38),
    (39, '4.1.3', 'Standard Pembelajaran', 'Menunjukkan cara berinteraksi dengan sopan.', 38),
    (40, '4.2.1', 'Standard Pembelajaran', 'Menyatakan cara menyayangi haiwan.', 38),
    (41, '4.2.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menyayangi haiwan.', 38),
    (42, '4.2.3', 'Standard Pembelajaran', 'Menunjukkan cara menyayangi haiwan.', 38),
    (43, '4.3.1', 'Standard Pembelajaran', 'Menyatakan cara menggunakan peranti digital secara beradab.', 39),
    (44, '4.3.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menggunakan peranti digital secara beradab.', 39),
    (45, '4.3.3', 'Standard Pembelajaran', 'Menggunakan peranti digital secara beradab.', 39),
    (46, '5.1.1', 'Standard Pembelajaran', 'Menyatakan kepelbagaian bangsa di Malaysia.', 44),
    (47, '5.1.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila berinteraksi dengan pelbagai bangsa di Malaysia.', 44),
    (48, '5.1.3', 'Standard Pembelajaran', 'Menunjukkan sikap hormat terhadap kepelbagaian bangsa di Malaysia.', 44),
    (49, '5.2.1', 'Standard Pembelajaran', 'Menyatakan kepelbagaian bahasa di Malaysia.', 44),
    (50, '5.2.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila mengetahui kepelbagaian bahasa di Malaysia.', 44),
    (51, '5.2.3', 'Standard Pembelajaran', 'Menunjukkan sikap hormat terhadap kepelbagaian bahasa di Malaysia.', 44),
    (52, '5.3.1', 'Standard Pembelajaran', 'Menyenaraikan kepelbagaian budaya di Malaysia.', 45),
    (53, '5.3.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila menghormati kepelbagaian budaya di Malaysia.', 45),
    (54, '5.3.3', 'Standard Pembelajaran', 'Menunjukkan sikap hormat terhadap kepelbagaian budaya di Malaysia.', 45),
    (55, '5.4.1', 'Standard Pembelajaran', 'Menyatakan kepelbagaian agama atau kepercayaan di Malaysia.', 45),
    (56, '5.4.2', 'Standard Pembelajaran', 'Mengekspresikan perasaan apabila mengetahui kepelbagaian agama atau kepercayaan di Malaysia.', 45),
    (57, '5.4.3', 'Standard Pembelajaran', 'Menunjukkan sikap hormat terhadap kepelbagaian agama atau kepercayaan di Malaysia.', 45)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 57 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
