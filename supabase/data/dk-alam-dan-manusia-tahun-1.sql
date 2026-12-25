-- Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu Tahun 1 (KP2027) sebagai DRAF: 6 Tema, 8 Tajuk, 83 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-806-6). Nombor muka surat ialah nombor bercetak.
-- Standard boleh digabung jalin dalam sesi PdP mengikut kesesuaian (ms. 14).
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '603cfb30bf04aea114a4ee9e81d72bd75cb94719a686cfb304b3ed6a51c338b3';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-806-6', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Alam dan Manusia: Pembelajaran Bersepadu Tahun 1', 'dokumen_kurikulum', 'perdana', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Tema, Tajuk dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('perdana', 1, 'Alam dan Manusia: Pembelajaran Bersepadu', v_doc, 30, 'berturutan') returning id into v_subj;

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
    (10, '5.1', 'Kraf Cahaya', 52),
    (11, '5.2', 'Mercu Tanda', 54),
    (12, '6.0', 'Adiwira Cilik', 57),
    (13, '6.1', 'Pemikir Adiwira', 61),
    (14, '6.2', 'Pentas Adiwira', 62)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Tajuk'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Menyatakan bahagian tubuh manusia.', 18),
    (2, '1.1.2', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan bahagian tubuh manusia dengan sebutan yang betul mengikut tempo.', 18),
    (3, '1.1.3', 'Standard Pembelajaran', 'Memainkan corak irama melodi lagu berkaitan bahagian tubuh manusia menggunakan perkusi badan.', 18),
    (4, '1.1.4', 'Standard Pembelajaran', 'Mengenal pasti bahagian tubuh manusia yang berkaitan dengan deria.', 19),
    (5, '1.1.5', 'Standard Pembelajaran', 'Melukis bahagian tubuh yang berkaitan dengan deria.', 19),
    (6, '1.1.6', 'Standard Pembelajaran', 'Menggunakan pelbagai deria untuk membezakan objek berdasarkan ciri-ciri tertentu.', 19),
    (7, '1.1.7', 'Standard Pembelajaran', 'Mengenal pasti perubahan yang berlaku pada diri sejak dilahirkan.', 19),
    (8, '1.1.8', 'Standard Pembelajaran', 'Membandingkan dan membezakan tumbesaran dengan rakan dari segi saiz dan tinggi.', 19),
    (9, '1.1.9', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan keluarga dengan sebutan dan pic yang betul mengikut tempo.', 20),
    (10, '1.1.10', 'Standard Pembelajaran', 'Melakukan pergerakan berdasarkan lirik lagu.', 20),
    (11, '1.1.11', 'Standard Pembelajaran', 'Menyenaraikan ahli keluarga terdekat.', 20),
    (12, '1.1.12', 'Standard Pembelajaran', 'Mengenal pasti ciri-ciri yang diwarisi oleh anak daripada ibu, bapa, nenek dan datuk.', 20),
    (13, '1.1.13', 'Standard Pembelajaran', 'Menjelas melalui contoh ciri-ciri yang diwarisi oleh anak daripada ibu, bapa, nenek dan datuk.', 20),
    (14, '1.1.14', 'Standard Pembelajaran', 'Menyatakan cara menzahirkan perasaan kasih sayang kepada ahli keluarga.', 21),
    (15, '1.1.15', 'Standard Pembelajaran', 'Menghasilkan karya sebagai tanda penghargaan kepada ahli keluarga.', 21),
    (16, '2.1.1', 'Standard Pembelajaran', 'Menyatakan cara menjaga kesihatan diri.', 26),
    (17, '2.1.2', 'Standard Pembelajaran', 'Menghubung kait cara menjaga kebersihan diri dan kepentingannya.', 26),
    (18, '2.1.3', 'Standard Pembelajaran', 'Menunjuk cara menjaga kebersihan diri.', 26),
    (19, '2.1.4', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan penjagaan dan kebersihan diri dengan sebutan dan pic yang betul mengikut tempo.', 26),
    (20, '2.1.5', 'Standard Pembelajaran', 'Melakukan pergerakan berdasarkan lirik lagu.', 27),
    (21, '2.1.6', 'Standard Pembelajaran', 'Menghasilkan karya tentang kebersihan diri.', 27),
    (22, '2.1.7', 'Standard Pembelajaran', 'Menyatakan hidangan makan utama dalam kehidupan harian.', 27),
    (23, '2.1.8', 'Standard Pembelajaran', 'Menyatakan kepentingan mengambil hidangan makan utama dalam kehidupan harian', 27),
    (24, '2.1.9', 'Standard Pembelajaran', 'Merancang menu harian berdasarkan hidangan makan utama.', 27),
    (25, '2.1.10', 'Standard Pembelajaran', 'Membentuk dan membina model makanan.', 28),
    (26, '2.1.11', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan kepentingan makanan dengan sebutan dan pic yang betul mengikut tempo.', 28),
    (27, '2.1.12', 'Standard Pembelajaran', 'Memainkan detik lagu berkaitan kepentingan makanan menggunakan alat perkusi.', 28),
    (28, '2.1.13', 'Standard Pembelajaran', 'Menunjuk cara postur yang betul dalam melakukan aktiviti harian.', 28),
    (29, '2.1.14', 'Standard Pembelajaran', 'Menyatakan kepentingan amalan tidur dan rehat yang cukup untuk kesihatan diri.', 29),
    (30, '3.1.1', 'Standard Pembelajaran', 'Menyatakan situasi selamat dan situasi tidak selamat di persekitaran murid.', 34),
    (31, '3.1.2', 'Standard Pembelajaran', 'Mengenal pasti situasi selamat dan tidak selamat yang boleh berlaku di pelbagai tempat.', 34),
    (32, '3.1.3', 'Standard Pembelajaran', 'Mengenal pasti maklumat diri yang tidak boleh didedahkan kepada orang yang tidak dikenali.', 35),
    (33, '3.1.4', 'Standard Pembelajaran', 'Menyatakan sentuhan tidak selamat dan sentuhan tidak selesa.', 35),
    (34, '3.1.5', 'Standard Pembelajaran', 'Menyatakan situasi sentuhan tidak selamat dan sentuhan tidak selesa.', 35),
    (35, '3.1.6', 'Standard Pembelajaran', 'Menunjuk cara kemahiran berkata TIDAK kepada sentuhan tidak selamat dan sentuhan tidak selesa.', 36),
    (36, '3.1.7', 'Standard Pembelajaran', 'Menyatakan tindakan yang boleh diambil ketika menghadapi situasi tidak selamat.', 36),
    (37, '3.1.8', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan keselamatan dengan sebutan dan pic yang betul mengikut tempo.', 36),
    (38, '3.1.9', 'Standard Pembelajaran', 'Menghasilkan karya berkaitan dengan situasi tidak selamat.', 36),
    (39, '3.1.10', 'Standard Pembelajaran', 'Mengenal pasti pasukan keselamatan dan tugas mereka.', 37),
    (40, '3.1.11', 'Standard Pembelajaran', 'Menghasilkan karya berdasarkan gambar pasukan keselamatan.', 37),
    (41, '3.1.12', 'Standard Pembelajaran', 'Mempamerkan dan menerangkan hasil karya.', 37),
    (42, '4.1.1', 'Standard Pembelajaran', 'Mengenal pasti benda hidup dan benda bukan hidup.', 42),
    (43, '4.1.2', 'Standard Pembelajaran', 'Membandingkan dan membezakan ciri benda hidup dan benda bukan hidup.', 42),
    (44, '4.1.3', 'Standard Pembelajaran', 'Mengenal pasti keperluan asas manusia, haiwan dan tumbuhan.', 42),
    (45, '4.1.4', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan manusia, tumbuhan dan haiwan dengan sebutan dan pic yang betul mengikut tempo.', 43),
    (46, '4.1.5', 'Standard Pembelajaran', 'Menghubung kait keperluan asas manusia, haiwan dan tumbuhan dengan kepentingannya.', 43),
    (47, '4.1.6', 'Standard Pembelajaran', 'Menerangkan keperluan makanan, air dan udara yang bersih kepada manusia.', 43),
    (48, '4.1.7', 'Standard Pembelajaran', 'Mengenal pasti kehendak dalam kehidupan.', 44),
    (49, '4.1.8', 'Standard Pembelajaran', 'Menyatakan perbezaan antara keperluan asas dan kehendak.', 44),
    (50, '4.1.9', 'Standard Pembelajaran', 'Menerangkan bunyi yang didengar di sekeliling.', 44),
    (51, '4.1.10', 'Standard Pembelajaran', 'Mengenal pasti cara bunyi dihasilkan.', 44),
    (52, '4.1.11', 'Standard Pembelajaran', 'Menghasilkan pelbagai bunyi menggunakan suara.', 44),
    (53, '4.1.12', 'Standard Pembelajaran', 'Meneroka gabungan bunyi daripada bahan bukan alat muzik.', 45),
    (54, '4.1.13', 'Standard Pembelajaran', 'Menyatakan bunyi yang berfaedah dan bunyi yang memudaratkan dalam pelbagai situasi.', 45),
    (55, '4.1.14', 'Standard Pembelajaran', 'Memerihalkan emosi kendiri yang dialami dalam kehidupan harian.', 45),
    (56, '4.1.15', 'Standard Pembelajaran', 'Mengenal pasti emosi yang dialami berdasarkan situasi.', 45),
    (57, '4.1.16', 'Standard Pembelajaran', 'Menjelaskan cara mengurus emosi dalam pelbagai situasi.', 46),
    (58, '4.1.17', 'Standard Pembelajaran', 'Menghasilkan lakaran bagi menunjukkan emosi yang dialami.', 46),
    (59, '4.1.18', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan emosi dengan sebutan dan pic yang betul mengikut tempo.', 46),
    (60, '5.1.1', 'Standard Pembelajaran', 'Menyatakan sumber cahaya yang terdapat di sekeliling.', 52),
    (61, '5.1.2', 'Standard Pembelajaran', 'Menyatakan kepentingan cahaya.', 52),
    (62, '5.1.3', 'Standard Pembelajaran', 'Membanding beza aktiviti yang dijalankan dalam keadaan terang dan gelap.', 52),
    (63, '5.1.4', 'Standard Pembelajaran', 'Menyatakan kesan cahaya peranti digital kepada kesihatan mata.', 52),
    (64, '5.1.5', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan cahaya dengan sebutan dan pic yang betul mengikut tempo.', 53),
    (65, '5.1.6', 'Standard Pembelajaran', 'Melakukan pergerakan berdasarkan muzik yang didengar.', 53),
    (66, '5.1.7', 'Standard Pembelajaran', 'Meneroka pelbagai kraf yang menggunakan sumber cahaya di Malaysia dan luar negara.', 53),
    (67, '5.1.8', 'Standard Pembelajaran', 'Menghasilkan kraf berkaitan sumber cahaya.', 53),
    (68, '5.2.1', 'Standard Pembelajaran', 'Mengenal pasti mercu tanda setempat.', 54),
    (69, '5.2.2', 'Standard Pembelajaran', 'Mengenal pasti mercu tanda Malaysia.', 54),
    (70, '5.2.3', 'Standard Pembelajaran', 'Mengenal pasti mercu tanda di luar negara.', 54),
    (71, '5.2.4', 'Standard Pembelajaran', 'Menyanyikan lagu berkaitan mercu tanda di Malaysia dengan sebutan dan pic yang betul mengikut tempo.', 54),
    (72, '5.2.5', 'Standard Pembelajaran', 'Melukis rupa mercu tanda di Malaysia.', 55),
    (73, '5.2.6', 'Standard Pembelajaran', 'Membina model mercu tanda Malaysia.', 55),
    (74, '5.2.7', 'Standard Pembelajaran', 'Menyatakan langkah penghasilan model mercu tanda yang dibina.', 55),
    (75, '5.2.8', 'Standard Pembelajaran', 'Mempamerkan dan menerangkan model mercu tanda yang dibina.', 55),
    (76, '6.1.1', 'Standard Pembelajaran', 'Mengenal pasti masalah berkaitan diri, keluarga, persekitaran atau alam sekitar.', 61),
    (77, '6.1.2', 'Standard Pembelajaran', 'Menyatakan cara penyelesaian masalah yang dikenal pasti.', 61),
    (78, '6.1.3', 'Standard Pembelajaran', 'Merancang penyelesaian kepada masalah yang dikenal pasti.', 61),
    (79, '6.1.4', 'Standard Pembelajaran', 'Menghasilkan produk untuk masalah yang dikenal pasti.', 61),
    (80, '6.2.1', 'Standard Pembelajaran', 'Mengenal pasti aktiviti untuk pembentangan produk yang dihasilkan.', 62),
    (81, '6.2.2', 'Standard Pembelajaran', 'Memilih aktiviti yang akan dilaksanakan untuk pembentangan produk yang dihasilkan.', 62),
    (82, '6.2.3', 'Standard Pembelajaran', 'Merancang aktiviti untuk persiapan pembentangan produk yang dihasilkan.', 62),
    (83, '6.2.4', 'Standard Pembelajaran', 'Melaksanakan pembentangan yang telah dirancang.', 62)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 83 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
