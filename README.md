# RPT Generator 2027

Aplikasi web untuk guru menjana dan mengurus **Rancangan Pengajaran Tahunan (RPT)** bagi
**Tahun 1 Sekolah Kebangsaan (SK)** dan **Program Pendidikan Khas Integrasi (PPKI)**,
berdasarkan dokumen kurikulum rasmi yang telah disahkan.

> Status: **Fasa 1 — Persediaan projek.** Log masuk, pembayaran dan penjanaan RPT belum tersedia.

Seni bina penuh: [docs/ARKITEKTUR.md](docs/ARKITEKTUR.md)

## Keperluan

- Node.js versi 22 atau lebih baharu (`node --version`)
- Git

Tiada pakej npm perlu dipasang untuk Fasa 1.

## Cara menjalankan di komputer anda

1. Buka terminal dalam folder projek.
2. (Pilihan) Salin `.env.example` kepada `.env` dan isi `SUPABASE_URL` serta `SUPABASE_ANON_KEY`.
   Jika dibiarkan kosong, laman tetap berjalan dengan banner "Mod pembangunan".
3. Jalankan:
   ```
   npm run dev
   ```
4. Buka pelayar ke **http://127.0.0.1:8888**

## Menjalankan ujian

```
npm test
```

Semua ujian mesti lulus (✔) sebelum meneruskan ke fasa seterusnya.

## Peraturan keselamatan penting

- **JANGAN** letak kunci `service_role` / `sb_secret_` atau rahsia BCL dalam fail projek, `.env` frontend, atau Netlify.
  Skrip build akan **menolak** kunci tersebut dan menghentikan deployment.
- Fail `.env` tidak akan di-commit ke Git.
- Rahsia pelayan disimpan dengan `npm run supabase -- secrets set NAMA=nilai` (Fasa 4).
