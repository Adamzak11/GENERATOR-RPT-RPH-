-- Dokumen Kurikulum Pendidikan Jasmani (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 4 Bidang Pembelajaran, 7 Subbidang Pembelajaran, 107 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-824-0). Nombor muka surat ialah nombor bercetak.
-- Tiada laluan ditetapkan: DK ini tidak menamakan laluan kurikulum tertentu. P/K/A disusun berselang-seli dalam setiap subbidang.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '1ec8f19f2b605c37f2ad7292844b3d7a72ecd76e8b56a0572ab5f3f88e4b897e';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Pendidikan Jasmani (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Pendidikan Jasmani (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-824-0', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Pendidikan Jasmani (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Bidang, Subbidang dan Standard Pembelajaran (Psikomotor, Kognitif, Afektif). Nota, Kompetensi dan Standard Prestasi belum disalin. DK tidak menamakan laluan khusus. Bidang 3.0 tiada subbidang bernombor. Pendidikan Luar dan Akuatik Asas ialah pilihan sekolah (ms. 36).')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Pendidikan Jasmani (Pendidikan Khas)', v_doc, 40, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Bidang Pembelajaran' else 'Subbidang Pembelajaran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Asas Pergerakan', 19),
    (2, '1.1', 'Konsep Pergerakan', 20),
    (3, '1.2', 'Kemahiran Pergerakan Lokomotor dan Bukan Lokomotor', 22),
    (4, '1.3', 'Pergerakan Berirama', 24),
    (5, '1.4', 'Gimnastik Asas', 26),
    (6, '2.0', 'Sukan dan Permainan', 31),
    (7, '2.1', 'Kemahiran Manipulasi', 32),
    (8, '3.0', 'Rekreasi dan Pendidikan Luar', 35),
    (9, '4.0', 'Kecergasan Fizikal', 45),
    (10, '4.1', 'Komponen Kecergasan Fizikal', 46),
    (11, '4.2', 'Komponen Kecergasan Fizikal Berdasarkan Kesihatan', 48)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subbidang Pembelajaran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, 'A1.1.1', 'Standard Pembelajaran (Afektif)', 'Bersedia dari segi pakaian, peralatan serta kawasan yang selamat dan sesuai.', 21),
    (2, 'K1.1.1', 'Standard Pembelajaran (Kognitif)', 'Mengenal pasti bahagian tubuh badan yang digunakan semasa membuat pergerakan asas.', 21),
    (3, 'P1.1.1', 'Standard Pembelajaran (Psikomotor)', 'Melakukan pergerakan asas yang melibatkan kesedaran tubuh badan daripada segi bentuk, imbangan, pemindahan berat badan dan layangan.', 21),
    (4, 'A1.1.2', 'Standard Pembelajaran (Afektif)', 'Mematuhi arahan guru semasa melakukan aktiviti fizikal.', 21),
    (5, 'K1.1.2', 'Standard Pembelajaran (Kognitif)', 'Menyatakan pelbagai arah pergerakan badan yang boleh dilakukan.', 21),
    (6, 'P1.1.2', 'Standard Pembelajaran (Psikomotor)', 'Melakukan pergerakan mengikut arah hadapan, belakang, kiri dan kanan dengan rangsangan.', 21),
    (7, 'A1.1.3', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 21),
    (8, 'K1.1.3', 'Standard Pembelajaran (Kognitif)', 'Mengenal pasti bahagian tubuh badan yang boleh menjadi tapak sokongan semasa membuat pergerakan.', 21),
    (9, 'A1.1.4', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif semasa melakukan aktiviti tanpa mengira perbezaan individu.', 21),
    (10, 'P1.1.3', 'Standard Pembelajaran (Psikomotor)', 'Melakukan pergerakan dalam laluan lurus, berlengkok, berlingkar dan zig-zag.', 21),
    (11, 'K1.1.4', 'Standard Pembelajaran (Kognitif)', 'Menunjukkan arah dan laluan pergerakan.', 21),
    (12, 'A1.1.5', 'Standard Pembelajaran (Afektif)', 'Bekerjasama semasa melakukan aktiviti fizikal dalam kumpulan', 21),
    (13, 'A1.2.1', 'Standard Pembelajaran (Afektif)', 'Mematuhi arahan guru semasa melakukan aktiviti fizikal.', 23),
    (14, 'K1.2.1', 'Standard Pembelajaran (Kognitif)', 'Mengenal pasti nama pergerakan lokomotor.', 23),
    (15, 'P1.2.1', 'Standard Pembelajaran (Psikomotor)', 'Melakukan kemahiran asas berjalan, berlari atau melompat', 23),
    (16, 'A1.2.2', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti dalam ruang yang ditetapkan.', 23),
    (17, 'K1.2.2', 'Standard Pembelajaran (Kognitif)', 'Menyatakan pergerakan lokomotor yang digunakan dalam situasi kehidupan harian berdasarkan carian maklumat daripada pelbagai sumber.', 23),
    (18, 'A1.2.3', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 23),
    (19, 'K1.2.3', 'Standard Pembelajaran (Kognitif)', 'Mengenal pasti nama pergerakan bukan lokomotor.', 23),
    (20, 'A1.2.4', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif bersama rakan, guru dan ahli kumpulan dalam pelbagai situasi semasa melakukan aktiviti.', 23),
    (21, 'P1.2.2', 'Standard Pembelajaran (Psikomotor)', 'Melakukan pergerakan membongkok, mengayun, memusing, mengilas, meregang, menolak atau menarik.', 23),
    (22, 'K1.2.4', 'Standard Pembelajaran (Kognitif)', 'Menyatakan pergerakan bukan lokomotor yang digunakan dalam situasi kehidupan harian.', 23),
    (23, 'A1.2.5', 'Standard Pembelajaran (Afektif)', 'Bekerjasama mencapai matlamat yang sama semasa melakukan aktiviti fizikal dalam kumpulan.', 23),
    (24, 'A1.3.1', 'Standard Pembelajaran (Afektif)', 'Mematuhi arahan guru semasa melakukan aktiviti fizikal.', 25),
    (25, 'P1.3.1', 'Standard Pembelajaran (Psikomotor)', 'Meniru pergerakan pelbagai watak berdasarkan rangsangan muzik atau visual.', 25),
    (26, 'K1.3.1', 'Standard Pembelajaran (Kognitif)', 'Menamakan watak yang ditiru.', 25),
    (27, 'A1.3.2', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti dalam ruang yang ditetapkan.', 25),
    (28, 'P1.3.2', 'Standard Pembelajaran (Psikomotor)', 'Bergerak dalam empat kiraan menggunakan pelbagai pergerakan lokomotor mengikut tempo.', 25),
    (29, 'K1.3.2', 'Standard Pembelajaran (Kognitif)', 'Menyatakan pergerakan lokomotor yang digunakan dalam empat kiraan.', 25),
    (30, 'A1.3.3', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 25),
    (31, 'A1.3.4', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif bersama rakan, guru dan ahli kumpulan dalam pelbagai situasi semasa melakukan aktiviti.', 25),
    (32, 'P1.3.3', 'Standard Pembelajaran (Psikomotor)', 'Meniru pergerakan dalam empat kiraan mengikut tempo.', 25),
    (33, 'K1.3.3', 'Standard Pembelajaran (Kognitif)', 'Membezakan pergerakan lokomotor dan bukan lokomotor berdasarkan carian maklumat daripada pelbagai sumber.', 25),
    (34, 'A1.3.5', 'Standard Pembelajaran (Afektif)', 'Bekerjasama mencapai matlamat yang sama semasa melakukan aktiviti fizikal dalam kumpulan.', 25),
    (35, 'A1.4.1', 'Standard Pembelajaran (Afektif)', 'Bersedia dari segi pakaian, peralatan serta kawasan yang selamat dan sesuai.', 27),
    (36, 'P1.4.1', 'Standard Pembelajaran (Psikomotor)', 'Meneroka pelbagai aksi pergerakan haiwan yang menggunakan dua, tiga dan empat bahagian badan untuk bergerak.', 27),
    (37, 'K1.4.1', 'Standard Pembelajaran (Kognitif)', 'Menamakan haiwan berdasarkan aksi pergerakan yang dilakukan.', 27),
    (38, 'A1.4.2', 'Standard Pembelajaran (Afektif)', 'Mematuhi arahan guru semasa melakukan aktiviti fizikal.', 27),
    (39, 'A1.4.3', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti dalam ruang yang ditetapkan.', 27),
    (40, 'P1.4.2', 'Standard Pembelajaran (Psikomotor)', 'Melakukan imbangan dengan sebelah kaki di sisi, hadapan dan belakang mengikut kesesuaian menggunakan pelbagai alat sokongan keseimbangan.', 27),
    (41, 'K1.4.2', 'Standard Pembelajaran (Kognitif)', 'Menyatakan imbangan yang dipelajari.', 27),
    (42, 'A1.4.4', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 27),
    (43, 'A1.4.5', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif bersama rakan, guru dan ahli kumpulan dalam pelbagai situasi semasa melakukan aktiviti.', 27),
    (44, 'A1.4.6', 'Standard Pembelajaran (Afektif)', 'Bekerjasama mencapai matlamat yang sama semasa melakukan aktiviti fizikal dalam kumpulan.', 28),
    (45, 'P1.4.3', 'Standard Pembelajaran (Psikomotor)', 'Melakukan imbangan dengan empat, tiga, dua dan satu tapak sokongan pada bahagian badan mengikut kesesuaian menggunakan pelbagai alat sokongan keseimbangan.', 27),
    (46, 'K1.4.3', 'Standard Pembelajaran (Kognitif)', 'Mengenal pasti kedudukan badan yang membantu kestabilan.', 27),
    (47, 'A1.4.7', 'Standard Pembelajaran (Afektif)', 'Menerima kelebihan dan kekurangan diri ahli kumpulan semasa melakukan aktiviti.', 28),
    (48, 'A2.1.1', 'Standard Pembelajaran (Afektif)', 'Bersedia dari segi pakaian, peralatan serta kawasan yang selamat dan sesuai.', 33),
    (49, 'P2.1.1', 'Standard Pembelajaran (Psikomotor)', 'Membaling objek pelbagai saiz ke pelbagai arah dan aras mengikut tahap keupayaan MBPK.', 33),
    (50, 'A2.1.2', 'Standard Pembelajaran (Afektif)', 'Mematuhi arahan guru semasa melakukan aktiviti fizikal.', 33),
    (51, 'K2.1.1', 'Standard Pembelajaran (Kognitif)', 'Menyatakan cara membaling dan menangkap objek.', 33),
    (52, 'A2.1.3', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti dalam ruang yang ditetapkan.', 33),
    (53, 'P2.1.2', 'Standard Pembelajaran (Psikomotor)', 'Menangkap objek mengikut tahap keupayaan MBPK.', 33),
    (54, 'A2.1.4', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 33),
    (55, 'A2.1.5', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif bersama rakan, guru dan ahli kumpulan dalam pelbagai situasi semasa melakukan aktiviti.', 33),
    (56, 'K2.1.2', 'Standard Pembelajaran (Kognitif)', 'Menyatakan cara menghantar dan menahan objek.', 33),
    (57, 'A2.1.6', 'Standard Pembelajaran (Afektif)', 'Bekerjasama mencapai matlamat yang sama semasa melakukan aktiviti fizikal dalam kumpulan.', 33),
    (58, 'P2.1.3', 'Standard Pembelajaran (Psikomotor)', 'Menghantar dan menahan objek mengikut tahap keupayaan MBPK.', 33),
    (59, 'A2.1.7', 'Standard Pembelajaran (Afektif)', 'Menerima kelebihan dan kekurangan diri ahli kumpulan semasa melakukan aktiviti.', 33),
    (60, 'A3.1.1', 'Standard Pembelajaran (Afektif)', 'Bersedia dari segi pakaian, peralatan dan kawasan yang selamat dan sesuai.', 37),
    (61, 'P3.1.1', 'Standard Pembelajaran (Psikomotor)', 'Bermain permainan tradisional.', 37),
    (62, 'K3.1.1', 'Standard Pembelajaran (Kognitif)', 'Menyatakan nama permainan tradisional.', 37),
    (63, 'A3.1.2', 'Standard Pembelajaran (Afektif)', 'Mematuhi arahan guru semasa melakukan aktiviti fizikal.', 37),
    (64, 'P3.1.2', 'Standard Pembelajaran (Psikomotor)', 'Membina objek dengan menggunakan pelbagai bahan secara bebas.', 37),
    (65, 'K3.1.2', 'Standard Pembelajaran (Kognitif)', 'Menyatakan bahan yang digunakan dalam membina objek.', 37),
    (66, 'A3.1.3', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti dalam ruang yang ditetapkan.', 37),
    (67, 'P3.1.3', 'Standard Pembelajaran (Psikomotor)', 'Membina objek dengan pelbagai bahan berdasarkan tema.', 37),
    (68, 'A3.1.4', 'Standard Pembelajaran (Afektif)', 'Mematuhi peraturan dan langkah-langkah keselamatan semasa melakukan aktiviti.', 37),
    (69, 'P3.1.4', 'Psikomotor: Pendidikan Luar (pilihan sekolah)', 'Mencari lokasi menggunakan arah kanan, kiri, hadapan dan belakang dalam kawasan sekolah.', 39),
    (70, 'K3.1.3', 'Kognitif: Pendidikan Luar (pilihan sekolah)', 'Menyatakan nama arah yang dipelajari.', 39),
    (71, 'A3.1.5', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 37),
    (72, 'P3.1.5', 'Psikomotor: Pendidikan Luar (pilihan sekolah)', 'Mencari harta karun menggunakan arah kanan, kiri, hadapan dan belakang serta maklumat (petunjuk).', 39),
    (73, 'K3.1.4', 'Kognitif: Pendidikan Luar (pilihan sekolah)', 'Menyatakan maklumat (petunjuk) bagi mencari harta karun.', 39),
    (74, 'A3.1.6', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif dalam pelbagai situasi semasa melakukan aktiviti.', 37),
    (75, 'P3.1.6', 'Psikomotor: Akuatik Asas (pilihan sekolah)', 'Melakukan kemahiran masuk ke dalam air dengan menggunakan teknik slide in.', 41),
    (76, 'A3.1.7', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti secara berpasangan dan berkumpulan dengan aktif dan seronok.', 38),
    (77, 'P3.1.7', 'Psikomotor: Akuatik Asas (pilihan sekolah)', 'Melakukan kemahiran berdiri di dalam air dengan menggunakan bantuan alat apungan.', 41),
    (78, 'K3.1.5', 'Kognitif: Akuatik Asas (pilihan sekolah)', 'Menyatakan teknik yang dipelajari untuk masuk ke dalam air.', 41),
    (79, 'A3.1.8', 'Standard Pembelajaran (Afektif)', 'Bekerjasama mencapai matlamat kumpulan semasa melakukan aktiviti fizikal.', 38),
    (80, 'P3.1.8', 'Psikomotor: Akuatik Asas (pilihan sekolah)', 'Melakukan kemahiran berjalan di dalam air dengan menggunakan bantuan alat apungan.', 41),
    (81, 'A4.1.1', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti dalam ruang yang ditetapkan.', 47),
    (82, 'K4.1.1', 'Standard Pembelajaran (Kognitif)', 'Menyatakan kelajuan degupan jantung dan pernafasan semasa melakukan aktiviti memanaskan badan menggunakan pelbagai sumber teknologi.', 47),
    (83, 'P4.1.1', 'Standard Pembelajaran (Psikomotor)', 'Melakukan pelbagai aktiviti memanaskan badan yang boleh meningkatkan kelajuan pernafasan dan degupan jantung.', 47),
    (84, 'A4.1.2', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 47),
    (85, 'K4.1.2', 'Standard Pembelajaran (Kognitif)', 'Menyatakan kelajuan degupan jantung dan pernafasan selepas melakukan aktiviti menyejukkan badan menggunakan pelbagai sumber teknologi.', 47),
    (86, 'A4.1.3', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif dalam pelbagai situasi semasa melakukan aktiviti.', 47),
    (87, 'P4.1.2', 'Standard Pembelajaran (Psikomotor)', 'Melakukan pelbagai aktiviti menyejukkan badan yang boleh menurunkan kelajuan pernafasan dan degupan jantung.', 47),
    (88, 'K4.1.3', 'Standard Pembelajaran (Kognitif)', 'Menyenaraikan aktiviti memanaskan badan dan menyejukkan badan.', 47),
    (89, 'A4.1.4', 'Standard Pembelajaran (Afektif)', 'Melakukan aktiviti secara berpasangan dan berkumpulan dengan aktif dan seronok.', 47),
    (90, 'K4.2.1', 'Standard Pembelajaran (Kognitif)', 'Menamakan organ utama yang terlibat mengepam darah dan pernafasan.', 49),
    (91, 'A4.2.1', 'Standard Pembelajaran (Afektif)', 'Bersedia dari segi pakaian, peralatan serta kawasan yang selamat dan sesuai.', 49),
    (92, 'P4.2.1', 'Standard Pembelajaran (Psikomotor)', 'Melakukan pelbagai aktiviti fizikal bagi meningkatkan kapasiti aerobik dalam jangka masa yang ditetapkan.', 49),
    (93, 'K4.2.2', 'Standard Pembelajaran (Kognitif)', 'Menyenaraikan aktiviti fizikal yang boleh menguatkan jantung.', 49),
    (94, 'A4.2.2', 'Standard Pembelajaran (Afektif)', 'Mematuhi arahan guru semasa melakukan aktiviti fizikal.', 49),
    (95, 'P4.2.2', 'Standard Pembelajaran (Psikomotor)', 'Melakukan senaman regangan dinamik dan statik pada sendi-sendi utama.', 49),
    (96, 'K4.2.3', 'Standard Pembelajaran (Kognitif)', 'Menyatakan tujuan melakukan senaman regangan.', 49),
    (97, 'P4.2.3', 'Standard Pembelajaran (Psikomotor)', 'Melakukan dan mengekalkan posisi sedia tekan tubi suaian, wall squat dan ringkuk tubi separa selama 5 hingga 10 saat dengan beberapa ulangan mengikut keupayaan MBPK.', 49),
    (98, 'K4.2.4', 'Standard Pembelajaran (Kognitif)', 'Menamakan otot utama yang terlibat semasa melakukan senaman daya tahan otot.', 49),
    (99, 'A4.2.3', 'Standard Pembelajaran (Afektif)', 'Mematuhi peraturan dan langkah-langkah keselamatan semasa melakukan aktiviti.', 49),
    (100, 'P4.2.4', 'Standard Pembelajaran (Psikomotor)', 'Mengukur ketinggian dan menimbang berat badan dengan bimbingan.', 50),
    (101, 'K4.2.5', 'Standard Pembelajaran (Kognitif)', 'Menyatakan ukuran tinggi dan berat badan sendiri.', 50),
    (102, 'A4.2.4', 'Standard Pembelajaran (Afektif)', 'Mengambil bahagian dalam aktiviti secara aktif.', 49),
    (103, 'P4.2.5', 'Standard Pembelajaran (Psikomotor)', 'Merekod pertumbuhan diri sendiri daripada aspek tinggi dan berat dengan bimbingan.', 50),
    (104, 'K4.2.6', 'Standard Pembelajaran (Kognitif)', 'Mengenal pasti bentuk badan kurus, sederhana dan berlebihan berat badan.', 50),
    (105, 'P4.2.6', 'Standard Pembelajaran (Psikomotor)', 'Melakukan ujian Standard Pengukuran Indeks Jisim Badan [Body Mass Index (BMI)] untuk Murid Sekolah Malaysia Berumur Lima hingga Sembilan Tahun (BMI 5-9T) dengan bimbingan.', 50),
    (106, 'A4.2.5', 'Standard Pembelajaran (Afektif)', 'Berinteraksi secara positif dalam pelbagai situasi semasa melakukan aktiviti.', 49),
    (107, 'K4.2.7', 'Standard Pembelajaran (Kognitif)', 'Menyatakan status BMI diri sendiri dengan bimbingan.', 50)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = case when i.kod ~ '^[PKA]3[.]' then '3.0' else substr(i.kod, 2, 3) end;
  get diagnostics v_n = row_count;
  if v_n <> 107 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
