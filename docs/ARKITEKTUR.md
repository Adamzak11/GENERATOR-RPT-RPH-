# Seni Bina RPT Generator 2027

Dokumen ini menerangkan reka bentuk keseluruhan sistem. Ia dikemas kini pada akhir setiap fasa.

## 1. Skop

- **Sasaran:** Tahun 1 Sekolah Kebangsaan (SK) dan Program Pendidikan Khas Integrasi (PPKI) di SK.
- **Tujuan:** Membantu guru menjana dan mengurus RPT berdasarkan **dokumen kurikulum rasmi yang telah disahkan**.
- **Prinsip utama:** Sistem **tidak mereka** kandungan kurikulum, kod standard atau standard pembelajaran. Semua data kurikulum mesti berasal daripada dokumen rasmi yang dimuat naik/disemak oleh admin, dengan rujukan sumber (tajuk dokumen, tahun, halaman).
- **Tiada AI API.** Penjanaan RPT adalah berasaskan peraturan (rule-based) daripada data yang disahkan.

## 2. Teknologi

| Lapisan | Teknologi | Catatan |
|---|---|---|
| Frontend | HTML/CSS/JavaScript statik | Tiada framework. Tiada skrip/gaya inline (CSP ketat). |
| Hosting | Netlify | Folder `public/` diterbitkan. Build hanya menjana `config.js` dan mengimbas rahsia. |
| Pangkalan data | Supabase PostgreSQL | RLS pada **setiap** jadual yang terdedah. |
| Pengesahan | Supabase Auth | **Google OAuth** dan **Magic Link** sahaja. Tiada log masuk kata laluan. |
| Logik pelayan | Supabase Edge Functions (Deno) | Satu-satunya tempat rahsia (kunci service role, kunci API BCL) digunakan. |
| Pembayaran | BCL (bcl.my) payment form + webhook | Pembaharuan manual tahunan RM15. Tiada caj berulang automatik. |

## 3. Struktur folder

```
.
├── public/                  # Laman web statik (diterbitkan oleh Netlify)
│   ├── _headers             # Pengepala keselamatan (CSP, HSTS, dll.)
│   ├── index.html, 404.html
│   ├── css/main.css
│   └── js/
│       ├── app.js
│       └── config.js        # DIJANA semasa build (tidak di-commit)
├── scripts/
│   ├── build-config.mjs     # Jana config.js; TOLAK kunci service_role/secret
│   ├── check-secrets.mjs    # Imbas rahsia; build gagal jika dijumpai
│   └── dev-server.mjs       # Pelayan setempat dengan pengepala sama seperti Netlify
├── supabase/
│   ├── config.jsonc         # Konfigurasi Supabase setempat
│   ├── migrations/          # Skema pangkalan data (Fasa 2)
│   └── functions/           # Edge Functions (Fasa 4 dan seterusnya)
├── tests/                   # Ujian automatik (node --test)
└── docs/                    # Dokumentasi
```

## 4. Model keselamatan

1. **RLS di mana-mana.** Setiap jadual dalam skema `public` mempunyai RLS diaktifkan. Ujian automatik (Fasa 2) akan gagal jika ada jadual tanpa RLS.
2. **Pemilikan.** Data guru mempunyai lajur `owner_id` dengan nilai lalai `auth.uid()`, dan polisi RLS `owner_id = auth.uid()` untuk SELECT/INSERT/UPDATE/DELETE.
3. **Status langganan tidak dipercayai dari frontend.**
   - `profiles.pro_expires_at` hanya boleh dikemas kini oleh fungsi pelayan yang dipercayai (Edge Function dengan service role, atau fungsi `SECURITY DEFINER` yang `EXECUTE`-nya dibatalkan daripada `anon`/`authenticated`).
   - Pengguna tidak boleh mengemas kini lajur tersebut (hak `UPDATE` peringkat lajur dibatalkan + trigger pertahanan).
   - Semakan PRO/had dokumen dibuat dalam pangkalan data (contoh: trigger `BEFORE INSERT` pada jadual dokumen), bukan dalam JavaScript pelayar.
4. **Fungsi pangkalan data selamat.** Semua fungsi `SECURITY DEFINER` menetapkan `search_path = ''` dan menggunakan nama penuh (`public.jadual`).
5. **Pengesahan input di pelayan.** Kekangan `CHECK`, panjang maksimum teks, enum, dan pengesahan dalam Edge Functions. Frontend hanya membantu pengguna.
6. **Rahsia.** Kunci service role dan kunci API BCL hanya disimpan sebagai *Supabase Edge Function secrets*. Tidak pernah dalam `public/`, Netlify, atau Git. Skrip build menolak kunci bukan `anon`.
7. **Log audit.** Jadual `audit_logs` hanya boleh ditambah (append-only) melalui fungsi pelayan; tiada UPDATE/DELETE untuk sesiapa kecuali pemilik pangkalan data.
8. **Pengepala HTTP.** CSP ketat (`script-src 'self'`), `frame-ancestors 'none'`, HSTS, `nosniff`, `Referrer-Policy`, `Permissions-Policy`.
9. **Admin.** Peranan admin disimpan dalam jadual berasingan (`admin_users`) yang tidak boleh ditulis oleh pengguna biasa. Pengguna tidak boleh menaikkan peranan sendiri.

## 5. Aliran pembayaran (BCL) — reka bentuk awal untuk Fasa 4

> **Fakta penting (disahkan daripada docs.bcl.my, Disember 2026):**
> "BCL does not sign webhooks. There is no signature header or shared secret, so anyone who knows your URL can post to it."
> BCL menghantar setiap acara **sekali sahaja** (tiada cubaan semula automatik); sebarang respons 2xx dikira berjaya.

Oleh itu webhook **tidak boleh dipercayai berdasarkan kandungannya sahaja**. Reka bentuk:

1. Guru tekan "Naik taraf ke PRO". Edge Function `create-checkout` (memerlukan log masuk) mencipta rekod `payment_orders` berstatus `pending` dengan token rujukan rawak, kemudian memulangkan URL borang BCL dengan medan diisi awal (`email`, `name`, dan medan tersuai rujukan).
2. Guru membayar di BCL.
3. BCL menghantar webhook `payment-success` ke URL Edge Function `bcl-webhook` yang mengandungi token rawak panjang dalam path (lapisan pertahanan pertama sahaja).
4. `bcl-webhook`:
   - Menyimpan acara mentah ke `webhook_events` dengan kunci unik (`record_id` + `event`) → **idempotensi**. Acara pendua diabaikan.
   - **Mengesahkan semula** transaksi dengan memanggil API BCL (`GET /transactions/{order_number}`) menggunakan kunci API BCL (rahsia pelayan). Data webhook tidak digunakan untuk keputusan.
   - Menyemak: `is_paid = 1`, `status = 3`, `transaction_type = live`, mata wang `MYR`, jumlah item = RM15.00, borang = borang PRO yang betul, dan rujukan sepadan dengan `payment_orders` yang `pending`.
   - Dalam satu transaksi pangkalan data: tanda pesanan `paid`, lanjutkan `pro_expires_at = GREATEST(now(), pro_expires_at) + 1 tahun`, tulis `audit_logs`.
5. Kerana BCL tidak mencuba semula, admin boleh menghantar semula acara dari BCL (Tools → Webhook Logs → Resend) dan sistem juga akan menyediakan semakan manual "Semak status bayaran" yang memanggil API BCL.

Perkara yang **perlu disahkan dalam Fasa 4** sebelum pelaksanaan: format tepat respons API BCL, sama ada medan tersuai dipulangkan oleh API, dan cara mendapatkan kunci API BCL.

## 6. Data kurikulum (Fasa 5)

- Jadual sumber rasmi (`curriculum_sources`): tajuk dokumen, penerbit, tahun, versi, hash fail, status (`draf` → `disahkan` → `ditarik`), siapa mengesahkan dan bila.
- Standard kandungan/pembelajaran hanya boleh dipaparkan kepada guru jika sumbernya berstatus `disahkan`.
- Setiap baris standard menyimpan rujukan halaman dokumen sumber.
- Data dimasukkan oleh admin daripada dokumen rasmi yang dibekalkan pemilik projek. **Pembangun tidak akan memasukkan kandungan kurikulum daripada ingatan.**

## 7. Fasa pembangunan

| Fasa | Skop | Status |
|---|---|---|
| 1 | Persediaan projek | ✅ Siap (menunggu kelulusan) |
| 2 | Skema pangkalan data & migrasi | Belum mula |
| 3 | Pengesahan (Google OAuth + Magic Link) | Belum mula |
| 4 | Langganan & pembayaran BCL | Belum mula |
| 5 | Pengurusan data kurikulum rasmi | Belum mula |
| 6 | Penjanaan RPT | Belum mula |
| 7 | Eksport dokumen | Belum mula |
| 8 | Papan pemuka admin | Belum mula |
| 9 | Ujian & deployment | Belum mula |

## 8. Keputusan terbuka (perlu jawapan pemilik)

1. Projek Supabase yang akan digunakan (cadangan: projek baharu khusus untuk RPT Generator).
2. Had dokumen untuk pelan PERCUMA.
3. Dokumen kurikulum rasmi yang terpakai untuk Tahun 1 pada 2027 (arus perdana dan PPKI) — perlu dibekalkan oleh pemilik daripada sumber rasmi KPM.
4. Nama domain / nama laman Netlify.
5. Borang BCL untuk PRO (akan dicipta dalam Fasa 4 dengan kelulusan pemilik).
