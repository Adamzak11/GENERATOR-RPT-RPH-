-- Dokumen Kurikulum Bahasa Inggeris (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 4 Skill, 9 Subskill, 21 Learning Standard.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-816-5). Nombor muka surat ialah nombor bercetak.
-- Tiada laluan ditetapkan: DK ini tidak menamakan laluan kurikulum tertentu.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := 'cc52064e7f641f304f2c84cb36bba966d790c6f922e08bcf5be5b0affdd3a711';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Bahasa Inggeris (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Bahasa Inggeris (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-816-5', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Bahasa Inggeris (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Skill, Subskill dan Learning Standard. Notes, Competences dan Performance Standards belum disalin. DK tidak menamakan laluan khusus.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Bahasa Inggeris (Pendidikan Khas)', v_doc, 15, 'selari') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Skill' else 'Subskill' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Listening Skill', 27),
    (2, '1.1', 'Recognise target language sounds', 30),
    (3, '1.2', 'Understand meaning in a variety of familiar contexts', 30),
    (4, '2.0', 'Speaking Skill', 33),
    (5, '2.1', 'Express simple information clearly', 36),
    (6, '2.2', 'Communicate simple information', 36),
    (7, '2.3', 'Engage in simple conversations', 36),
    (8, '3.0', 'Reading Skill', 39),
    (9, '3.1', 'Recognise words in linear and non-linear texts using knowledge of the sounds of letters', 42),
    (10, '3.2', 'Understand a variety of linear and non-linear print and digital texts by using appropriate reading strategies', 42),
    (11, '4.0', 'Writing Skill', 45),
    (12, '4.1', 'Form letters and words in neat legible print', 48),
    (13, '4.2', 'Communicate basic information for a range of purposes in print and digital media', 48)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subskill'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Learning Standard', 'Body percussions (hands, feet, fingers).', 30),
    (2, '1.1.2', 'Learning Standard', 'Voice sounds (animals, vehicles).', 30),
    (3, '1.1.3', 'Learning Standard', 'Environmental sounds (rain, waterfall).', 30),
    (4, '1.1.4', 'Learning Standard', 'Instrument sounds (guitar, piano).', 30),
    (5, '1.2.1', 'Learning Standard', 'Follow common classroom instructions.', 30),
    (6, '1.2.2', 'Learning Standard', 'Recognise familiar word combinations used in basic everyday expressions.', 30),
    (7, '1.2.3', 'Learning Standard', 'Recognise numbers 1-10 and days of the week.', 30),
    (8, '2.1.1', 'Learning Standard', 'Say familiar words related to everyday stimuli.', 36),
    (9, '2.1.2', 'Learning Standard', E'Respond to simple questions:\ni) Yes/No.', 36),
    (10, '2.2.1', 'Learning Standard', 'Tell basic personal information.', 36),
    (11, '2.2.2', 'Learning Standard', 'Express personal needs and feelings.', 36),
    (12, '2.3.1', 'Learning Standard', 'Use and understand simple words and phrases related to daily routines.', 36),
    (13, '3.1.1', 'Learning Standard', 'Recognise basic shapes of letters.', 42),
    (14, '3.1.2', 'Learning Standard', 'Identify common sight words.', 42),
    (15, '3.2.1', 'Learning Standard', 'Identify and recognise the shapes of the letters in the alphabet.', 42),
    (16, '3.2.2', 'Learning Standard', 'Recognise and sound out beginning, middle and ending sounds in a word.', 42),
    (17, '3.2.3', 'Learning Standard', 'Identify known words in simple illustrated material.', 42),
    (18, '4.1.1', 'Learning Standard', E'Prewriting skills:\ni) finger isolation;\nii) pinch and grasp; and\niii) tactile exploration of various surfaces and textures.', 48),
    (19, '4.1.2', 'Learning Standard', E'Early writing skills:\ni) trace lines and patterns; and\nii) trace letters of the alphabet.', 48),
    (20, '4.2.1', 'Learning Standard', E'Copy upper and lowercase letters using regular shape and size:\ni) trace and track (scan tactile and textures) upper and lowercase letters; and\nii) copy letters, familiar high-frequency words and short phrases correctly.', 48),
    (21, '4.2.2', 'Learning Standard', 'Form upper and lowercase letters using regular shape and size.', 49)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 21 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
