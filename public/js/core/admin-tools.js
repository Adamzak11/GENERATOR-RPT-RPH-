// Pembantu admin: semakan kandungan (curriculum_reviews) dan lencana status.
import { h } from './dom.js';
import { badge, formDialog, toast, toastError } from './ui.js';

export const STATUS_LABEL = {
  diterima: 'Diterima', sedang_disemak: 'Sedang disemak', disahkan: 'Disahkan', ditarik_balik: 'Ditarik balik',
  draf: 'Draf', disemak: 'Disemak', diterbitkan: 'Diterbitkan', ditarik: 'Ditarik', belum_disahkan: 'Belum disahkan',
  menunggu: 'Menunggu', ditolak: 'Ditolak',
};
const KIND = { disahkan: 'ok', diterbitkan: 'ok', ditarik: 'err', ditarik_balik: 'err', ditolak: 'err', sedang_disemak: 'warn', disemak: 'warn', menunggu: 'warn' };

export function statusBadge(s) {
  return badge(STATUS_LABEL[s] ?? s, KIND[s] ?? 'neutral');
}

/** Rekod keputusan semakan manusia. Pulangkan keputusan atau null. */
export async function reviewDialog(client, targetType, targetId, label) {
  const v = await formDialog({ title: `Semakan — ${label}`,
    intro: 'Bandingkan kandungan dengan dokumen rasmi KPM (perkataan, kod dan muka surat) sebelum meluluskan.',
    fields: [
      { name: 'decision', label: 'Keputusan', required: true, options: [
        { value: 'lulus', label: 'Lulus — sepadan dengan dokumen rasmi' },
        { value: 'minta_pembetulan', label: 'Minta pembetulan' },
        { value: 'tolak', label: 'Tolak' }] },
      { name: 'notes', label: 'Catatan semakan', type: 'textarea', maxlength: 2000 }],
    submitText: 'Rekod semakan' });
  if (!v) return null;
  const { error } = await client.from('curriculum_reviews').insert({ target_type: targetType, target_id: targetId, decision: v.decision, notes: v.notes });
  if (error) { toastError(error); return null; }
  toast('Semakan direkodkan.');
  return v.decision;
}

/** Senarai semakan terkini untuk satu sasaran (paparan ringkas). */
export async function lastReview(client, targetType, targetId) {
  const { data } = await client.from('curriculum_reviews').select('decision, notes, created_at')
    .eq('target_type', targetType).eq('target_id', targetId).order('created_at', { ascending: false }).limit(1);
  return data?.[0] ?? null;
}

export function reviewLabel(r) {
  if (!r) return h('span', { class: 'small muted' }, 'Belum disemak');
  const k = r.decision === 'lulus' ? 'ok' : 'warn';
  return badge(r.decision === 'lulus' ? 'Semakan: lulus' : r.decision === 'tolak' ? 'Semakan: tolak' : 'Semakan: perlu pembetulan', k);
}

/** SHA-256 fail (hex) — untuk mengesan fail pendua dan memastikan integriti sumber. */
export async function sha256Hex(file) {
  const buf = await crypto.subtle.digest('SHA-256', await file.arrayBuffer());
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
}
