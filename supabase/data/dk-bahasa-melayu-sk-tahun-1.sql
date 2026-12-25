-- Dokumen Kurikulum Bahasa Melayu Sekolah Kebangsaan Tahun 1 (KP2027) sebagai DRAF: 4 Kemahiran, 9 Subkemahiran, 26 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-797-7). Nombor muka surat ialah nombor bercetak.
-- Aspek Seni Bahasa tiada standard sendiri dalam DK; ia diajar melalui standard kemahiran (ms. 49).
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '031dfb927fe305dade2cd1215dd0dccb109085dfd0d5b5ad039256808e19eefd';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Bahasa Melayu Sekolah Kebangsaan Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Bahasa Melayu Sekolah Kebangsaan Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-797-7', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Bahasa Melayu Sekolah Kebangsaan Tahun 1', 'dokumen_kurikulum', 'perdana', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Kemahiran, Subkemahiran dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. Aspek Seni Bahasa (ms. 47-49) dilaksanakan melalui Standard Pembelajaran kemahiran bahasa.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('perdana', 1, 'Bahasa Melayu', v_doc, 10, 'selari') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Kemahiran' else 'Subkemahiran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Kemahiran Mendengar', 19),
    (2, '1.1', 'Mendengar dan memahami maklumat penting dengan telitinya.', 22),
    (3, '1.2', 'Mendengar dan memberikan respons terhadap maklumat yang disaring secara sopan.', 23),
    (4, '2.0', 'Kemahiran Bertutur', 27),
    (5, '2.1', 'Bertutur berdasarkan maklumat penting secara sopan dalam pelbagai situasi.', 30),
    (6, '2.2', 'Bertutur dan memberikan respons terhadap maklumat yang disaring secara berhemah.', 31),
    (7, '2.3', 'Bertutur dan menyampaikan pelbagai maklumat secara berhemah.', 31),
    (8, '3.0', 'Kemahiran Membaca', 35),
    (9, '3.1', 'Membaca pelbagai bahan dan mendapatkan maklumat penting.', 38),
    (10, '3.2', 'Membaca dan memahami pelbagai maklumat penting secara jelas dan tepat.', 39),
    (11, '4.0', 'Kemahiran Menulis', 41),
    (12, '4.1', 'Menulis ayat secara mekanis dengan betulnya dan kemasnya.', 44),
    (13, '4.2', 'Membina dan menulis ayat yang bermakna.', 44)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subkemahiran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Mendengar untuk mengecam nama pelbagai bunyi persekitaran melalui lagu dan permainan bahasa.', 22),
    (2, '1.1.2', 'Standard Pembelajaran', 'Mendengar untuk mengecam nama abjad dan bunyi suku kata melalui lagu yang berirama lagu kanak-kanak dan permainan bahasa.', 22),
    (3, '1.1.3', 'Standard Pembelajaran', 'Mendengar untuk mengecam sebutan perkataan, frasa dan ujaran dengan intonasi yang sesuai.', 22),
    (4, '1.2.1', 'Standard Pembelajaran', 'Mendengar untuk memberikan respons terhadap ujaran yang disampaikan secara sopan.', 23),
    (5, '1.2.2', 'Standard Pembelajaran', E'Mendengar untuk memberikan respons terhadap ucapan yang sopan mengikut situasi;\ni. ucapan selamat\nii. ucapan penghargaan\niii. permohonan maaf', 23),
    (6, '1.2.3', 'Standard Pembelajaran', 'Mendengar untuk memberikan respons terhadap arahan secara sopan mengikut situasi di rumah dan di sekolah.', 24),
    (7, '1.2.4', 'Standard Pembelajaran', 'Mendengar untuk memberikan respons terhadap pertanyaan secara sopan mengikut situasi di rumah dan di sekolah.', 24),
    (8, '2.1.1', 'Standard Pembelajaran', 'Mengajuk bunyi persekitaran melalui lagu dan permainan bahasa.', 30),
    (9, '2.1.2', 'Standard Pembelajaran', 'Menyebut abjad dan bunyi suku kata dengan sebutan yang betul melalui lagu dan permainan bahasa.', 30),
    (10, '2.1.3', 'Standard Pembelajaran', 'Menyebut perkataan, frasa, dan ujaran yang didengar dengan sebutan yang betul dan intonasi yang sesuai.', 30),
    (11, '2.2.1', 'Standard Pembelajaran', 'Menyebut dan menggunakan ujaran secara sopan mengikut situasi di rumah dan di sekolah.', 31),
    (12, '2.2.2', 'Standard Pembelajaran', 'Menyebut dan menggunakan ujaran secara sopan berdasarkan konteks.', 31),
    (13, '2.3.1', 'Standard Pembelajaran', 'Bertutur tentang perihal diri dan keluarga dengan menggunakan perkataan, frasa dan ayat secara spontan dan sopan berdasarkan konteks.', 31),
    (14, '2.3.2', 'Standard Pembelajaran', 'Bercerita tentang cerita yang mengandungi nilai-nilai murni berdasarkan bahan.', 32),
    (15, '2.3.3', 'Standard Pembelajaran', 'Berlakon tentang cerita yang mengandungi nilai-nilai murni berdasarkan konteks.', 32),
    (16, '3.1.1', 'Standard Pembelajaran', 'Membaca untuk mengenal, mengecam simbol dan abjad melalui lagu dan permainan bahasa.', 38),
    (17, '3.1.2', 'Standard Pembelajaran', 'Membaca suku kata dan perkataan melalui lagu dan permainan bahasa.', 38),
    (18, '3.1.3', 'Standard Pembelajaran', 'Membaca perkataan, frasa dan ayat dengan sebutan yang betul.', 38),
    (19, '3.2.1', 'Standard Pembelajaran', 'Membaca ayat dengan sebutan yang betul dan intonasi yang sesuai untuk memahami konteks.', 39),
    (20, '3.2.2', 'Standard Pembelajaran', 'Membaca untuk memahami maklumat daripada bahan berdasarkan konteks.', 39),
    (21, '3.2.3', 'Standard Pembelajaran', 'Membaca untuk memberikan respons berdasarkan konteks secara sopan.', 39),
    (22, '4.1.1', 'Standard Pembelajaran', 'Melakar pelbagai bentuk atau corak yang sesuai.', 44),
    (23, '4.1.2', 'Standard Pembelajaran', 'Membentuk dan menekap abjad dengan betulnya.', 44),
    (24, '4.1.3', 'Standard Pembelajaran', 'Menyalin abjad, suku kata, perkataan, frasa dan ayat.', 44),
    (25, '4.2.1', 'Standard Pembelajaran', 'Menggabungkan dan membentuk suku kata, perkataan dan frasa.', 44),
    (26, '4.2.2', 'Standard Pembelajaran', 'Membina dan menulis ayat dengan binaan ayat yang betul.', 44)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 26 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
