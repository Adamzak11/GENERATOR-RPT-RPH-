# RPT & RPH Generator 2027

Aplikasi web untuk guru menjana, mengedit, menyimpan dan mengeksport
**Rancangan Pengajaran Tahunan (RPT)** dan **Rancangan Pengajaran Harian (RPH)** bagi:

- **Kelas Perdana Sekolah Kebangsaan — Tahun 1**
- **Program Pendidikan Khas Integrasi (PPKI) di SK**

Semua kandungan kurikulum rasmi berasal daripada dokumen KPM/BPK yang telah disahkan oleh manusia.

> Status: **Semua 10 fasa dibina dan diuji.** Laman: https://rpt-rph-generator-2027.netlify.app
> Beberapa tetapan manual pemilik masih diperlukan. Lihat [docs/AKAUN-DAN-KONFIGURASI.md](docs/AKAUN-DAN-KONFIGURASI.md).

## Dokumentasi

| Dokumen | Kandungan |
|---|---|
| [docs/ARKITEKTUR.md](docs/ARKITEKTUR.md) | Seni bina, struktur folder, keselamatan, aliran pembayaran |
| [docs/PANGKALAN-DATA.md](docs/PANGKALAN-DATA.md) | Rajah hubungan pangkalan data & matriks akses |
| [docs/PELAN-PEMBANGUNAN.md](docs/PELAN-PEMBANGUNAN.md) | Pelan 10 fasa |
| [docs/AKAUN-DAN-KONFIGURASI.md](docs/AKAUN-DAN-KONFIGURASI.md) | Akaun & tetapan yang perlu disediakan pemilik |

## Tiada langkah build

Folder `public/` ialah laman web lengkap. Untuk deployment manual:
1. `npm run zip` (atau zip kandungan folder `public/`, bukan folder itu sendiri).
2. Netlify → laman `rpt-rph-generator-2027` → **Deploys** → seret fail ZIP ke kotak "Drag and drop".

## Untuk pembangun: menjalankan setempat

Keperluan: Node.js 22 atau lebih baharu.

```
npm run dev             # buka http://127.0.0.1:8888
npm test                # semua ujian (SQL, RLS, pelayar E2E)
npm run test:functions  # ujian Edge Functions (Deno)
npm run zip             # hasilkan dist/rpt-rph-generator-2027.zip untuk Netlify
```

## Peraturan keselamatan penting

- `public/js/config.js` hanya boleh mengandungi **URL projek** dan **kunci publishable/anon** Supabase.
  Kunci `service_role` / `sb_secret_` akan ditolak oleh aplikasi dan menyebabkan ujian gagal.
- Rahsia (kunci API BCL, Google Client Secret, SMTP) dimasukkan terus ke papan pemuka Supabase — **bukan** dalam kod atau chat.
