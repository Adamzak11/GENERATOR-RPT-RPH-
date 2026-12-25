-- DSKP berbilang komponen (cth. Asas 3M: Bahasa Melayu, Bahasa Inggeris, Matematik) mengulang kod yang sama dalam
-- setiap komponen. Nama komponen disimpan dalam jenis item ("Standard Pembelajaran: Matematik"), jadi hadnya dilebarkan.
alter table public.curriculum_items drop constraint curriculum_items_item_type_check;
alter table public.curriculum_items add constraint curriculum_items_item_type_check check (char_length(item_type) between 2 and 120);
