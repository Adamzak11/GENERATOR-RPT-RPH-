-- Dokumen Kurikulum Pendidikan Islam Tahun 1 (KP2027) sebagai DRAF: 7 Bidang Pembelajaran, 9 Subbidang Pembelajaran, 24 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-802-8). Nombor muka surat ialah nombor bercetak.
-- Standard dalam tulisan Jawi asal; tidak dialih ke Rumi. Ralat pengekodan PDF (ligatur lam-alif dan kalimah Allah terbalik) dibetulkan mengikut imej halaman.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '38c230f1984d905c7efcecc53ce1f2fda4d2e6b78974b5fb820adf5c3be1040d';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Pendidikan Islam Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Pendidikan Islam Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-802-8', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Pendidikan Islam Tahun 1', 'dokumen_kurikulum', 'perdana', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Bidang, Subbidang dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. Standard kekal dalam tulisan Jawi asal seperti dalam DK dan tidak dialih ke Rumi; tajuk Bidang dan Subbidang ialah tajuk Rumi daripada halaman Kandungan DK. DK menetapkan enam waktu seminggu.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('perdana', 1, 'Pendidikan Islam', v_doc, 45, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Bidang Pembelajaran' else 'Subbidang Pembelajaran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Al-Quran', 17),
    (2, '1.1', 'Asas Bacaan al-Quran', 18),
    (3, '1.2', 'Bacaan dan Hafazan: Surah al-Fatihah dan al-Ikhlas', 22),
    (4, '2.0', 'Hadis', 25),
    (5, '2.1', 'Bacaan dan Kefahaman Hadis Pilihan', 26),
    (6, '3.0', 'Akidah', 29),
    (7, '3.1', 'Keimanan Asas Kehidupan Mukmin', 30),
    (8, '4.0', 'Fiqah', 35),
    (9, '4.1', 'Konsep Bersuci', 36),
    (10, '4.2', 'Kesempurnaan Solat', 39),
    (11, '5.0', 'Akhlak dan Tasawuf', 43),
    (12, '5.1', 'Pembentukan Karakter Peribadi Mukmin', 44),
    (13, '6.0', 'Sirah', 49),
    (14, '6.1', 'Perjalanan Hidup Nabi Muhammad SAW', 50),
    (15, '7.0', 'Jawi', 53),
    (16, '7.1', 'Asas Membaca dan Menulis Jawi', 54)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subbidang Pembelajaran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', E'مپبوت حروف هجائية توڠڬل (ا هيڠݢ ى)\ni. مڠنل حروف هجائية توڠڬل (ا هيڠݢ ى) دڠن بتول.\nii. مپبوت حروف هجائية توڠڬل (ا هيڠݢ ى) دڠن سبوتن مخرج حروف يڠ بتول.', 19),
    (2, '1.1.2', 'Standard Pembelajaran', E'ممباچ حروف هجائية يڠ برباريس ساتو دان برتندا تنوين\ni. مڠنل حروف هجائية يڠ برباريس ساتو دان برتندا تنوين دڠن بتول.\nii. ممباچ حروف هجائية يڠ برباريس ساتو دان برتندا تنوين دڠن بتول دان برتجويد.', 19),
    (3, '1.1.3', 'Standard Pembelajaran', E'ممباچ حروف برباريس يڠ برسامبوڠ دڠن حروف مد (ا،و،ي)\ni. مڠنل حروف برباريس يڠ برسامبوڠ دڠن حروف مد (ا،و،ي) دڠن بتول.\nii. ممباچ حروف برباريس يڠ برسامبوڠ دڠن حروف مد (ا،و،ي) دڠن بتول دان برتجويد.', 19),
    (4, '1.1.4', 'Standard Pembelajaran', E'ممباچ کلمة يڠ مڠاندوڠي تندا سكون\ni. مڠنل کلمة يڠ مڠاندوڠي تندا سكون دڠن بتول.\nii. ممباچ کلمة يڠ مڠاندوڠي تندا سكون دڠن بتول دان برتجويد.\niii. ممباچ کلمة يڠ مڠاندوڠي باچاءن قلقلة دڠن بتول دان برتجويد.', 20),
    (5, '1.1.5', 'Standard Pembelajaran', E'ممباچ کلمة يڠ مڠاندوڠي تندا شدة\ni. مڠنل کلمة يڠ مڠاندوڠي تندا شدة دڠن بتول.\nii. ممباچ کلمة يڠ مڠاندوڠي تندا شدة دڠن بتول دان برتجويد.\niii. ممباچ کلمة يڠ مڠاندوڠي تندا شدة ڤد نون دان ميم دڠن بتول دان برتجويد.\niv. ممباچ لفظ الجلالة دڠن بتول دان برتجويد.', 20),
    (6, '1.1.6', 'Standard Pembelajaran', E'ممباچ کلمة يڠ مڠاندوڠي ڤلباݢاي باريس دان تندا\ni. ممباچ کلمة يڠ مڠاندوڠي ڤلباݢاي باريس دان تندا دڠن بتول دان برتجويد.', 20),
    (7, '1.2.1', 'Standard Pembelajaran', E'ممباچ دان مڠحفظ سورة الفاتحة\ni. ممباچ سورة الفاتحة دڠن بتول دان برتجويد.\nii. مڠحفظ سورة الفاتحة دڠن بتول دان برتجويد.', 23),
    (8, '1.2.2', 'Standard Pembelajaran', E'ممباچ دان مڠحفظ سورة الإخلاص\ni. ممباچ سورة الإخلاص دڠن بتول دان برتجويد.\nii. مڠحفظ سورة الإخلاص دڠن بتول دان برتجويد.', 23),
    (9, '2.1.1', 'Standard Pembelajaran', E'ملقساناکن تونتوتن سنة ممبري سلام\ni. مڽاتاكن تونتوتن يڠ ترداڤت دالم حديث برايكوت.\nعَنْ أبي هريرة رَضِيَ اللهُ عَنْهُ - قَالَ: قَالَ رسولُ اللهِ ﷺ: ... أَفْشُواْ السَّلَامَ بيْنَكُمْ.\n(رواه مسلم)\nii. منرڠکن حکوم ممبري دان منجواب سلام.\niii. منجلسکن چارا ممبري دان منجواب سلام مڠيکوت سنة رسول الله ﷺ.\niv. مڠهورايکن کسن مڠعملکن تيندقن ممبري سلام مڠيکوت سنة رسول الله ﷺ.\nv. مڽارنکن تيندقن مڠعملکن تونتوتن ممبري سلام مڠيکوت سنة رسول الله ﷺ برداسرکن سيتواسي.', 27),
    (10, '3.1.1', 'Standard Pembelajaran', E'مياقيني رکن ايمان\ni. مڽاتاكن ڤڠرتين رکن ايمان.\nii. منرڠکن رکن ايمان.\niii. مڠهورايكن کسن باءيق مياقيني دان عاقبت تيدق مياقيني رکن ايمان.\niv. مڽارنکن تيندقن يڠ ممبوقتيكن كأيمانن کڤد رکن ايمان برداسرکن سيتواسي.', 31),
    (11, '3.1.2', 'Standard Pembelajaran', E'مياقيني رکن إسلام\ni. مڽاتاكن ڤڠرتين رکن إسلام.\nii. منرڠکن رکن إسلام.\niii. مڠهورايكن کسن باءيق مياقيني دان عاقبت تيدق مياقيني رکن إسلام.\niv. مڽارنکن تيندقن يڠ ممبوقتيكن كأيمانن کڤد رکن إسلام برداسرکن سيتواسي.', 31),
    (12, '3.1.3', 'Standard Pembelajaran', E'برايمان کڤد الله\ni. مڽاتاكن ڤڠرتين برايمان کڤد الله.\nii. مڽاتاكن حکوم، دليل نقلي دان دليل عقلي برايمان کڤد الله.\niii. مڠهورايكن کسن باءيق برايمان دان عاقبت تيدق برايمان کڤد الله\niv. مڽارنکن تيندقن ممبوقتيكن كأيمانن کڤد الله برداسرکن سيتواسي.', 32),
    (13, '4.1.1', 'Standard Pembelajaran', E'ملقساناكن عملن برسوچي\ni. مڽاتاكن ڤڠرتين دان حکوم برسوچي.\nii. منرڠکن سبب حدث کچيل دان بسر.\niii. مڽاتاكن ڤڠرتين، شرط دان چونتوه اءير مطلق.\niv. منجلسكن چارا برسوچي دان ملقساناکنڽ برداسرکن سيتواسي.\nv. مڠهورايکن حکمه برسوچي دان عاقبت تيدق برسوچي.', 37),
    (14, '4.1.2', 'Standard Pembelajaran', E'ملقساناكن عملن بروضوء\ni. مڽاتاكن ڤڠرتين دان حکوم بروضوء.\nii. منرڠکن رکن، شرط صح دان سنة وضوء.\niii. منجلسکن چارا بروضوء مڠيکوت رکن دان سنة وضوء دڠن ترتيب.\niv. منجلسکن ڤرکارا يڠ ممبطلکن وضوء.\nv. مڠهورايکن حکمه بروضوء دان عاقبت تيدق بروضوء.', 37),
    (15, '4.2.1', 'Standard Pembelajaran', E'ملقساناكن عملي صلاة\ni. مڽاتاكن ڤڠرتين دان حکوم صلاة.\nii. منرڠكن ڤلاکوان صلاة سچارا ترتيب.\niii. منجلسکن عملي صلاة سچارا ترتيب.\niv. مڠهورايکن کسن صلاة سچارا ترتيب.\nv. مڠهورايکن عاقبت منيڠݢلکن صلاة.', 40),
    (16, '5.1.1', 'Standard Pembelajaran', E'مڽايڠي ديري سنديري برداسرکن سنة رسول اللّه ﷺ\ni. مڽاتاكن ڤڠرتين سايڠي ديري سنديري.\nii. منجلسکن چارا مڽايڠي ديري سنديري.\niii. مڠهورايکن کلبيهن مڽايڠي ديري سنديري دان عاقبت مڠابايکنڽ.\niv. مڽارنکن تيندقن مڠعملکن ادب مڽايڠي ديري سنديري برداسرکن سيتواسي.', 45),
    (17, '5.1.2', 'Standard Pembelajaran', E'منطاعتي الله ملالوءي عملن ذکر الله برداسرکن سنة رسول اللّه ﷺ\ni. مڽاتاكن ڤڠرتين منطاعتي الله ملالوءي ذکر الله.\nii. منجلسکن چارا ذکر الله دالم كهيدوڤن.\niii. مڠهورايکن کلبيهن مڠعملکن ذکر الله دالم منطاعتي الله دان عاقبت مڠابايکنڽ.\niv. مڽارنکن تيندقن مڠعملکن ذکر الله دالم منطاعتي الله برداسرکن سيتواسي.', 45),
    (18, '5.1.3', 'Standard Pembelajaran', E'کسوڤنن ماكن دان مينوم برداسرکن سنة رسول اللّه ﷺ\ni. مڽاتاكن ڤڠرتين ماکن دان مينوم سچارا سوڤن.\nii. منجلسکن چارا ماکن دان مينوم سچارا سوڤن.\niii. مڠهورايکن کلبيهن مڠعملکن ادب ماکن دان مينوم سچارا سوڤن دان عاقبت مڠابايکنڽ.\niv. مڽارنکن تيندقن مڠعملکن ادب ماکن دان مينوم سچارا سوڤن برداسرکن سيتواسي.', 46),
    (19, '5.1.4', 'Standard Pembelajaran', E'برتڠݢوڠجواب ترهادڤ اهلي کلوارݢ برداسرکن سنة رسول اللّه ﷺ\ni. مڽاتاكن ڤڠرتين برتڠݢوڠجواب ترهادڤ اهلي کلوارݢ.\nii. منجلسکن چارا برتڠݢوڠجواب ترهادڤ اهلي کلوارݢ.\niii. مڠهورايکن کلبيهن برتڠݢوڠجواب ترهادڤ اهلي کلوارݢ دان عاقبت مڠابايکنڽ.\niv. مڽارنکن تيندقن مڠعملکن ادب ترهادڤ اهلي کلوارݢ برداسرکن سيتواسي.', 46),
    (20, '6.1.1', 'Standard Pembelajaran', E'منلادني ڤريستيوا كلاهيرن نبي محمدﷺ دان کهيدوڤن كانق۲ بݢيندا\ni. مڽاتاكن كأيستيميواءن سلسيله رسول الله ﷺ سبله باڤ دان ايبو.\nii. منرڠكن كأيستيميواءن دان ارهاص يڠ برلاکو کڤد نبي محمد ﷺ ملالوءي ڤريستيوا كلاهيرن دان كهيدوڤن كانق۲ بݢيندا.\niii. منجلسکن تيندقن يڠ بوليه دچونتوهي درڤد عبرة ڤريستيوا كلاهيرن دان كهيدوڤن كانق۲ نبي محمد ﷺ برداسرکن سيتواسي دالم کهيدوڤن.', 51),
    (21, '7.1.1', 'Standard Pembelajaran', E'مڽبوت دان منوليس حروف جاوي توڠݢل\ni. مڠنل حروف جاوي توڠݢل (ا-ڽ) دڠن بتول.\nii. مڽبوت حروف جاوي توڠݢل (ا-ڽ) دڠن بتول.\niii. منوليس حروف جاوي توڠݢل (ا-ڽ) دڠن بتول.', 55),
    (22, '7.1.2', 'Standard Pembelajaran', E'منوليس حروف جاوي تيدق برسامبوڠ دان برسامبوڠ\ni. مڠنل دان منوليس حروف جاوي تيدق برسامبوڠ دڠن بتول.\nii. مڠنل دان منوليس حروف جاوي برسامبوڠ دڠن بتول.', 56),
    (23, '7.1.3', 'Standard Pembelajaran', E'مڽبوت دان منوليس ڤادنن حروف رومي-جاوي\ni. مڠنل ڤادنن حروف رومي-جاوي دڠن بتول.\nii. مڽبوت ڤادنن حروف رومي-جاوي دڠن بتول.\niii. منوليس ڤادنن حروف رومي-جاوي دڠن بتول.', 56),
    (24, '7.1.4', 'Standard Pembelajaran', E'ممباچ دان منوليس ڤرکاتاءن يڠ ترديري درڤد ݢابوڠن دوا سوکو کات تربوک\ni. مڠنل حروف ۏوکل دان کونسونن دڠن بتول.\nii. ممباچ سوکو کات تربوک دڠن بتول.\niii. منوليس سوکو کات تربوک دڠن بتول.', 57)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 24 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
