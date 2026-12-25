# Pelan Pembangunan — RPT & RPH Generator 2027

Setiap fasa berakhir dengan langkah yang sama:
1. Laporan dalam Bahasa Melayu.
2. Senarai fail yang dicipta dan diubah.
3. Keputusan ujian.
4. Ralat atau isu yang tinggal.
5. Tindakan manual pemilik.
6. **Menunggu kelulusan pemilik** sebelum fasa seterusnya dimulakan.

| # | Fasa | Status |
|---|---|---|
| 1 | Seni bina & persediaan projek | ✅ Siap & diuji |
| 2 | Pangkalan data Supabase & migrasi | ✅ Siap & diuji |
| 3 | Log masuk & profil guru | ✅ Siap & diuji |
| 4 | Langganan & pembayaran BCL | ✅ Siap & diuji |
| 5 | Import & pengesahan kurikulum rasmi | ✅ Siap & diuji |
| 6 | Penjana RPT | ✅ Siap & diuji |
| 7 | Penjana RPH | ✅ Siap & diuji |
| 8 | Eksport PDF, Word & Excel | ✅ Siap & diuji |
| 9 | Papan pemuka admin | ✅ Siap & diuji |
| 10 | Ujian keselamatan, hujung-ke-hujung & deployment | ✅ Siap & diuji |

---

## Fasa 1 — Seni bina & persediaan projek
- **Hasil:** struktur folder, laman utama, pengepala keselamatan, pengimbas rahsia, `config-guard`, pelayan setempat, dan dokumen seni bina, pangkalan data, pelan serta akaun.
- **Ujian:** struktur projek, CSP, penolakan kunci rahsia, path traversal, dan pemuatan halaman dalam pelayar sebenar.
- **Pemilik:** membaca dokumen dan menjawab soalan keputusan.

## Fasa 2 — Pangkalan data & migrasi
- **Hasil:** fail migrasi SQL untuk semua jadual, kunci asing, indeks, kekangan, polisi RLS, fungsi selamat dan trigger (perlindungan `pro_expires_at`, kuota, log audit), serta baldi Storage peribadi.
- **Ujian:** migrasi dijalankan pada PostgreSQL setempat. Ujian RLS menggunakan guru A, guru B dan admin. Ujian juga memastikan tiada jadual tanpa RLS, guru tidak boleh mengubah `pro_expires_at`, dan audit log tidak boleh diubah.
- **Pemilik:** meluluskan penciptaan projek Supabase baharu, kemudian saya gunakan migrasi selepas ujian setempat lulus. Pemilik juga mengesahkan kuota pelan PERCUMA.

## Fasa 3 — Log masuk & profil guru
- **Hasil:** halaman log masuk (Google dan Magic Link), halaman callback, profil automatik untuk pengguna baharu, rangka aplikasi guru dengan 7 menu navigasi, halaman Profil Saya, dan pendaftaran sekolah serta kelas.
- **Ujian:** sesi, log keluar, halaman dilindungi, dan profil dicipta sekali sahaja.
- **Pemilik:** menyediakan Google OAuth di Google Cloud Console, menetapkan URL di Supabase, dan (disyorkan) menyediakan SMTP untuk e-mel Magic Link.

## Fasa 4 — Langganan & pembayaran BCL
- **Hasil:** Edge Functions `create-checkout`, `bcl-webhook` dan `semak-bayaran`, halaman Langganan Saya, logik pembaharuan, dan idempotensi.
- **Ujian:** webhook palsu ditolak, webhook berulang tidak melanjutkan dua kali, jumlah atau e-mel salah ditanda `needs_review`, pembaharuan semasa aktif dan selepas tamat, serta satu transaksi ujian sebenar dalam mod ujian BCL.
- **Pemilik:** meluluskan penciptaan borang BCL PRO RM15, menjana kunci API BCL, dan memasukkannya terus ke Supabase Secrets (bukan dalam chat).

## Fasa 5 — Import & pengesahan kurikulum rasmi
- **Hasil:** admin boleh memuat naik PDF DK, merekod metadata dan versi, memasukkan laluan, subjek, unit dan item dengan rujukan halaman, membuat aliran semakan dan penerbitan, mengurus takwim rasmi, dan menanda subjek "belum disahkan".
- **Ujian:** kandungan draf tidak kelihatan kepada guru, penerbitan memerlukan semakan, versi lama kekal, dan subjek tanpa DK disekat.
- **Pemilik:** **membekalkan dokumen kurikulum rasmi KPM/BPK** dan takwim persekolahan, serta menyemak dan mengesahkan data yang dimasukkan.

## Fasa 6 — Penjana RPT
- **Hasil:** wizard Jana RPT (kategori → tahun → laluan → subjek → kalendar → cuti dan acara), susunan kandungan ikut minggu, editor, simpan, salin, padam dengan pengesahan, dan senarai RPT Saya.
- **Ujian:** susunan minggu betul dengan cuti, kuota dikuatkuasakan, salinan teks rasmi tepat, dan guru B tidak nampak RPT guru A.

## Fasa 7 — Penjana RPH
- **Hasil:** Jana RPH daripada RPT (tarikh → kelas → subjek → minggu → kandungan), editor objektif, aktiviti, bahan dan refleksi, templat Perdana dan PPKI, carian dan penapis, simpan, edit dan salin.
- **Ujian:** pautan RPH ke RPT, pengasingan teks guru daripada kandungan rasmi, carian, dan sempadan akses.

## Fasa 8 — Eksport
- **Hasil:** PDF (gaya cetak), Word (.docx) dan Excel (.xlsx, untuk RPT). Semua dijana dalam pelayar.
- **Ujian:** fail dibuka dengan betul, teks Bahasa Melayu tepat, susun atur A4, dan kuota eksport (jika ditetapkan).

## Fasa 9 — Papan pemuka admin
- **Hasil:** urus guru, sekolah, pelan dan kuota, transaksi, PRO aktif dan tamat, semakan bayaran bermasalah, kurikulum, takwim, dan log audit.
- **Ujian:** bukan admin disekat (di pangkalan data, bukan hanya di UI), setiap tindakan direkod dalam audit log, dan peranan dihadkan.

## Fasa 10 — Ujian keselamatan, hujung-ke-hujung & deployment
- **Hasil:** semakan keselamatan menyeluruh, ujian hujung-ke-hujung dalam pelayar, Supabase Security Advisor, fail ZIP deployment, dan panduan deployment.
- **Ujian:** semua ujian lulus, Security Advisor tiada amaran kritikal, dan aliran penuh diuji di laman sebenar.
- **Pemilik:** memuat naik ZIP ke Netlify, menetapkan URL laman dalam Supabase dan Google, dan menetapkan URL webhook dalam BCL.
