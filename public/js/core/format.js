// Format tarikh, wang dan label dalam Bahasa Melayu.

const BULAN = ['Januari', 'Februari', 'Mac', 'April', 'Mei', 'Jun', 'Julai', 'Ogos', 'September', 'Oktober', 'November', 'Disember'];
const HARI = ['Ahad', 'Isnin', 'Selasa', 'Rabu', 'Khamis', 'Jumaat', 'Sabtu'];

/** "2027-01-04" → Date tempatan (tanpa anjakan zon masa). */
export function parseDateOnly(s) {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(s || ''));
  return m ? new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3])) : null;
}

export function toDateOnly(d) {
  const p = (n) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
}

export function fmtDate(s) {
  const d = typeof s === 'string' && s.length === 10 ? parseDateOnly(s) : (s ? new Date(s) : null);
  if (!d || Number.isNaN(d.getTime())) return '';
  return `${d.getDate()} ${BULAN[d.getMonth()]} ${d.getFullYear()}`;
}

export function fmtDateShort(s) {
  const d = parseDateOnly(s);
  if (!d) return '';
  const p = (n) => String(n).padStart(2, '0');
  return `${p(d.getDate())}/${p(d.getMonth() + 1)}/${d.getFullYear()}`;
}

export function fmtDay(s) {
  const d = parseDateOnly(s);
  return d ? HARI[d.getDay()] : '';
}

export function fmtDateTime(s) {
  if (!s) return '';
  const d = new Date(s);
  if (Number.isNaN(d.getTime())) return '';
  const p = (n) => String(n).padStart(2, '0');
  return `${d.getDate()} ${BULAN[d.getMonth()]} ${d.getFullYear()}, ${p(d.getHours())}:${p(d.getMinutes())}`;
}

export function fmtTime(t) {
  return t ? String(t).slice(0, 5) : '';
}

export function fmtRM(sen) {
  return `RM${(Number(sen || 0) / 100).toFixed(2)}`;
}

export const KATEGORI = { perdana: 'Kelas Perdana', ppki: 'PPKI' };
export const JENIS_MINGGU = { persekolahan: 'Persekolahan', cuti: 'Cuti', peperiksaan: 'Peperiksaan', acara: 'Acara sekolah' };
export const TAHAP_AKTIVITI = { permulaan: 'Permulaan (set induksi)', perkembangan: 'Perkembangan', penutup: 'Penutup' };
export const STATUS_DOKUMEN = { draf: 'Draf', muktamad: 'Muktamad' };
export const STATUS_BAYARAN = {
  pending: 'Menunggu bayaran', paid: 'Berjaya', failed: 'Gagal', expired: 'Tamat tempoh',
  needs_review: 'Perlu semakan', rejected: 'Ditolak',
};
export const LABEL_BELUM_DISAHKAN = 'Dokumen kurikulum belum disahkan — penjanaan rasmi belum tersedia.';

export function tahunLabel(cat, year) {
  return `${KATEGORI[cat] ?? cat} · Tahun ${year}`;
}
