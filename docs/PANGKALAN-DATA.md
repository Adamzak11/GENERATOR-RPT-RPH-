# Reka Bentuk Pangkalan Data — RPT & RPH Generator 2027

Status: **Dilaksanakan (Fasa 2).** Migrasi SQL ada dalam [`supabase/migrations/`](../supabase/migrations/), telah diuji
secara setempat (`npm test`) dan dipasang pada projek Supabase `rpt-rph-generator-2027`.
Penghalusan berbanding reka bentuk asal disenaraikan dalam bahagian **"Penghalusan Fasa 2"** di hujung dokumen ini.

## Cara membaca rajah

- Setiap kotak ialah satu **jadual**.
- `PK` ialah kunci utama (pengenal unik baris).
- `FK` ialah rujukan kepada jadual lain.
- `UK` ialah nilai yang mesti unik.
- Garisan `||--o{` bermaksud "satu kepada banyak" (contoh: seorang guru memiliki banyak RPT).

Rajah dipecahkan kepada 6 bahagian (A–F) supaya mudah dibaca. Versi gambar setiap rajah ada dalam folder [`rajah/`](rajah/).

---

## A. Pengguna, sekolah dan kelas

```mermaid
erDiagram
    auth_users ||--|| profiles : "akaun log masuk"
    profiles ||--o{ school_members : "ahli"
    schools ||--o{ school_members : "mempunyai"
    profiles ||--o{ teacher_classes : "mengajar"
    schools |o--o{ teacher_classes : "di sekolah"
    curriculum_pathways |o--o{ teacher_classes : "laluan dipilih guru"

    auth_users {
        uuid id PK "diurus oleh Supabase Auth"
    }
    profiles {
        uuid id PK "sama dengan auth_users.id"
        text email "salinan, baca sahaja"
        text full_name
        timestamptz pro_expires_at "HANYA fungsi pelayan boleh ubah"
        timestamptz created_at
        timestamptz updated_at
    }
    schools {
        uuid id PK
        text school_code UK "kod sekolah KPM"
        text name
        text state
        text district
        text status "menunggu / disahkan"
        uuid created_by FK
    }
    school_members {
        uuid id PK
        uuid school_id FK
        uuid user_id FK
        text status "menunggu / aktif / keluar"
    }
    teacher_classes {
        uuid id PK
        uuid owner_id FK
        uuid school_id FK "boleh kosong"
        text name "contoh: 1 Cemerlang"
        text education_category "perdana / ppki"
        smallint year_level
        uuid pathway_id FK "boleh kosong"
    }
```

Nota:
- Keahlian sekolah **tidak** memberi akses kepada dokumen guru lain dari sekolah yang sama.
- **Tiada data murid** disimpan, termasuk nama dan kategori ketidakupayaan. Ini melindungi privasi murid. Ia juga mematuhi syarat bahawa laluan kurikulum PPKI **tidak** ditentukan secara automatik berdasarkan kategori ketidakupayaan. Laluan dipilih oleh guru sendiri.

---

## B. Langganan dan pembayaran

```mermaid
erDiagram
    profiles ||--o{ payments : "membuat"
    subscription_plans ||--o{ payments : "untuk pelan"
    payments |o--o| subscriptions : "mengaktifkan"
    profiles ||--o{ subscriptions : "tempoh PRO"
    profiles ||--o{ usage_events : "penggunaan"
    webhook_events }o--o| payments : "berkaitan"

    subscription_plans {
        uuid id PK
        text code UK "free / pro"
        text name
        int price_sen "1500 = RM15.00"
        int duration_months "12"
        int rpt_quota "kosong = tiada had"
        int rph_quota "kosong = tiada had"
        int fair_use_daily_limit
        int bcl_form_id
        bool is_active
    }
    payments {
        uuid id PK
        uuid user_id FK
        uuid plan_id FK
        text reference UK "token rawak sistem"
        text status "pending / paid / failed / needs_review"
        int amount_sen
        text bcl_order_number UK
        text bcl_transaction_id UK
        text payer_email
        timestamptz paid_at "masa bayaran disahkan BCL"
        timestamptz verified_at
    }
    subscriptions {
        uuid id PK
        uuid user_id FK
        uuid payment_id FK,UK "satu transaksi = satu lanjutan SAHAJA"
        uuid plan_id FK
        timestamptz period_start
        timestamptz period_end
        text source "payment / admin_grant"
        uuid granted_by FK "jika admin"
    }
    webhook_events {
        uuid id PK
        text provider "bcl"
        text event_type
        text external_id "record_id BCL"
        text dedupe_key UK "event + record_id"
        jsonb payload
        text outcome "processed / duplicate / rejected / error"
        timestamptz received_at
        timestamptz processed_at
    }
    usage_events {
        bigint id PK
        uuid user_id FK
        text kind "rpt_created / rph_created / export"
        uuid document_id
        timestamptz created_at
    }
```

Peraturan langganan (dikuatkuasakan dalam pangkalan data):

1. **Status PRO** = `profiles.pro_expires_at > now()`. Bila tarikh tamat berlalu, akaun kembali ke PERCUMA secara automatik. Tiada tugas berjadual diperlukan.
2. **Pembaharuan:**
   - Jika PRO masih aktif, tempoh dilanjutkan dari **tarikh tamat sedia ada**.
   - Jika sudah tamat, tempoh dilanjutkan dari **tarikh bayaran berjaya**.
   - Formula: `GREATEST(pro_expires_at, paid_at) + 12 bulan`.
3. **Idempotensi:** `subscriptions.payment_id` adalah unik, jadi satu transaksi hanya boleh melanjutkan langganan **sekali**. `webhook_events.dedupe_key` pula menghalang webhook yang sama diproses dua kali.
4. **Kuota** dikira daripada `usage_events`, bukan bilangan dokumen semasa. Ini menghalang guru memadam dan mencipta semula dokumen untuk memintas kuota.
5. Hanya fungsi pelayan yang dipercayai boleh menulis kepada `payments`, `subscriptions`, `webhook_events` dan `profiles.pro_expires_at`.

---

## C. Kurikulum rasmi

```mermaid
erDiagram
    curriculum_sources ||--o{ curriculum_documents : "mengandungi"
    curriculum_documents ||--o{ curriculum_pathways : "asas rasmi"
    curriculum_pathways |o--o{ subjects : "laluan"
    curriculum_documents |o--o{ subjects : "dokumen induk"
    subjects ||--o{ curriculum_units : "struktur"
    curriculum_units |o--o{ curriculum_units : "sub-unit"
    curriculum_units ||--o{ curriculum_items : "mengandungi"
    curriculum_documents ||--o{ curriculum_items : "sumber"
    curriculum_items |o--o| curriculum_items : "versi baharu menggantikan"
    curriculum_reviews }o--|| admin_users : "disemak oleh"

    curriculum_sources {
        uuid id PK
        text name "contoh: Kurikulum Persekolahan 2027"
        text issuing_body "contoh: BPK, KPM"
        text reference_no
        text official_url
    }
    curriculum_documents {
        uuid id PK
        uuid source_id FK
        text title
        text document_type "dokumen_kurikulum / surat_siaran / takwim / garis_panduan"
        text education_category "perdana / ppki"
        uuid pathway_id FK
        uuid subject_id FK
        smallint_array year_levels
        text version_label
        date issued_date
        text official_url
        text storage_path "fail PDF dalam Storage peribadi"
        text file_sha256 UK "cap jari fail"
        text status "diterima / sedang_disemak / disahkan / ditarik_balik"
        uuid verified_by FK
        timestamptz verified_at
    }
    curriculum_pathways {
        uuid id PK
        text education_category "perdana / ppki"
        text name "nama mengikut dokumen rasmi SAHAJA"
        uuid source_document_id FK
        text status "draf / disahkan"
    }
    subjects {
        uuid id PK
        text education_category
        uuid pathway_id FK
        smallint year_level
        text name
        text official_code "kosong jika tiada dalam dokumen"
        uuid governing_document_id FK
        text status "belum_disahkan / disahkan / ditarik"
    }
    curriculum_units {
        uuid id PK
        uuid subject_id FK
        uuid document_id FK
        uuid parent_id FK
        text unit_type "istilah seperti dalam DK"
        text official_code
        text title
        text page_ref "halaman dalam DK"
        int sort_order
        text status "draf / disemak / diterbitkan / ditarik"
    }
    curriculum_items {
        uuid id PK
        uuid unit_id FK
        uuid document_id FK
        text item_type "istilah seperti dalam DK"
        text official_code
        text official_text "teks tepat daripada DK"
        text page_ref
        int version
        uuid supersedes_id FK
        text status "draf / disemak / diterbitkan / ditarik"
        uuid created_by FK
    }
    curriculum_reviews {
        uuid id PK
        text target_type "document / unit / item / pathway / subject"
        uuid target_id
        uuid reviewer_id FK
        text decision "lulus / tolak / minta_pembetulan"
        text notes
        timestamptz created_at
    }
```

Peraturan ketepatan kurikulum (dikuatkuasakan dalam pangkalan data):

1. Guru hanya nampak kandungan berstatus `diterbitkan` yang dokumennya berstatus `disahkan`.
2. Penerbitan hanya melalui fungsi `publish_curriculum_*` yang memerlukan rekod semakan `lulus`. Dicadangkan juga penyemak mestilah **orang berbeza** daripada pemasuk data. Ini boleh dihidupkan atau dimatikan dalam `system_settings`.
3. Kandungan yang telah diterbitkan **tidak diedit terus**. Pembetulan mencipta versi baharu (`supersedes_id`), jadi sejarah sentiasa kekal.
4. **Penjanaan RPT rasmi disekat** bagi subjek berstatus `belum_disahkan`. Subjek ini dipaparkan dengan label: *"Dokumen kurikulum belum disahkan — penjanaan rasmi belum tersedia."*
5. Kod rasmi (`official_code`) boleh dibiarkan kosong dan **tidak pernah dijana** oleh sistem.
6. Data Kelas Perdana dan PPKI diasingkan melalui `education_category` dan `pathway_id`.

---

## D. Kalendar akademik

```mermaid
erDiagram
    curriculum_documents |o--o{ academic_calendars : "takwim rasmi"
    academic_calendars ||--o{ calendar_weeks : "minggu"
    academic_calendars ||--o{ calendar_events : "cuti / acara rasmi"
    profiles ||--o{ teacher_calendar_events : "acara sekolah sendiri"

    academic_calendars {
        uuid id PK
        smallint academic_year
        text state_group "kumpulan negeri mengikut takwim rasmi"
        text name
        uuid source_document_id FK
        text status "draf / diterbitkan"
    }
    calendar_weeks {
        uuid id PK
        uuid calendar_id FK
        smallint week_no "UK bersama calendar_id"
        date start_date
        date end_date
        bool is_school_week
        text label
    }
    calendar_events {
        uuid id PK
        uuid calendar_id FK
        text event_type "cuti_umum / cuti_penggal / peperiksaan / lain"
        text name
        date start_date
        date end_date
    }
    teacher_calendar_events {
        uuid id PK
        uuid owner_id FK
        uuid rpt_id FK "boleh kosong"
        text name "contoh: Hari Sukan Sekolah"
        date start_date
        date end_date
        bool affects_teaching
    }
```

Takwim rasmi juga mesti diambil daripada dokumen rasmi KPM yang dimuat naik oleh admin. Takwim **tidak** akan direka.

---

## E. RPT dan RPH (dokumen guru)

```mermaid
erDiagram
    profiles ||--o{ rpt_documents : "memiliki"
    subjects ||--o{ rpt_documents : "subjek"
    academic_calendars ||--o{ rpt_documents : "kalendar"
    teacher_classes |o--o{ rpt_documents : "kelas"
    rpt_documents ||--o{ rpt_weekly_plans : "minggu"
    rpt_weekly_plans ||--o{ rpt_week_items : "kandungan rasmi"
    curriculum_items ||--o{ rpt_week_items : "dirujuk"

    profiles ||--o{ rph_documents : "memiliki"
    rpt_documents |o--o{ rph_documents : "dipautkan"
    rpt_weekly_plans |o--o{ rph_documents : "minggu"
    rph_documents ||--o{ rph_curriculum_links : "kandungan rasmi"
    curriculum_items ||--o{ rph_curriculum_links : "dirujuk"
    rph_documents ||--o{ rph_activities : "aktiviti guru"
    rph_documents ||--o{ rph_materials : "bahan guru"
    rph_documents ||--o| rph_reflections : "refleksi guru"

    rpt_documents {
        uuid id PK
        uuid owner_id FK
        text title
        smallint academic_year
        text education_category
        smallint year_level
        uuid pathway_id FK
        uuid subject_id FK
        uuid class_id FK
        uuid calendar_id FK
        uuid curriculum_document_id FK "versi DK yang digunakan"
        text status "draf / muktamad"
    }
    rpt_weekly_plans {
        uuid id PK
        uuid rpt_id FK
        uuid owner_id FK
        smallint week_no
        date start_date
        date end_date
        text week_type "persekolahan / cuti / peperiksaan / acara"
        uuid curriculum_unit_id FK
        text teacher_notes "teks guru"
    }
    rpt_week_items {
        uuid id PK
        uuid weekly_plan_id FK
        uuid owner_id FK
        uuid curriculum_item_id FK
        text snapshot_code "salinan kod rasmi"
        text snapshot_text "salinan teks rasmi"
        int snapshot_version
    }
    rph_documents {
        uuid id PK
        uuid owner_id FK
        uuid rpt_id FK
        uuid rpt_weekly_plan_id FK
        uuid class_id FK
        uuid subject_id FK
        date lesson_date
        time start_time
        time end_time
        text template_type "perdana / ppki"
        text objectives "teks guru"
        text success_criteria "teks guru"
        text status
    }
    rph_curriculum_links {
        uuid id PK
        uuid rph_id FK
        uuid owner_id FK
        uuid curriculum_item_id FK
        text snapshot_code
        text snapshot_text
    }
    rph_activities {
        uuid id PK
        uuid rph_id FK
        uuid owner_id FK
        text stage "permulaan / perkembangan / penutup"
        text description
        smallint duration_minutes
        int sort_order
    }
    rph_materials {
        uuid id PK
        uuid rph_id FK
        uuid owner_id FK
        text description
        int sort_order
    }
    rph_reflections {
        uuid id PK
        uuid rph_id FK,UK
        uuid owner_id FK
        smallint pupils_achieved "bilangan sahaja"
        smallint pupils_total
        text notes
        text follow_up
    }
```

Prinsip penting:

- **Kandungan rasmi dan teks guru diasingkan.** Kandungan rasmi berada dalam `rpt_week_items` dan `rph_curriculum_links`, yang merujuk sumber dan menyimpan salinan teks. Teks guru pula berada dalam `teacher_notes`, `objectives`, `rph_activities`, `rph_materials` dan `rph_reflections`.
- **Salinan (snapshot):** teks rasmi disalin semasa dijana, jadi dokumen guru kekal stabil. Jika kandungan rasmi dibetulkan kemudian, sistem boleh memaklumkan guru bahawa versi baharu tersedia.
- `owner_id` disimpan pada setiap jadual anak. Kunci asing komposit `(parent_id, owner_id)` memastikan pemilik anak **sama** dengan pemilik induk, dan ini disemak oleh pangkalan data sendiri.
- **Penghalusan daripada senarai cadangan:** jadual `rpt_subjects` digugurkan kerana satu RPT dicadangkan untuk satu subjek sahaja. Ini lebih ringkas dan sepadan dengan amalan biasa. Jika perlu, ia boleh ditambah semula. Jadual `rpt_week_items`, `rph_curriculum_links`, `teacher_classes`, `usage_events`, `teacher_calendar_events`, `academic_calendars`, `calendar_weeks` dan `calendar_events` pula **ditambah** untuk menyokong keperluan kalendar, kelas, kuota dan pengasingan kandungan rasmi.

---

## F. Pentadbiran

```mermaid
erDiagram
    profiles ||--o| admin_users : "peranan admin"
    profiles |o--o{ audit_logs : "pelaku"
    admin_users ||--o{ system_settings : "dikemas kini oleh"

    admin_users {
        uuid user_id PK "FK profiles"
        text role "super_admin / curriculum_admin / support"
        uuid granted_by FK
        timestamptz granted_at
    }
    audit_logs {
        bigint id PK
        uuid actor_id FK "kosong = sistem"
        text action
        text target_table
        text target_id
        jsonb details
        timestamptz created_at
    }
    system_settings {
        text key PK
        jsonb value
        text description
        uuid updated_by FK
        timestamptz updated_at
    }
```

---

## Matriks akses (RLS)

| Jadual | Guru (pemilik) | Guru lain | Admin | Fungsi pelayan |
|---|---|---|---|---|
| `profiles` | Baca sendiri; ubah `full_name` sahaja | ✖ | Baca semua | Ubah `pro_expires_at` |
| `schools` | Baca yang disahkan; cadang baharu | Baca yang disahkan | Urus | — |
| `school_members` | Baca/mohon keahlian sendiri | ✖ | Urus | — |
| `teacher_classes` | Penuh (sendiri) | ✖ | ✖ (privasi guru) | — |
| `subscription_plans` | Baca pelan aktif | Baca | Urus | — |
| `payments` | Baca sendiri | ✖ | Baca; semakan manual | Cipta/kemas kini |
| `subscriptions` | Baca sendiri | ✖ | Baca; beri PRO manual (diaudit) | Cipta |
| `webhook_events` | ✖ | ✖ | Baca | Cipta/kemas kini |
| `usage_events` | Baca sendiri | ✖ | Baca | Cipta (trigger) |
| Jadual kurikulum | Baca yang **diterbitkan** sahaja | Sama | Urus (mengikut peranan) | — |
| Kalendar rasmi | Baca yang diterbitkan | Sama | Urus | — |
| `teacher_calendar_events` | Penuh (sendiri) | ✖ | ✖ | — |
| RPT / RPH dan semua jadual anak | Penuh (sendiri) | **✖** | ✖ secara lalai (privasi guru) | — |
| `admin_users` | Baca peranan sendiri | ✖ | `super_admin` sahaja | — |
| `audit_logs` | ✖ | ✖ | Baca sahaja (tiada ubah/padam) | Tambah sahaja |
| `system_settings` | Baca tetapan awam | Sama | `super_admin` | — |

**Storage:** baldi `curriculum-sources` adalah **peribadi**. Hanya `curriculum_admin` dan `super_admin` boleh muat naik dan membaca fail. Eksport PDF, Word dan Excel dijana dalam pelayar guru, jadi tiada fail dokumen guru disimpan di pelayan.

**Ujian akses (Fasa 2 dan 10):** ujian automatik akan mencipta dua akaun guru (A dan B) serta satu admin. Ujian ini mengesahkan bahawa guru B **tidak boleh** membaca, mengubah atau memadam dokumen guru A, dan guru tidak boleh mengubah `pro_expires_at` sendiri. Ujian juga akan gagal jika ada jadual tanpa RLS.

---

## Penghalusan Fasa 2

Perubahan berikut dibuat semasa migrasi sebenar ditulis dan diuji:

1. **`curriculum_documents` tiada `pathway_id`/`subject_id`.** Satu dokumen boleh merangkumi beberapa subjek
   atau tahun. Pautan dibuat dari arah sebaliknya: `subjects.governing_document_id`,
   `curriculum_pathways.source_document_id` dan `curriculum_units.document_id`.
2. **Lajur baharu:**
   - `profiles.is_suspended`: akaun yang digantung boleh membaca tetapi tidak boleh menulis.
   - `rph_documents.adaptations`: ruang adaptasi untuk templat PPKI.
   - `rpt_weekly_plans.week_label`: nama cuti/peperiksaan/acara bagi minggu itu.
   - `snapshot_type` dan `snapshot_page_ref` dalam `rpt_week_items` dan `rph_curriculum_links`.
3. **Fungsi pangkalan data (RPC) yang boleh dipanggil oleh aplikasi:**

| Fungsi | Siapa | Kegunaan |
|---|---|---|
| `my_subscription()` | Guru | Status pelan, tarikh tamat, kuota yang tinggal |
| `subject_generation_ready(subjek)` | Guru | Adakah subjek sedia untuk penjanaan rasmi |
| `generate_rpt(...)` | Guru | Jana RPT daripada kurikulum diterbitkan + kalendar |
| `generate_rph(...)` | Guru | Jana RPH daripada satu minggu RPT |
| `duplicate_rpt(...)`, `duplicate_rph(...)` | Guru | Salin dokumen (dikira dalam kuota) |
| `admin_dashboard_stats()` | Semua admin | Angka ringkasan |
| `admin_list_teachers(...)` | Semua admin | Senarai guru (tanpa kandungan dokumen) |
| `admin_grant_pro(...)` | `super_admin` | Beri PRO manual (sebab wajib, diaudit) |
| `admin_set_suspended(...)` | `super_admin`, `support` | Gantung / aktifkan akaun |
| `admin_resolve_payment(...)` | `super_admin` | Lulus/tolak bayaran yang perlu disemak |
| `admin_set_role(...)` | `super_admin` | Tukar peranan admin |
| `process_verified_payment(...)` | **Pelayan sahaja** (`service_role`) | Aktifkan/lanjutkan PRO selepas BCL disahkan |

4. **Amaran Supabase "SECURITY DEFINER function executable"** untuk 8 fungsi di atas adalah **disengajakan**.
   Setiap fungsi admin memanggil `private.require_admin(...)` dahulu, dan perkara ini diuji dalam
   `supabase/tests/05-admin.test.sql` (guru biasa ditolak). `my_subscription` hanya memulangkan data
   pengguna itu sendiri. `subject_generation_ready` hanya memulangkan ya/tidak.
5. **Super admin pertama** dicipta secara automatik apabila e-mel dalam tetapan `bootstrap_admin_email`
   log masuk buat kali pertama. Ini hanya berlaku jika belum ada `super_admin`.

### Cara ujian pangkalan data dijalankan

`npm test` memulakan PostgreSQL setempat, memasang `supabase/tests/supabase-stub.sql` (tiruan minimum
skema `auth` dan `storage` Supabase), menjalankan semua migrasi, kemudian menjalankan setiap fail
`supabase/tests/*.test.sql`. Ujian log masuk sebagai guru A, guru B, admin, `anon` dan `service_role`,
dan menyemak sempadan akses sebenar.

### Migrasi tambahan selepas Fasa 2

| Fail | Tujuan |
|---|---|
| `20261221000006_bcl.sql` | `apply_bcl_payment` (pengesahan BCL, idempotensi melalui nombor pesanan / ID transaksi unik), `admin_resolve_payment`, dan token webhook rawak dalam `system_settings` |
| `20261221000007_pembetulan_storage_path.sql` | Membetulkan kekangan `curriculum_documents.storage_path`. Regex lama `{3,300}` melebihi had ulangan PostgreSQL (255) dan menyebabkan semua muat naik DK gagal. Pepijat ini ditemui oleh ujian E2E. |
| `20261221000008_agihan_minggu.sql` | `generate_rpt`: jika standard kurang daripada minggu mengajar, standard bersambung ke minggu berikutnya supaya tiada minggu mengajar tanpa kandungan |
| `20261221000009_agihan_selari.sql` | Lajur `subjects.agihan`: `berturutan` (lalai) atau `selari`. Bagi `selari` (subjek bahasa), setiap kemahiran diagihkan ke semua minggu serentak supaya setiap minggu meliputi mendengar, bertutur, membaca dan menulis |
| `20261221000010_jenis_item.sql` | Had `curriculum_items.item_type` dilebarkan kepada 120 aksara supaya nama komponen DSKP boleh disimpan, contohnya "Standard Pembelajaran: Matematik" dalam Asas 3M |

### Data rasmi (`supabase/data/`)

Semua fail memasukkan data sebagai **draf** dan selamat dijalankan semula. Guru hanya nampak data selepas admin menyemak dan menerbitkannya.

| Fail | Kandungan | Ujian |
|---|---|---|
| `takwim-2027.sql` | Kalendar Akademik 2027 Kumpulan A dan B | `08-takwim-2027.test.sql` |
| `dk-matematik-tahun-1.sql` | DK Matematik Tahun 1 (ISBN 978-967-420-801-1): 7 Tajuk, 12 Subtajuk, 30 Standard Pembelajaran | `09-dk-matematik.test.sql` |
| `dk-bahasa-melayu-sk-tahun-1.sql` | DK Bahasa Melayu SK Tahun 1 (ISBN 978-967-420-797-7): 4 Kemahiran, 9 Subkemahiran, 26 standard; agihan selari | `10-dk-tahun-1.test.sql` |
| `dk-bahasa-inggeris-sk-tahun-1.sql` | DK Bahasa Inggeris SK Tahun 1 (ISBN 978-967-420-799-1): 4 Skill, 13 Subskill, 24 standard; agihan selari. 2.3.1, 4.3.1 dan 4.3.2 tiada standard Tahun 1 dalam DK | `10-dk-tahun-1.test.sql` |
| `dk-alam-dan-manusia-tahun-1.sql` | DK Alam dan Manusia: Pembelajaran Bersepadu Tahun 1 (ISBN 978-967-420-806-6): 6 Tema, 8 Tajuk, 83 standard | `10-dk-tahun-1.test.sql` |
| `dk-pendidikan-jasmani-tahun-1.sql` | DK Pendidikan Jasmani Tahun 1 (ISBN 978-967-420-807-3): 4 Bidang, 7 Subbidang, 167 standard (P49, K61, A57) disusun berselang-seli; Pendidikan Luar dan Akuatik Asas ditanda "pilihan sekolah" | `10-dk-tahun-1.test.sql` |
| `dk-bahasa-inggeris-pendidikan-khas-tahun-1.sql` | DK Bahasa Inggeris (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-816-5): 4 Skill, 9 Subskill, 21 standard; kategori PPKI tanpa laluan khusus; agihan selari | `10-dk-tahun-1.test.sql` |
| `dk-pendidikan-moral-tahun-1.sql` | DK Pendidikan Moral Tahun 1 (ISBN 978-967-420-803-5): 5 Bidang, 19 Tajuk, 57 standard. **Fail diambil daripada salinan di gurubesar.my (bertarikh 17 Nov 2026), bukan terus dari BPK**; semak semula jika BPK mengeluarkan versi baharu | `10-dk-tahun-1.test.sql` |
| `dk-pendidikan-islam-tahun-1.sql` | DK Pendidikan Islam Tahun 1 (ISBN 978-967-420-802-8): 7 Bidang, 9 Subbidang, 24 standard **dalam tulisan Jawi asal**. Ralat pengekodan PDF (lam-alif dan kalimah Allah terbalik) dibetulkan mengikut imej halaman | `10-dk-tahun-1.test.sql`, `tests/jawi.test.mjs` |
| `dk-pendidikan-islam-pendidikan-khas-tahun-1.sql` | DK Pendidikan Islam (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-821-9): 6 Bidang, 8 Subbidang, 31 standard | `10-dk-tahun-1.test.sql` |
| `dk-bahasa-melayu-pendidikan-khas-tahun-1.sql` | DK Bahasa Melayu (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-815-8): 4 Kemahiran, 4 Subkemahiran, 14 standard; agihan selari | `10-dk-tahun-1.test.sql` |
| `dk-matematik-pendidikan-khas-tahun-1.sql` | DK Matematik (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-819-6): 4 Tajuk, 8 Subtajuk, 20 standard | `10-dk-tahun-1.test.sql` |
| `dk-alam-dan-manusia-pendidikan-khas-tahun-1.sql` | DK Alam dan Manusia (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-823-3): 6 Tema, 8 Tajuk, 65 standard | `10-dk-tahun-1.test.sql` |
| `dk-pendidikan-jasmani-pendidikan-khas-tahun-1.sql` | DK Pendidikan Jasmani (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-824-0): 4 Bidang, 7 Subbidang, 107 standard; 8 ditanda "pilihan sekolah" | `10-dk-tahun-1.test.sql` |
| `dk-pendidikan-moral-pendidikan-khas-tahun-1.sql` | DK Pendidikan Moral (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-822-6): 3 Bidang, 8 Subbidang, 19 standard. PDF ialah imej tanpa teks, jadi ditaip semula. Subbidang 2.2 (ms. 24) mencetak kod 2.1.1 dan 2.1.2 sekali lagi; dikekalkan seperti dicetak | `10-dk-tahun-1.test.sql` |
| `dk-pengurusan-kehidupan-pendidikan-khas-tahun-1.sql` | DK Pengurusan Kehidupan (Pendidikan Khas) Tahun 1 (ISBN 978-967-420-827-1): 5 Bidang, 10 Subbidang, 45 standard | `10-dk-tahun-1.test.sql` |
| `dskp-ppki-tahun-2.sql` | DSKP KSSR (Semakan 2017) Pendidikan Khas (Masalah Pembelajaran) Tahun 2, Terbitan 2016: 6 subjek, 181 unit, 294 standard | `11-dskp-ppki-tahun-2-6.test.sql` |
| `dskp-ppki-tahun-3.sql` | DSKP KSSR (Semakan 2017) Pendidikan Khas (Masalah Pembelajaran) Tahun 3, Terbitan 2017: 6 subjek, 188 unit, 328 standard | `11-dskp-ppki-tahun-2-6.test.sql` |
| `dskp-ppki-tahun-4.sql` | DSKP KSSR (Semakan 2017) Pendidikan Khas (Masalah Pembelajaran) Tahun 4, Terbitan 2018: 12 subjek, 332 unit, 589 standard | `11-dskp-ppki-tahun-2-6.test.sql` |
| `dskp-ppki-tahun-5.sql` | DSKP KSSR (Semakan 2017) Pendidikan Khas (Masalah Pembelajaran) Tahun 5, Terbitan 2019: 12 subjek, 334 unit, 697 standard | `11-dskp-ppki-tahun-2-6.test.sql` |
| `dskp-ppki-tahun-6.sql` | DSKP KSSR (Semakan 2017) Pendidikan Khas (Masalah Pembelajaran) Tahun 6, Terbitan 2021: 12 subjek, 331 unit, 683 standard | `11-dskp-ppki-tahun-2-6.test.sql` |
| `dk-pendidikan-asas-individu-ketidakupayaan-penglihatan-tahun-1.sql` | DK Pendidikan Asas Individu Ketidakupayaan Penglihatan Tahun 1 (ISBN 978-967-420-826-4): 6 Bidang, 12 Subbidang, 52 standard. Wajib bagi MBPK ketidakupayaan penglihatan (ms. 11); guru memilihnya sendiri | `10-dk-tahun-1.test.sql` |

**Status pada projek sebenar (25 Dis 2026):** takwim 2027 dan keenam belas DK di atas (7 Kelas Perdana, 9 PPKI) sudah **diterbitkan**, dengan rekod semakan
"Disemak oleh Claude atas arahan pemilik". Ujian sebagai guru (dibatalkan selepas itu): setiap subjek menghasilkan RPT Kumpulan A dan B
dengan 42 minggu mengajar berisi, semua standard diliputi, dan RPH minggu 1 dipautkan.

**DSKP PPKI Tahun 2 hingga 6 (25 Dis 2026):** kesemua 48 subjek (2,591 standard) juga sudah **diterbitkan**. KP2027 hanya bermula dengan Tahun 1 pada 2027, jadi tahun-tahun ini masih menggunakan KSSR (Semakan 2017). Tahun 2 dijadualkan bertukar pada 2028.

- **Asal PDF:** salinan DSKP KPM dalam folder kurikulum awam PPKI SK Salak, kerana portal BPK tidak dapat dicapai. Tiga fail disahkan sama tepat (SHA-256) dengan sumber bebas lain. Pautan setiap fail ada dalam `curriculum_documents.official_url`.
- **Semakan:** setiap standard dibandingkan dengan dua pembaca PDF; kira-kira 145 halaman dibandingkan dengan imej, termasuk sampel rawak dua halaman setiap dokumen.
- **Silap cetak KPM** (kod berulang atau tidak sepadan) dikekalkan dan dicatat dalam `curriculum_documents.notes`. Standard dipautkan mengikut kedudukannya pada halaman, bukan mengikut nombor kod.
- **Ujian langsung:** 48 subjek x 2 kalendar dijana sebagai guru palsu dan dibatalkan. Semua 42 minggu mengajar berisi, semua standard diliputi, dan RPH terpaut.

**Belum ada:** Bahasa Arab, dan set DK Kefungsian Sederhana dan Kefungsian Rendah
(DK KP2027 setakat ini hanya dijumpai untuk Tahun 1). Portal BPK menolak sambungan dari pelayan pembangunan.

### Pengesahan pada projek sebenar (25 Dis 2026)
- Cap jari skema jauh sama dengan setempat (polisi, lajur, trigger, grant).
- Sebagai pengguna palsu bukan admin: semua 6 fungsi admin **ditolak**, `UPDATE profiles.pro_expires_at` **ditolak**,
  dan `system_settings` hanya memaparkan 1 tetapan awam. Rahsia, bayaran, webhook dan audit memulangkan 0 baris.
- Supabase Security Advisor: tiada ERROR. Hanya 8 amaran yang disengajakan (lihat perkara 4 di atas).
