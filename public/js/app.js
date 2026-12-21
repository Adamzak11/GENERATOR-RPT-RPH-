// RPT Generator 2027 — skrip utama halaman awam.
// Membaca konfigurasi awam (window.RPT_CONFIG) yang dijana oleh scripts/build-config.mjs.
'use strict';

(function () {
  const cfg = window.RPT_CONFIG;
  const banner = document.getElementById('status-banner');
  if (!banner) return;

  if (!cfg || !cfg.configured) {
    banner.textContent = 'Mod pembangunan: sambungan Supabase belum dikonfigurasi.';
    banner.classList.add('banner-warning');
    banner.hidden = false;
  }
})();
