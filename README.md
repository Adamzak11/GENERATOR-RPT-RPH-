# RPT & RPH Generator 2027

Aplikasi web untuk guru menjana, mengedit, menyimpan dan mengeksport
**Rancangan Pengajaran Tahunan (RPT)** dan **Rancangan Pengajaran Harian (RPH)** bagi:

- **Kelas Perdana Sekolah Kebangsaan — Tahun 1**
- **Program Pendidikan Khas Integrasi (PPKI) di SK**

Semua kandungan kurikulum rasmi berasal daripada dokumen KPM/BPK yang telah disahkan oleh manusia.

> Status: **Fasa 1 — Seni bina & persediaan projek.** Log masuk, pembayaran dan penjanaan dokumen belum tersedia.

## Dokumentasi

| Dokumen | Kandungan |
|---|---|
| [docs/ARKITEKTUR.md](docs/ARKITEKTUR.md) | Seni bina, struktur folder, keselamatan, aliran pembayaran |
| [docs/PANGKALAN-DATA.md](docs/PANGKALAN-DATA.md) | Rajah hubungan pangkalan data & matriks akses |
| [docs/PELAN-PEMBANGUNAN.md](docs/PELAN-PEMBANGUNAN.md) | Pelan 10 fasa |
| [docs/AKAUN-DAN-KONFIGURASI.md](docs/AKAUN-DAN-KONFIGURASI.md) | Akaun & tetapan yang perlu disediakan pemilik |

## Tiada langkah build

Folder `public/` ialah laman web lengkap. Untuk deployment, folder ini dizip dan dimuat naik
secara manual ke Netlify (panduan penuh dalam Fasa 10).

## Untuk pembangun: menjalankan setempat

Keperluan: Node.js 22 atau lebih baharu.

```
npm run dev     # buka http://127.0.0.1:8888
npm test        # jalankan semua ujian
```

## Peraturan keselamatan penting

- `public/js/config.js` hanya boleh mengandungi **URL projek** dan **kunci publishable/anon** Supabase.
  Kunci `service_role` / `sb_secret_` akan ditolak oleh aplikasi dan menyebabkan ujian gagal.
- Rahsia (kunci API BCL, Google Client Secret, SMTP) dimasukkan terus ke papan pemuka Supabase — **bukan** dalam kod atau chat.
