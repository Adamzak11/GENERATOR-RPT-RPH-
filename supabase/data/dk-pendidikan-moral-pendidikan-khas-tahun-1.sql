-- Dokumen Kurikulum Pendidikan Moral (Pendidikan Khas) Tahun 1 (KP2027) sebagai DRAF: 3 Bidang Pembelajaran, 8 Subbidang Pembelajaran, 19 Standard Pembelajaran.
-- Teks diekstrak terus daripada PDF rasmi KPM (ISBN 978-967-420-822-6). Nombor muka surat ialah nombor bercetak.
-- PDF ini ialah imej tanpa teks, jadi kandungan ditaip semula dengan melihat halaman. Di bawah subbidang 2.2 (ms. 24) DK mencetak kod 2.1.1 dan 2.1.2 sekali lagi; kod dikekalkan seperti dicetak.
-- Guru tidak nampak data ini sehingga ia disemak dan diterbitkan. Selamat dijalankan semula.
do $$
declare
  v_sha constant text := 'b3e5051b4a62354dee5913a6e382ed99bf4921ea1f61b9dd02a269917b78f348';
  v_url constant text := 'https://bpk.moe.gov.my/kurikulum/kp2027/dokumen-kurikulum/sekolah-rendah/tahun-1';
  v_src uuid; v_doc uuid; v_subj uuid; v_n integer;
begin
  if exists (select 1 from public.curriculum_documents where file_sha256 = v_sha) then
    raise notice 'Dokumen Kurikulum Pendidikan Moral (Pendidikan Khas) Tahun 1 sudah dimasukkan.'; return;
  end if;

  insert into public.curriculum_sources (name, issuing_body, reference_no, official_url, notes)
  values ('Kurikulum Persekolahan 2027: Dokumen Kurikulum Pendidikan Moral (Pendidikan Khas) Tahun 1', 'Bahagian Pembangunan Kurikulum, Kementerian Pendidikan Malaysia',
          'ISBN 978-967-420-822-6', v_url,
          'Fail PDF dibekalkan oleh pemilik sistem. URL ialah halaman senarai DK Tahun 1 di portal BPK.')
  returning id into v_src;
  insert into public.curriculum_documents (source_id, title, document_type, education_category, year_levels, version_label, official_url, file_sha256, notes)
  values (v_src, 'Dokumen Kurikulum Pendidikan Moral (Pendidikan Khas) Tahun 1', 'dokumen_kurikulum', 'ppki', '{1}', 'KP2027, Terbitan 2026', v_url, v_sha,
          'Kandungan disalin: Bidang, Subbidang dan Standard Pembelajaran. Nota, Kompetensi dan Standard Prestasi belum disalin. DK tidak menamakan laluan khusus. PDF ini imej tanpa teks, jadi kandungan ditaip semula daripada imej halaman. Di bawah subbidang 2.2 (ms. 24) DK mencetak kod 2.1.1 dan 2.1.2 sekali lagi, nampaknya silap cetak; kod dikekalkan seperti dicetak.')
  returning id into v_doc;
  insert into public.subjects (education_category, year_level, name, governing_document_id, sort_order, agihan)
  values ('ppki', 1, 'Pendidikan Moral (Pendidikan Khas)', v_doc, 50, 'berturutan') returning id into v_subj;

  insert into public.curriculum_units (subject_id, document_id, unit_type, official_code, title, page_ref, sort_order)
  select v_subj, v_doc, case when kod like '%.0' then 'Bidang Pembelajaran' else 'Subbidang Pembelajaran' end, kod, tajuk, ms::text, susun from (values
    (1, '1.0', 'Pembentukan Diri Saya', 15),
    (2, '1.1', 'Kenali Diri', 16),
    (3, '1.2', 'Sayangi Diri', 18),
    (4, '1.3', 'Hargai Hak Milik Peribadi', 19),
    (5, '2.0', 'Keluarga Saya', 21),
    (6, '2.1', 'Kenali Ahli Keluarga', 22),
    (7, '2.2', 'Sayangi Ahli Keluarga', 24),
    (8, '3.0', 'Hubungan Saya dengan Warga Sekolah, Jiran dan Komuniti', 27),
    (9, '3.1', 'Kenali Sekolah', 30),
    (10, '3.2', 'Seronok Ke Sekolah', 30),
    (11, '3.3', 'Sayangi Kelasku', 31)
  ) as u(susun, kod, tajuk, ms);
  update public.curriculum_units c set parent_id = p.id
    from public.curriculum_units p
   where c.subject_id = v_subj and p.subject_id = v_subj and c.unit_type = 'Subbidang Pembelajaran'
     and p.official_code = split_part(c.official_code, '.', 1) || '.0';

  insert into public.curriculum_items (unit_id, document_id, item_type, official_code, official_text, page_ref, sort_order)
  select c.id, v_doc, i.jenis, i.kod, i.teks, i.ms::text, i.susun from (values
    (1, '1.1.1', 'Standard Pembelajaran', 'Menyatakan maklumat asas diri.', 18),
    (2, '1.1.2', 'Standard Pembelajaran', 'Bercerita tentang diri kepada rakan dengan sopan.', 18),
    (3, '1.2.1', 'Standard Pembelajaran', 'Menyatakan cara menjaga kebersihan dan kesihatan diri.', 18),
    (4, '1.2.2', 'Standard Pembelajaran', 'Menerangkan kepentingan menjaga kebersihan dan kesihatan diri.', 18),
    (5, '1.2.3', 'Standard Pembelajaran', 'Mempraktikkan amalan menjaga kebersihan dan kesihatan diri dalam kehidupan harian.', 18),
    (6, '1.3.1', 'Standard Pembelajaran', 'Menyenaraikan hak milik peribadi.', 19),
    (7, '1.3.2', 'Standard Pembelajaran', 'Menyatakan kepentingan menjaga hak milik peribadi.', 19),
    (8, '1.3.3', 'Standard Pembelajaran', 'Mempraktikkan cara menjaga barangan hak milik peribadi dengan selamat.', 19),
    (9, '2.1.1', 'Standard Pembelajaran', 'Menyatakan ahli keluarga.', 24),
    (10, '2.1.2', 'Standard Pembelajaran', 'Menunjukkan perlakuan yang berhemah dengan ahli keluarga.', 24),
    (11, '2.1.1', 'Standard Pembelajaran', 'Menyatakan cara menyayangi ahli keluarga.', 24),
    (12, '2.1.2', 'Standard Pembelajaran', 'Menunjukkan cara menyayangi ahli keluarga.', 24),
    (13, '3.1.1', 'Standard Pembelajaran', 'Menyatakan maklumat berkaitan warga dan persekitaran sekolah.', 30),
    (14, '3.1.2', 'Standard Pembelajaran', 'Mengenal pasti kemudahan dan persekitaran sekolah.', 30),
    (15, '3.1.3', 'Standard Pembelajaran', 'Meneroka persekitaran sekolah dengan respons yang positif.', 30),
    (16, '3.2.1', 'Standard Pembelajaran', 'Menerangkan kepentingan hadir ke sekolah.', 30),
    (17, '3.2.2', 'Standard Pembelajaran', 'Menunjukkan respons positif semasa di sekolah', 30),
    (18, '3.3.1', 'Standard Pembelajaran', 'Menyatakan peraturan di dalam kelas.', 31),
    (19, '3.3.2', 'Standard Pembelajaran', 'Menunjukkan sikap mematuhi peraturan di dalam kelas.', 31)
  ) as i(susun, kod, jenis, teks, ms)
  join public.curriculum_units c on c.subject_id = v_subj
   and c.official_code = case when i.susun in (11, 12) then '2.2' else split_part(i.kod, '.', 1) || '.' || split_part(i.kod, '.', 2) end;
  get diagnostics v_n = row_count;
  if v_n <> 19 then raise exception 'Bilangan standard tidak sepadan: %', v_n; end if;
end $$;
