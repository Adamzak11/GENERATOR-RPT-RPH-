-- Dokumen Kurikulum Bahasa Inggeris Sekolah Kebangsaan Tahun 1 (KP2027) sebagai DRAF: 4 Skill, 13 Subskill, 24 Learning Standard.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-799-1). Nombor muka surat ialah nombor bercetak.
-- 2.3.1, 4.3.1 dan 4.3.2 tidak dimasukkan: DK menyatakan "No Learning Standard" (diajar pada tahun berikutnya).
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := 'dca7cf3ba4f0fa3e0066a0074f55f4688ea8d457daa463d111c3c293adcd4045';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Bahasa Inggeris Sekolah Kebangsaan Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Bahasa Inggeris Sekolah Kebangsaan Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-799-1', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Bahasa Inggeris Sekolah Kebangsaan Tahun 1', 'dokumen_kurikulum', 'perdana', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Skill, Subskill dan Learning Standard. Notes, Competences dan Performance Standards belum disalin. 2.3.1, 4.3.1 dan 4.3.2 tiada standard untuk Tahun 1 (DK: "No Learning Standard").')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('perdana', 1, 'Bahasa Inggeris', v_doc, 15, 'selari') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Skill' else 'Subskill' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Listening Skill', 20),
    (2, '1.1', 'Recognise target language sounds', 21),
    (3, '1.2', 'Understand meaning in a variety of contexts', 21),
    (4, '1.3', 'Use appropriate listening strategies', 22),
    (5, '2.0', 'Speaking Skill', 26),
    (6, '2.1', 'Describe experiences in monologue', 27),
    (7, '2.2', 'Engage in conversation and informal discussion', 27),
    (8, '2.3', 'Address audiences', 27),
    (9, '2.4', 'Use appropriate speaking strategies', 27),
    (10, '3.0', 'Reading Skill', 30),
    (11, '3.1', 'Recognise words by using knowledge of the sounds of letters', 31),
    (12, '3.2', 'Reading for orientation and for information, and reading correspondence', 31),
    (13, '3.3', 'Use appropriate reading strategies', 32),
    (14, '4.0', 'Writing Skill', 36),
    (15, '4.1', 'Form letters and words in neat legible print', 37),
    (16, '4.2', 'Demonstrate orthographic control, the use of vocabulary and language forms, and text organisation', 37),
    (17, '4.3', 'Produce creative texts, essays and correspondence', 38)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subskill'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Learning Standard', 'Recognise a limited range of high-frequency target language phonemes.', 21),
    (2, '1.2.1', 'Learning Standard', 'Recognise words, names and numbers that they already know in short, simple recordings, delivered very slowly and clearly.', 21),
    (3, '1.2.2', 'Learning Standard', 'Understand short, simple instructions for actions, delivered slowly and clearly, and accompanied by visuals or gestures, to be repeated if necessary.', 21),
    (4, '1.2.3', 'Learning Standard', 'Understand short, very simple questions and statements delivered slowly and clearly, and accompanied by visuals or gestures, to be repeated if necessary.', 21),
    (5, '1.3.1', 'Learning Standard', 'Deduce the meaning of a word they hear, accompanied by a picture or an icon.', 22),
    (6, '2.1.1', 'Learning Standard', 'Describe themselves using simple words and short phrases provided they can prepare in advance.', 27),
    (7, '2.2.1', 'Learning Standard', 'Understand and use basic, formulaic expressions to greet, express thanks, apologise and take leave.', 27),
    (8, '2.2.2', 'Learning Standard', 'Ask and answer simple questions about themselves and daily routines, using short, formulaic expressions and relying on gestures to reinforce the information.', 27),
    (9, '2.4.1', 'Learning Standard', 'Indicate with simple words or gestures that they do not understand.', 27),
    (10, '3.1.1', 'Learning Standard', 'Recognise the shapes of the letters in the alphabet.', 31),
    (11, '3.1.2', 'Learning Standard', 'Recognise and sound out with support initial, medial and final sounds in a word.', 31),
    (12, '3.1.3', 'Learning Standard', 'Blend phonemes (CVC, CCVC).', 31),
    (13, '3.1.4', 'Learning Standard', 'Segment phonemes (CVC, CCVC).', 31),
    (14, '3.2.1', 'Learning Standard', 'Find information about places, times and prices on posters, flyers and notices.', 31),
    (15, '3.2.2', 'Learning Standard', 'Understand the simplest informational material with illustrations.', 31),
    (16, '3.2.3', 'Learning Standard', 'Understand from a letter, card or email the event to which they are being invited and the information given about day, time and location.', 31),
    (17, '3.3.1', 'Learning Standard', 'Deduce the meaning of a word from an accompanying picture or icon.', 32),
    (18, '3.3.2', 'Learning Standard', 'Use a simple picture dictionary to find, list and categorise words.', 32),
    (19, '4.1.1', 'Learning Standard', 'Prewriting skill: Demonstrate fine motor control with appropriate posture and pencil hold grip while drawing lines and patterns.', 37),
    (20, '4.1.2', 'Learning Standard', E'Early writing skills:\n(i) Form upper and lower case letters using regular shape and size.\n(ii) Write letters and words in a straight line from left to right with regular spaces between words.\n(iii) Copy letters and familiar high-frequency words correctly.', 37),
    (21, '4.2.1', 'Learning Standard', 'Use capital letters in personal and place names.', 37),
    (22, '4.2.2', 'Learning Standard', 'Spell familiar high-frequency words.', 37),
    (23, '4.2.3', 'Learning Standard', 'Use very basic vocabulary and structures in one-clause sentences to write simple messages.', 37),
    (24, '4.3.3', 'Learning Standard', 'Convey basic personal information in short phrases and sentences.', 38)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2);
  get diagnostics v_n = row_count;
  if v_n <> 24 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
