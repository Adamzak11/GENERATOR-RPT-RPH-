-- Dokumen Kurikulum Bahasa Melayu (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 4 Kemahiran, 4 Subkemahiran, 14 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-815-8). Nombor muka surat ialah nombor bercetak.
-- Tiada laluan ditetapkan: DK ini tidak menamakan laluan kurikulum tertentu.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := '2e1a396e6c432a7964c5913375d6e957052defd4c7d2c34ae62419fea8ee4340';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Bahasa Melayu (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Bahasa Melayu (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-815-8', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Bahasa Melayu (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Kemahiran, Subkemahiran dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. DK tidak menamakan laluan khusus. Aspek Seni Bahasa (ms. 35) tiada standard bernombor; DK meminta ia diserapkan dalam keempat-empat kemahiran.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Bahasa Melayu (Pendidikan Khas)', v_doc, 10, 'selari') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Kemahiran' else 'Subkemahiran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Kemahiran Mendengar', 19),
    (2, '1.1', 'Mendengar bunyi, huruf, suku kata, perkataan, frasa dan ayat.', 21),
    (3, '2.0', 'Kemahiran Bertutur', 23),
    (4, '2.1', 'Menyebut huruf, suku kata, perkataan, frasa dan ayat.', 25),
    (5, '3.0', 'Kemahiran Membaca', 27),
    (6, '3.1', 'Membaca dan memberikan respons terhadap suku kata, perkataan, frasa dan ayat.', 29),
    (7, '4.0', 'Kemahiran Menulis', 31),
    (8, '4.1', 'Menulis huruf, suku kata, perkataan dan ayat dengan betul dan kemas.', 33)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subkemahiran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Mendengar untuk mengenal pasti pelbagai bunyi, huruf dan suku kata.', 21),
    (2, '1.1.2', 'Standard Pembelajaran', 'Mendengar untuk mengecam perkataan, frasa dan ayat tunggal.', 21),
    (3, '1.1.3', 'Standard Pembelajaran', 'Mendengar untuk memberikan respons terhadap perkataan dan frasa.', 21),
    (4, '1.1.4', 'Standard Pembelajaran', 'Mendengar untuk memberikan respons terhadap ayat tunggal.', 21),
    (5, '2.1.1', 'Standard Pembelajaran', 'Menyebut huruf vokal dan konsonan dengan betul.', 25),
    (6, '2.1.2', 'Standard Pembelajaran', 'Menyebut suku kata, perkataan, frasa dan ayat tunggal dengan betul.', 25),
    (7, '2.1.3', 'Standard Pembelajaran', 'Menyebut untuk memberikan respons terhadap ayat tunggal dengan sebutan yang betul dan intonasi yang sesuai secara sopan mengikut situasi.', 25),
    (8, '3.1.1', 'Standard Pembelajaran', 'Membaca untuk mengenal pasti suku kata dan perkataan.', 29),
    (9, '3.1.2', 'Standard Pembelajaran', 'Membaca perkataan, frasa dan ayat tunggal dengan sebutan yang betul dan intonasi yang sesuai.', 29),
    (10, '3.1.3', 'Standard Pembelajaran', 'Membaca dan memberikan respons terhadap maklumat daripada pelbagai bahan bacaan.', 29),
    (11, '4.1.1', 'Standard Pembelajaran', 'Melakar pelbagai bentuk di udara dan pada kertas.', 33),
    (12, '4.1.2', 'Standard Pembelajaran', 'Menyurih huruf, suku kata, perkataan dan ayat tunggal.', 33),
    (13, '4.1.3', 'Standard Pembelajaran', 'Menyalin suku kata, perkataan, frasa dan ayat tunggal.', 33),
    (14, '4.1.4', 'Standard Pembelajaran', 'Menulis perkataan dan ayat tunggal dengan betul dan kemas.', 33)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 14 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
