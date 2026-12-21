// RPT & RPH Generator 2027 — skrip halaman awam.
import { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY } from './config.js';
import { checkConfig } from './core/config-guard.js';

const config = checkConfig({ url: SUPABASE_URL, key: SUPABASE_PUBLISHABLE_KEY });
const banner = document.getElementById('status-banner');

if (banner && !config.configured) {
  banner.textContent = config.errors.length
    ? 'Ralat konfigurasi: ' + config.errors.join(' ')
    : 'Mod pembangunan: sambungan Supabase belum dikonfigurasi.';
  banner.classList.add(config.errors.length ? 'banner-error' : 'banner-warning');
  banner.hidden = false;
}
