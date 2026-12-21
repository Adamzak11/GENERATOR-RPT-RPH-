// Pengesahan konfigurasi awam. Digunakan oleh pelayar DAN ujian Node.
// Tujuan: menghalang kunci rahsia Supabase daripada digunakan di frontend.

function decodeBase64Url(part) {
  const b64 = part.replace(/-/g, '+').replace(/_/g, '/');
  const padded = b64 + '='.repeat((4 - (b64.length % 4)) % 4);
  const binary = atob(padded);
  const bytes = Uint8Array.from(binary, (c) => c.charCodeAt(0));
  return new TextDecoder().decode(bytes);
}

function decodeJwtPayload(token) {
  const parts = token.split('.');
  if (parts.length !== 3) return null;
  try {
    return JSON.parse(decodeBase64Url(parts[1]));
  } catch {
    return null;
  }
}

/** Pulangkan mesej ralat, atau null jika kunci selamat untuk pelayar. */
export function validatePublicKey(key) {
  if (!key) return 'Kunci Supabase kosong.';
  if (key.startsWith('sb_secret_')) {
    return 'BAHAYA: Ini kunci SECRET Supabase. Guna kunci "publishable" sahaja.';
  }
  if (key.startsWith('sb_publishable_')) {
    return /^sb_publishable_[A-Za-z0-9_-]{10,}$/.test(key) ? null : 'Format kunci publishable tidak sah.';
  }
  const payload = decodeJwtPayload(key);
  if (!payload) return 'Format kunci Supabase tidak dikenali.';
  if (payload.role !== 'anon') {
    return `BAHAYA: Kunci ini mempunyai role "${payload.role}". Hanya role "anon" dibenarkan di frontend.`;
  }
  return null;
}

/** Pulangkan mesej ralat, atau null jika URL projek Supabase sah. */
export function validateSupabaseUrl(url) {
  if (!url) return 'URL Supabase kosong.';
  let u;
  try {
    u = new URL(url);
  } catch {
    return 'URL Supabase tidak sah.';
  }
  const isLocal = u.protocol === 'http:' && (u.hostname === '127.0.0.1' || u.hostname === 'localhost');
  const isCloud = u.protocol === 'https:' && /^[a-z0-9]{20}\.supabase\.co$/.test(u.hostname);
  if (!isLocal && !isCloud) return 'URL Supabase mesti dalam bentuk https://<ref>.supabase.co';
  if ((u.pathname !== '/' && u.pathname !== '') || u.search || u.hash) return 'URL Supabase tidak boleh mengandungi path.';
  return null;
}

/**
 * Semak konfigurasi.
 * - Kedua-dua kosong  → { configured: false } (mod pembangunan, bukan ralat)
 * - Ada ralat         → { configured: false, errors: [...] } (aplikasi TIDAK akan sambung)
 * - Sah               → { configured: true, supabaseUrl, supabaseKey }
 */
export function checkConfig({ url, key }) {
  const cleanUrl = (url || '').trim().replace(/\/+$/, '');
  const cleanKey = (key || '').trim();
  if (!cleanUrl && !cleanKey) return Object.freeze({ configured: false, errors: [] });
  const errors = [validateSupabaseUrl(cleanUrl), validatePublicKey(cleanKey)].filter(Boolean);
  if (errors.length) return Object.freeze({ configured: false, errors });
  return Object.freeze({ configured: true, errors: [], supabaseUrl: cleanUrl, supabaseKey: cleanKey });
}
