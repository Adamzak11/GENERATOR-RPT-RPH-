-- Pembetulan: had ulangan regex PostgreSQL ialah 255, jadi corak {3,300} gagal semasa dijalankan
-- ("invalid repetition count"). Gantikan dengan semakan aksara + semakan panjang berasingan.
alter table public.curriculum_documents drop constraint if exists curriculum_documents_storage_path_check;
alter table public.curriculum_documents add constraint curriculum_documents_storage_path_check
  check (storage_path is null or (storage_path ~ '^[A-Za-z0-9/_.-]+$' and char_length(storage_path) between 3 and 300
                                  and storage_path !~ '\.\.' and left(storage_path, 1) <> '/'));
