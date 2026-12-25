-- Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 6 Tema, 8 Tajuk, 65 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-823-3). Nombor muka surat ialah nombor bercetak.
-- Tiada laluan ditetapkan: DK ini tidak menamakan laluan kurikulum tertentu.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '451737b842c137d136da354ee025289b72dbecb5646f88b9661ff3d6d68b86c0';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-823-3', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Tema, Tajuk dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. DK tidak menamakan laluan khusus.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Alam dan Manusia: Pembelajaran Bersepadu (Pendidikan Khas)', v_doc, 30, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Tema' else 'Tajuk' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Saya Unik dan Istimewa', 15),
    (2, '1.1', 'Diri Saya dan Keluarga', 17),
    (3, '2.0', 'Saya Sihat, Saya Gembira', 23),
    (4, '2.1', 'Segar dan Ceria', 25),
    (5, '3.0', 'Kekal Selamat', 31),
    (6, '3.1', 'Jaga Diri, Jaga Kita', 33),
    (7, '4.0', 'Indahnya Alam', 39),
    (8, '4.1', 'Inspirasi Alam', 41),
    (9, '5.0', 'Jendela Dunia', 49),
    (10, '5.1', 'Kraf Cahaya', 51),
    (11, '5.2', 'Mercu Tanda', 53),
    (12, '6.0', 'Adiwira Cilik', 57),
    (13, '6.1', 'Pemikir Adiwira', 60),
    (14, '6.2', 'Pentas Adiwira', 61)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Tajuk'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Menyatakan bahagian tubuh manusia.', 17),
    (2, '1.1.2', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan tubuh badan dengan pic yang betul mengikut tempo.', 17),
    (3, '1.1.3', 'Standard Pembelajaran', 'Memainkan corak irama melodi lagu berkaitan bahagian tubuh manusia menggunakan perkusi badan.', 18),
    (4, '1.1.4', 'Standard Pembelajaran', 'Menyatakan bahagian tubuh manusia yang berkaitan dengan deria.', 18),
    (5, '1.1.5', 'Standard Pembelajaran', 'Melukis bahagian tubuh yang berkaitan dengan deria menggunakan pelbagai kaedah.', 18),
    (6, '1.1.6', 'Standard Pembelajaran', 'Menggunakan pelbagai deria untuk mengenal pasti ciri-ciri sensori objek tertentu.', 19),
    (7, '1.1.7', 'Standard Pembelajaran', 'Menyatakan perubahan yang berlaku pada diri sejak dilahirkan.', 19),
    (8, '1.1.8', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan keluarga dengan pic yang betul mengikut tempo.', 19),
    (9, '1.1.9', 'Standard Pembelajaran', 'Mengenal pasti ahli keluarga terdekat.', 20),
    (10, '1.1.10', 'Standard Pembelajaran', 'Menyatakan cara menzahirkan perasaan kasih sayang kepada ahli keluarga dengan pelbagai cara.', 20),
    (11, '1.1.11', 'Standard Pembelajaran', 'Menghasilkan karya sebagai tanda penghargaan kepada ahli keluarga.', 20),
    (12, '2.1.1', 'Standard Pembelajaran', 'Menyatakan cara menjaga kesihatan diri.', 25),
    (13, '2.1.2', 'Standard Pembelajaran', 'Menyatakan cara menjaga kebersihan diri.', 25),
    (14, '2.1.3', 'Standard Pembelajaran', 'Menunjukkan cara menjaga kebersihan diri.', 25),
    (15, '2.1.4', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan penjagaan dan kebersihan diri dengan pic yang betul mengikut tempo.', 26),
    (16, '2.1.5', 'Standard Pembelajaran', 'Melakukan pergerakan berdasarkan lirik lagu.', 26),
    (17, '2.1.6', 'Standard Pembelajaran', 'Menghasilkan karya tentang kebersihan diri.', 26),
    (18, '2.1.7', 'Standard Pembelajaran', 'Menyatakan hidangan makan utama dalam kehidupan harian.', 26),
    (19, '2.1.8', 'Standard Pembelajaran', 'Menyatakan kepentingan mengambil hidangan makan utama dalam kehidupan harian.', 27),
    (20, '2.1.9', 'Standard Pembelajaran', 'Membentuk dan membina model makanan sihat.', 27),
    (21, '2.1.10', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan kepentingan makanan dengan pic yang betul mengikut tempo.', 27),
    (22, '2.1.11', 'Standard Pembelajaran', 'Menunjuk cara postur yang betul dalam melakukan aktiviti harian.', 28),
    (23, '2.1.12', 'Standard Pembelajaran', 'Menyatakan kepentingan tidur dan rehat yang cukup.', 28),
    (24, '3.1.1', 'Standard Pembelajaran', 'Menyatakan situasi selamat dan situasi tidak selamat di persekitaran.', 33),
    (25, '3.1.2', 'Standard Pembelajaran', 'Mengenal pasti maklumat diri yang tidak boleh didedahkan kepada orang yang tidak dikenali.', 34),
    (26, '3.1.3', 'Standard Pembelajaran', 'Menyatakan sentuhan tidak selamat dan sentuhan tidak selesa.', 34),
    (27, '3.1.4', 'Standard Pembelajaran', 'Menyatakan tindakan yang boleh dilakukan ketika menghadapi situasi tidak selamat.', 35),
    (28, '3.1.5', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan situasi selamat dan tidak selamat dengan pic yang betul mengikut tempo.', 35),
    (29, '3.1.6', 'Standard Pembelajaran', 'Mengenal pasti pasukan keselamatan dan tugas mereka.', 36),
    (30, '3.1.7', 'Standard Pembelajaran', 'Menghasilkan karya berdasarkan gambar pasukan keselamatan.', 36),
    (31, '3.1.8', 'Standard Pembelajaran', 'Mempamer dan bercerita tentang hasil karya.', 36),
    (32, '4.1.1', 'Standard Pembelajaran', 'Menyatakan benda hidup dan benda bukan hidup.', 41),
    (33, '4.1.2', 'Standard Pembelajaran', 'Membandingkan dan membezakan ciri benda hidup dan benda bukan hidup.', 41),
    (34, '4.1.3', 'Standard Pembelajaran', 'Mengenal pasti keperluan asas manusia, haiwan dan tumbuhan.', 42),
    (35, '4.1.4', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan manusia, tumbuhan dan haiwan dengan pic yang betul mengikut tempo.', 42),
    (36, '4.1.5', 'Standard Pembelajaran', 'Menyatakan bunyi yang didengar di sekeliling.', 42),
    (37, '4.1.6', 'Standard Pembelajaran', 'Meneroka pelbagai bunyi dari bahan yang bukan alat muzik.', 43),
    (38, '4.1.7', 'Standard Pembelajaran', 'Menyatakan bunyi yang berfaedah dan bunyi yang memudaratkan dalam pelbagai situasi.', 43),
    (39, '4.1.8', 'Standard Pembelajaran', 'Menyatakan emosi yang dialami dalam kehidupan harian.', 44),
    (40, '4.1.9', 'Standard Pembelajaran', 'Menjelaskan cara mengurus emosi dalam pelbagai situasi.', 44),
    (41, '4.1.10', 'Standard Pembelajaran', 'Menghasilkan lakaran bagi menunjukkan emosi yang dialami.', 45),
    (42, '4.1.11', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan keindahan alam dengan pic yang betul mengikut tempo.', 45),
    (43, '5.1.1', 'Standard Pembelajaran', 'Menyatakan sumber cahaya yang terdapat di sekeliling.', 51),
    (44, '5.1.2', 'Standard Pembelajaran', 'Menyatakan kepentingan cahaya.', 51),
    (45, '5.1.3', 'Standard Pembelajaran', 'Membanding beza aktiviti yang dijalankan dalam keadaan terang dan gelap.', 51),
    (46, '5.1.4', 'Standard Pembelajaran', 'Menyatakan kesan cahaya peranti digital kepada kesihatan mata.', 52),
    (47, '5.1.5', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan cahaya dengan pic yang betul mengikut tempo.', 52),
    (48, '5.1.6', 'Standard Pembelajaran', 'Melakukan pergerakan berdasarkan muzik yang didengar.', 52),
    (49, '5.1.7', 'Standard Pembelajaran', 'Meneroka pelbagai kraf yang menggunakan sumber cahaya.', 52),
    (50, '5.1.8', 'Standard Pembelajaran', 'Menghasilkan kraf berkaitan sumber cahaya.', 52),
    (51, '5.2.1', 'Standard Pembelajaran', 'Mengenal pasti mercu tanda setempat.', 53),
    (52, '5.2.2', 'Standard Pembelajaran', 'Mengenal pasti mercu tanda Malaysia.', 53),
    (53, '5.2.3', 'Standard Pembelajaran', 'Mengenal pasti mercu tanda di luar negara.', 53),
    (54, '5.2.4', 'Standard Pembelajaran', 'Menyanyikan atau berisyarat lagu berkaitan mercu tanda Malaysia dengan pic yang betul mengikut tempo.', 54),
    (55, '5.2.5', 'Standard Pembelajaran', 'Melukis rupa mercu tanda Malaysia.', 54),
    (56, '5.2.6', 'Standard Pembelajaran', 'Membina model mercu tanda Malaysia.', 54),
    (57, '5.2.7', 'Standard Pembelajaran', 'Mempamerkan model mercu tanda Malaysia.', 54),
    (58, '6.1.1', 'Standard Pembelajaran', 'Mengenal pasti masalah berkaitan diri, keluarga, persekitaran atau alam sekitar.', 60),
    (59, '6.1.2', 'Standard Pembelajaran', 'Menyatakan cara penyelesaian masalah yang dikenal pasti.', 60),
    (60, '6.1.3', 'Standard Pembelajaran', 'Merancang penyelesaian kepada masalah yang dikenal pasti.', 60),
    (61, '6.1.4', 'Standard Pembelajaran', 'Menghasilkan produk untuk masalah yang dikenal pasti.', 60),
    (62, '6.2.1', 'Standard Pembelajaran', 'Mengenal pasti aktiviti untuk pembentangan produk yang dihasilkan.', 61),
    (63, '6.2.2', 'Standard Pembelajaran', 'Memilih aktiviti yang akan dilaksanakan untuk pembentangan produk yang dihasilkan.', 61),
    (64, '6.2.3', 'Standard Pembelajaran', 'Merancang aktiviti untuk pembentangan produk yang dihasilkan.', 61),
    (65, '6.2.4', 'Standard Pembelajaran', 'Melaksanakan pembentangan yang telah dirancang.', 61)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 65 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
