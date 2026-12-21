# Akaun dan Konfigurasi yang Diperlukan

Dokumen ini menyenaraikan **setiap akaun dan tetapan** yang perlu disediakan oleh pemilik.
Langkah terperinci (apa yang perlu diklik) akan diberikan pada fasa yang berkenaan.

## ⚠️ Peraturan rahsia — WAJIB dibaca

- **JANGAN** tampal kata laluan, kunci rahsia, "secret", "service role key" atau token ke dalam chat ini. Ini termasuk chat AI lain.
- Rahsia dimasukkan **terus** ke papan pemuka perkhidmatan berkenaan, contohnya Supabase → Edge Functions → Secrets.
- Nilai **awam** (contohnya URL projek Supabase dan kunci *publishable*) selamat dikongsi. Ia memang akan berada dalam laman web.
- Jika rahsia tersilap terdedah, **tukar (rotate) rahsia itu dengan segera** di papan pemuka berkenaan.

## Jadual ringkas

| # | Akaun / perkhidmatan | Status semasa (disemak 21 Dis 2026) | Diperlukan pada |
|---|---|---|---|
| 1 | GitHub (repositori kod) | ✅ Repositori `GENERATOR-RPT-RPH-` wujud | Sekarang |
| 2 | Supabase | ✅ Akaun bersambung. **Belum ada projek untuk sistem ini** (hanya `mamatkilat-kedai`) | Fasa 2 |
| 3 | Google Cloud Console (Google OAuth) | ❌ Belum disemak | Fasa 3 |
| 4 | Penghantar e-mel SMTP (untuk Magic Link) | ❌ Belum ada | Fasa 3 (disyorkan sebelum pelancaran) |
| 5 | BCL | ✅ Akaun bersambung (pasukan MAMATKILAT). **Belum ada borang PRO** | Fasa 4 |
| 6 | Netlify | ✅ Akaun bersambung. **Belum ada laman untuk sistem ini** | Fasa 10 |
| 7 | Nama domain (pilihan) | Belum diputuskan | Fasa 10 |

"Bersambung" bermaksud alat pembangunan dalam sesi ini boleh membaca akaun tersebut. **Tiada perubahan dibuat** pada mana-mana akaun tanpa kelulusan pemilik.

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
| Token laluan webhook BCL | Dijana secara rawak oleh sistem (Fasa 4) | Sistem |

Tiada satu pun rahsia di atas disimpan dalam kod, Git, Netlify atau `public/js/config.js`.
