# Akaun dan Konfigurasi yang Diperlukan

Dokumen ini menyenaraikan **setiap akaun dan tetapan** yang perlu disediakan oleh pemilik.
Langkah terperinci (apa yang perlu diklik) akan diberikan pada fasa yang berkenaan.

## ⚠️ Peraturan rahsia — WAJIB dibaca

- **JANGAN** tampal kata laluan, kunci rahsia, "secret", "service role key" atau token ke dalam chat ini. Ini termasuk chat AI lain.
- Rahsia dimasukkan **terus** ke papan pemuka perkhidmatan berkenaan, contohnya Supabase → Edge Functions → Secrets.
- Nilai **awam** (contohnya URL projek Supabase dan kunci *publishable*) selamat dikongsi. Ia memang akan berada dalam laman web.
- Jika rahsia tersilap terdedah, **tukar (rotate) rahsia itu dengan segera** di papan pemuka berkenaan.

## Jadual ringkas

| # | Akaun / perkhidmatan | Status (disemak 25 Dis 2026) |
|---|---|---|
| 1 | GitHub | ✅ Kod dalam cawangan `claude/friendly-ride-zsemnx` |
| 2 | Supabase | ✅ Projek **`rpt-rph-generator-2027`** (ref `ortggsepujembrxtxfxo`, Singapore). 7 migrasi digunakan. 3 Edge Functions dideploy. |
| 3 | Google OAuth | ❌ **Pemilik perlu sediakan** (langkah A di bawah) |
| 4 | SMTP untuk Magic Link | ❌ **Disyorkan sebelum pelancaran** (langkah C) |
| 5 | BCL | ✅ Borang **#26005** `rpt-rph-generator-2027-pro` RM15, webhook + redirect ditetapkan. **Borang masih TIDAK AKTIF.** ❌ `BCL_API_TOKEN` belum dimasukkan (langkah D) |
| 6 | Netlify | ✅ Laman **https://rpt-rph-generator-2027.netlify.app** sudah dideploy |
| 7 | Domain sendiri | Belum diputuskan (pilihan) |

## Langkah manual pemilik (ikut urutan)

**A. Log masuk Google**
1. Buka Google Cloud Console → APIs & Services → OAuth consent screen. Isi nama aplikasi "RPT & RPH Generator 2027" dan e-mel sokongan.
2. Credentials → Create Credentials → OAuth client ID → jenis **Web application**.
3. Authorized redirect URIs: `https://ortggsepujembrxtxfxo.supabase.co/auth/v1/callback`.
4. Salin Client ID dan Client Secret **terus** ke Supabase → Authentication → Sign In / Providers → Google → Enable. Jangan tampal ke chat.

**B. URL log masuk di Supabase**
1. Supabase → Authentication → URL Configuration.
2. Site URL: `https://rpt-rph-generator-2027.netlify.app`.
3. Redirect URLs: tambah `https://rpt-rph-generator-2027.netlify.app/auth/callback.html`.
4. Authentication → Sign In / Providers → Email: pastikan **Magic Link aktif**. Log masuk kata laluan tidak digunakan oleh aplikasi.

**C. SMTP (disyorkan)** — Supabase → Authentication → SMTP Settings. Masukkan butiran penghantar e-mel anda (contohnya Resend atau Brevo). Tanpa SMTP, Supabase hanya menghantar beberapa e-mel sejam.

**D. Token API BCL**
1. Log masuk BCL → tetapan API → jana token API.
2. Supabase → Edge Functions → **Secrets** → Add new secret → Name: `BCL_API_TOKEN`, Value: token tadi → Save.
3. Tanpa token ini, webhook diterima tetapi bayaran **tidak** diaktifkan. Ia direkod sebagai ralat dan boleh disemak semula oleh admin kemudian.

**E. Jadi super admin** — log masuk ke laman dengan e-mel pemilik yang ditetapkan sebagai `bootstrap_admin_email`. Akaun itu dijadikan super admin secara automatik pada log masuk pertama. Menu Admin akan muncul di `/admin/`.

**F. Kurikulum & takwim** — di `/admin/kurikulum.html` dan `/admin/kalendar.html`, muat naik DK KP2027 rasmi dan takwim KPM 2027. Masukkan kandungan, rekod semakan, kemudian terbitkan. Sebelum langkah ini, semua subjek dipaparkan sebagai "Dokumen kurikulum belum disahkan — penjanaan rasmi belum tersedia".

**G. Uji bayaran, kemudian aktifkan borang BCL** — selepas langkah D, aktifkan borang #26005 dan buat satu bayaran ujian RM15 menggunakan akaun guru. Semak status PRO di "Langganan Saya" dan rekod di `/admin/bayaran.html`.

**H. Semak draf** `privasi.html` dan `terma.html` (ini draf, bukan nasihat undang-undang), serta kuota PERCUMA di `/admin/tetapan.html`.

---

## 1. GitHub
- Tiada tindakan. Kod disimpan dalam cawangan pembangunan dan digabung selepas kelulusan pemilik.

## 2. Supabase
| Perkara | Jenis | Di mana disimpan |
|---|---|---|
| Projek baharu (cadangan nama: `rpt-rph-generator-2027`, rantau **Singapore**) | — | Dicipta dengan kelulusan pemilik |
| Kata laluan pangkalan data | **RAHSIA** | Ditetapkan semasa projek dicipta. Simpan dalam pengurus kata laluan. Tidak diperlukan dalam kod. |
| Project URL | Awam | `public/js/config.js` |
| Publishable key (`sb_publishable_...`) | Awam | `public/js/config.js` |
| Secret / service role key | **RAHSIA** | **Tidak perlu disalin ke mana-mana.** Supabase menyediakannya secara automatik dalam Edge Functions. |
| Site URL & Redirect URLs | Tetapan | Authentication → URL Configuration (Fasa 3 & 10) |
| Templat e-mel Magic Link dalam BM | Tetapan | Authentication → Email Templates (Fasa 3) |

**Kos:** Pelan percuma Supabase sesuai untuk pembangunan. Untuk produk berbayar, pertimbangkan pelan berbayar sebelum pelancaran. Projek percuma boleh **dijeda** jika tidak aktif dan tidak mempunyai sandaran harian automatik. Semak harga semasa di laman Supabase sebelum membuat keputusan.

## 3. Google Cloud Console (log masuk Google)
| Perkara | Jenis | Di mana disimpan |
|---|---|---|
| OAuth consent screen (nama aplikasi, e-mel sokongan) | Tetapan | Google Cloud Console |
| OAuth Client ID (jenis "Web application") | Awam | Supabase → Authentication → Providers → Google |
| OAuth Client Secret | **RAHSIA** | Supabase → Authentication → Providers → Google (tampal terus di sana) |
| Authorized redirect URI | Tetapan | `https://<ref-projek>.supabase.co/auth/v1/callback` |

## 4. Penghantar e-mel (SMTP) untuk Magic Link
- **Sebab diperlukan:** penghantar e-mel terbina dalam Supabase mempunyai had yang sangat rendah dan bertujuan untuk ujian sahaja. Tanpa SMTP sendiri, guru mungkin tidak menerima pautan log masuk apabila ramai pengguna mendaftar.
- Pilihan akan dicadangkan dan diterangkan dalam Fasa 3, termasuk kos dan cara mengesahkan domain.
- Kata laluan atau kunci API SMTP adalah **RAHSIA** dan dimasukkan di Supabase → Authentication → SMTP Settings.

## 5. BCL
| Perkara | Jenis | Di mana disimpan |
|---|---|---|
| Borang bayaran "PRO 12 bulan — RM15" | Tetapan | Dicipta dalam Fasa 4 dengan kelulusan pemilik |
| ID borang PRO | Awam | Jadual `subscription_plans` |
| Kunci / token API BCL (untuk menyemak transaksi) | **RAHSIA** | Supabase → Edge Functions → Secrets (`BCL_API_TOKEN`) |
| URL webhook | Tetapan | BCL → tetapan webhook borang (Fasa 4) |
| URL selepas bayaran (berjaya/gagal) | Tetapan | BCL → redirect URLs (Fasa 4) |

Nota: BCL **tidak** menandatangani webhook, jadi kunci API diperlukan untuk menyemak setiap bayaran secara terus.

## 6. Netlify
- Laman baharu dicipta melalui **muat naik ZIP manual**: Netlify → Add new site → Deploy manually → seret fail ZIP.
- Tiada rahsia disimpan di Netlify.
- URL laman (contohnya `https://rpt-rph-generator-2027.netlify.app`) perlu ditambah ke tetapan Supabase dan Google selepas deployment pertama.

## 7. Domain (pilihan)
- Domain sendiri (contohnya `rptrph.my`) menjadikan laman lebih profesional dan diperlukan jika mahu menghantar e-mel dari domain sendiri.
- Boleh ditangguhkan. URL `.netlify.app` percuma boleh digunakan dahulu.

---

## Senarai semua rahsia sistem

| Nama | Disimpan di | Siapa memasukkan |
|---|---|---|
| Kata laluan pangkalan data Supabase | Pengurus kata laluan pemilik | Pemilik |
| Supabase secret / service role key | Disediakan automatik oleh Supabase dalam Edge Functions | — |
| Google OAuth Client Secret | Supabase → Auth → Providers → Google | Pemilik |
| Kunci API SMTP | Supabase → Auth → SMTP | Pemilik |
| `BCL_API_TOKEN` | Supabase → Edge Functions → Secrets | Pemilik |
| Token laluan webhook BCL | Jadual `system_settings` (tersembunyi daripada guru) dan URL webhook BCL | Sistem (sudah dijana) |

Tiada satu pun rahsia di atas disimpan dalam kod, Git, Netlify atau `public/js/config.js`.
