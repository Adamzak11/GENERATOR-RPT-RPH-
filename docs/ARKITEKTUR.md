# Seni Bina — RPT & RPH Generator 2027

Dokumen ini menerangkan reka bentuk keseluruhan sistem. Ia dikemas kini pada akhir setiap fasa.

Dokumen berkaitan:
- [PANGKALAN-DATA.md](PANGKALAN-DATA.md) — rajah hubungan pangkalan data dan matriks akses
- [PELAN-PEMBANGUNAN.md](PELAN-PEMBANGUNAN.md) — pelan 10 fasa
- [AKAUN-DAN-KONFIGURASI.md](AKAUN-DAN-KONFIGURASI.md) — akaun dan tetapan yang perlu disediakan oleh pemilik

## 1. Skop V1

| Kategori | Tahap disokong |
|---|---|
| Kelas Perdana Sekolah Kebangsaan | **Tahun 1 sahaja** |
| Program Pendidikan Khas Integrasi (PPKI) di SK | Semua tahun persekolahan yang berkaitan, mengikut laluan kurikulum dalam dokumen rasmi KPM |

Modul:
- **A. Penjana RPT:** jana, edit, simpan, salin, padam (dengan pengesahan), dan eksport ke PDF, Word dan Excel.
- **B. Penjana RPH:** jana daripada RPT, edit, simpan, salin, cari dan tapis, dan eksport ke PDF dan Word. Templat berasingan disediakan untuk Kelas Perdana dan PPKI.

## 2. Prinsip yang tidak boleh dilanggar

1. **Ketepatan kurikulum.** Kandungan, kod dan standard rasmi hanya berasal daripada Dokumen Kurikulum (DK) atau surat siaran KPM/BPK yang dimuat naik dan **disahkan oleh manusia**. Sistem tidak pernah mereka atau meneka kandungan rasmi. Struktur DSKP lama juga **tidak** dianggap terpakai untuk KP2027.
2. **Subjek tanpa DK yang disahkan disekat.** Subjek begini dipaparkan dengan label *"Dokumen kurikulum belum disahkan — penjanaan rasmi belum tersedia."*
3. **Laluan PPKI dipilih oleh guru.** Pilihan dibuat daripada senarai laluan dalam dokumen rasmi, dan sistem tidak menentukannya secara automatik. Tiada data ketidakupayaan murid disimpan.
4. **Tiada AI** dalam apa jua bentuk: tiada AI API, tiada kandungan rekaan. Penjanaan RPT dan RPH adalah berasaskan peraturan, menggunakan data yang disahkan.
5. **Keselamatan dikuatkuasakan di pelayan.** Frontend hanya memaparkan; ia tidak dipercayai.

## 3. Teknologi

| Lapisan | Teknologi | Sebab |
|---|---|---|
| Frontend | HTML, CSS, JavaScript biasa (ES modules) | Tiada langkah build. Fail dalam `public/` dihantar terus. |
| Hosting | Netlify (muat naik ZIP manual) | Folder `public/` dizip dan diseret ke Netlify. |
| Pangkalan data | Supabase PostgreSQL | RLS pada setiap jadual. |
| Log masuk | Supabase Auth: Google OAuth + Magic Link | Tiada kata laluan. |
| Logik pelayan | Supabase Edge Functions | Satu-satunya tempat rahsia (kunci API BCL) digunakan. |
| Fail | Supabase Storage (baldi peribadi) | Menyimpan PDF dokumen kurikulum rasmi untuk rujukan admin. |
| Pembayaran | Borang BCL + webhook | Pembaharuan manual RM15 setahun. |

**Pustaka pihak ketiga** (diperlukan dalam fasa kemudian) disalin ke `public/vendor/`, bukan dimuat dari CDN. Ini kerana CSP hanya membenarkan skrip dari laman sendiri, dan kita tidak bergantung pada pelayan pihak lain.
- `@supabase/supabase-js` (Fasa 3) — klien rasmi Supabase.
- Pustaka eksport Word dan Excel (Fasa 8) — akan dipilih dan diterangkan sebelum digunakan. PDF dijana melalui cetakan pelayar dengan gaya cetak khas, supaya teks Bahasa Melayu tepat dan tiada pustaka tambahan diperlukan.

## 4. Struktur folder

```
.
├── public/                        ← INI yang dizip dan dimuat naik ke Netlify
│   ├── _headers                   Pengepala keselamatan (CSP, HSTS, dll.)
│   ├── index.html                 Laman utama awam
│   ├── 404.html
│   ├── log-masuk.html             (Fasa 3)
│   ├── auth/callback.html         (Fasa 3) penerima pautan Magic Link / Google
│   ├── app/                       (Fasa 3–8) aplikasi guru
│   │   ├── index.html             Dashboard
│   │   ├── rpt.html               RPT Saya
│   │   ├── rph.html               RPH Saya
│   │   ├── jana-rpt.html          Jana RPT
│   │   ├── jana-rph.html          Jana RPH
│   │   ├── langganan.html         Langganan Saya
│   │   └── profil.html            Profil Saya
│   ├── admin/                     (Fasa 9) papan pemuka admin berasingan
│   ├── css/
│   │   ├── main.css
│   │   └── print.css              (Fasa 8) gaya cetakan PDF
│   ├── js/
│   │   ├── config.js              URL + kunci AWAM Supabase (diisi pemilik)
│   │   ├── app.js
│   │   ├── core/                  Modul dikongsi (konfigurasi, sesi, API)
│   │   └── pages/                 Skrip setiap halaman
│   └── vendor/                    Pustaka pihak ketiga (disalin, bukan CDN)
├── supabase/
│   ├── config.jsonc               Tetapan Supabase setempat
│   ├── migrations/                (Fasa 2) skema SQL bernombor
│   ├── tests/                     (Fasa 2) ujian RLS & fungsi pangkalan data
│   └── functions/                 (Fasa 4) Edge Functions: create-checkout, bcl-webhook, ...
├── scripts/
│   ├── check-secrets.mjs          Pengimbas rahsia
│   └── dev-server.mjs             Pelayan setempat (pengepala sama seperti Netlify)
├── tests/                         Ujian automatik frontend & keselamatan
└── docs/                          Dokumentasi (Bahasa Melayu)
```

## 5. Aliran sistem

```mermaid
flowchart LR
    G[Guru<br/>pelayar] -- HTML/JS statik --> N[Netlify]
    G -- log masuk --> A[Supabase Auth<br/>Google / Magic Link]
    G -- baca/tulis data sendiri<br/>kunci awam + RLS --> DB[(Supabase<br/>PostgreSQL)]
    G -- naik taraf PRO --> EF1[Edge Function<br/>create-checkout]
    EF1 --> DB
    G -- bayar RM15 --> BCL[BCL<br/>borang bayaran]
    BCL -- webhook --> EF2[Edge Function<br/>bcl-webhook]
    EF2 -- semak semula transaksi --> BCLAPI[API BCL]
    EF2 -- lanjut PRO + log audit --> DB
    AD[Admin] -- muat naik DK --> ST[(Storage<br/>peribadi)]
    AD -- semak & terbit kurikulum --> DB
```

## 6. Model keselamatan

1. **RLS pada setiap jadual** dalam skema `public`. Ujian automatik akan gagal jika ada jadual tanpa RLS.
2. **Pemilikan** disemak dengan `owner_id = auth.uid()`. Pemilik jadual anak disemak dengan kunci asing komposit.
3. **`profiles.pro_expires_at`** tidak boleh diubah oleh pengguna. Ini dikuatkuasakan dengan dua lapisan: hak `UPDATE` peringkat lajur dibatalkan, dan sebuah trigger pertahanan. Hanya Edge Function (service role) atau fungsi `SECURITY DEFINER` yang tidak boleh dipanggil oleh pengguna dapat mengubahnya.
4. **Status PRO dan kuota disemak dalam pangkalan data** melalui trigger semasa dokumen dicipta, bukan dalam JavaScript.
5. **Fungsi `SECURITY DEFINER`** menetapkan `search_path = ''`, menggunakan nama jadual penuh, dan `EXECUTE` dibatalkan daripada `public`/`anon` kecuali yang perlu.
6. **Pengesahan input** di pelayan: kekangan `CHECK`, had panjang teks, nilai enum, dan pengesahan dalam Edge Functions.
7. **Tiada SQL dinamik** daripada input pengguna. Semua akses menggunakan PostgREST/RPC berparameter.
8. **Rahsia** disimpan hanya sebagai Supabase Edge Function secrets atau dalam papan pemuka Supabase. Rahsia tidak pernah berada dalam `public/`, Git atau chat. Pengimbas rahsia dan `config-guard.js` menolak kunci bukan awam.
9. **Peranan admin** disimpan dalam `admin_users` dan hanya boleh ditulis oleh `super_admin`. Semua tindakan admin direkod dalam `audit_logs`, yang hanya boleh ditambah dan tidak boleh diubah.
10. **Pengepala HTTP:** CSP ketat (`script-src 'self'`, tiada skrip inline), `frame-ancestors 'none'`, HSTS, `nosniff`.
11. **Ujian sempadan akses sebenar** menggunakan dua akaun guru dan satu admin. Kita tidak hanya bergantung pada fakta bahawa RLS dihidupkan.

## 7. Pembayaran BCL

> **Fakta disahkan daripada docs.bcl.my (dibaca Disember 2026):**
> - "BCL does not sign webhooks. There is no signature header or shared secret, so anyone who knows your URL can post to it."
> - Setiap acara dihantar **sekali sahaja** tanpa cubaan semula automatik. Sebarang respons 2xx dikira berjaya.
> - Dokumentasi mengesyorkan pengesahan melalui API BCL menggunakan nombor pesanan (`record_id`).

Oleh itu, isi webhook **tidak pernah** dijadikan bukti bayaran. Pelan Fasa 4:

1. Guru tekan "Naik taraf PRO". Edge Function `create-checkout` mencipta rekod `payments` berstatus `pending` dengan rujukan rawak, dan memulangkan pautan borang BCL dengan e-mel guru diisi awal.
2. Guru membayar di BCL. Halaman "terima kasih" **bukan** bukti bayaran.
3. BCL menghantar webhook ke `bcl-webhook`. URL webhook mengandungi token rawak panjang, tetapi ini hanya lapisan pertama.
4. `bcl-webhook` mengendalikan webhook seperti berikut:
   - Rekod acara disimpan dalam `webhook_events`. `dedupe_key` yang unik membuatkan acara berulang diabaikan.
   - Transaksi **disemak semula terus dengan API BCL** menggunakan kunci API rahsia.
   - Syarat disemak: dibayar (`is_paid`), status berjaya, mod `live`, `MYR`, jumlah RM15.00, borang PRO yang betul, dan e-mel pembayar sepadan dengan e-mel akaun guru serta rekod `pending`.
   - Jika semua lulus, satu transaksi pangkalan data dijalankan: `payments` ditanda `paid`, `subscriptions` dicipta (unik per bayaran), `pro_expires_at = GREATEST(pro_expires_at, paid_at) + 12 bulan`, dan `audit_logs` ditulis.
   - Jika tidak sepadan (contohnya e-mel berbeza), status ditetapkan `needs_review` dan admin menyemak secara manual. PRO **tidak** diaktifkan secara automatik.
5. Kerana BCL tidak mencuba semula, admin mempunyai butang "Semak semula bayaran" yang memanggil API BCL.

Perkara yang akan disahkan pada awal Fasa 4: format respons API BCL, cara mendapatkan kunci API, dan sama ada medan tersuai dipulangkan oleh API.

## 8. Antara muka

- Bahasa Melayu sepenuhnya. Teks besar, borang ringkas, dan mesra telefon serta desktop.
- Navigasi guru: Dashboard · RPT Saya · RPH Saya · Jana RPT · Jana RPH · Langganan Saya · Profil Saya.
- Admin menggunakan papan pemuka berasingan di `/admin/`.
- Aksesibiliti asas: label borang, fokus papan kekunci yang jelas, dan kontras warna mencukupi.
