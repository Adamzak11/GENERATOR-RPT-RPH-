// Tukar ralat teknikal kepada mesej Bahasa Melayu yang mudah difahami.

export function friendlyError(err) {
  if (!err) return 'Ralat tidak diketahui.';
  const code = err.code || '';
  let msg = String(err.message || err.error_description || err.error || err);

  if (/Failed to fetch|NetworkError|Load failed/i.test(msg)) {
    return 'Tiada sambungan internet atau pelayan tidak dapat dihubungi. Sila cuba lagi.';
  }
  if (code === '42501' || /permission denied|row-level security/i.test(msg)) {
    return 'Anda tiada kebenaran untuk tindakan ini.';
  }
  if (code === '23505') return 'Rekod yang sama sudah wujud.';
  if (code === '23514') return 'Maklumat tidak sah. Sila semak panjang atau format input.';
  if (code === '23503') return 'Rekod ini sedang digunakan oleh data lain, atau rujukan tidak sah.';
  if (code === '22P02' || code === '22007' || code === '22008') return 'Format input tidak sah.';
  if (code === 'PGRST116') return 'Rekod tidak dijumpai.';
  if (/JWT expired|invalid JWT/i.test(msg)) return 'Sesi anda telah tamat. Sila log masuk semula.';

  // Mesej daripada pangkalan data kita sudah dalam BM; buang awalan kod (cth. "KUOTA_HABIS: ").
  msg = msg.replace(/^[A-Z_]{4,}:\s*/, '');
  return msg.length > 300 ? msg.slice(0, 300) + '…' : msg;
}

export function errorCode(err) {
  const m = /^([A-Z_]{4,}):/.exec(String(err?.message || ''));
  return m ? m[1] : null;
}
