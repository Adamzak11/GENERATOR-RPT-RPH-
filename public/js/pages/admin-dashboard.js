// Admin — ringkasan. Semua angka dikira oleh fungsi pelayan admin_dashboard_stats (semak peranan di pelayan).
import { h, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toastError, loading } from '../core/ui.js';
import { fmtRM } from '../core/format.js';

(async () => {
  const { ctx, main } = await mountPage({ active: 'admin', title: 'Papan Pemuka Admin', area: 'admin' });
  const box = h('div');
  append(main, h('p', { class: 'muted' }, `Peranan anda: ${ctx.adminRole}`), box);
  loading(box);
  const { data: s, error } = await ctx.client.rpc('admin_dashboard_stats');
  if (error) return toastError(error);
  const stat = (label, value, href) => h('div', { class: 'stat' },
    h('div', { class: 'stat-value' }, String(value)), h('div', { class: 'stat-label' }, href ? h('a', { href }, label) : label));
  fill(box,
    h('h2', {}, 'Guru & langganan'),
    h('div', { class: 'stats' },
      stat('Guru berdaftar', s.teachers_total, '/admin/guru.html'),
      stat('Digantung', s.teachers_suspended),
      stat('PRO aktif', s.pro_active),
      stat('PRO tamat tempoh', s.pro_expired)),
    h('h2', {}, 'Bayaran'),
    h('div', { class: 'stats' },
      stat('Berjaya', s.payments_paid, '/admin/bayaran.html'),
      stat('Menunggu', s.payments_pending),
      stat('Perlu semakan', s.payments_needs_review, '/admin/bayaran.html?status=needs_review'),
      stat('Jumlah kutipan', fmtRM(s.revenue_paid_sen))),
    h('h2', {}, 'Dokumen & kurikulum'),
    h('div', { class: 'stats' },
      stat('RPT dijana', s.rpt_total),
      stat('RPH dijana', s.rph_total),
      stat('Subjek sedia dijana', s.subjects_ready, '/admin/kurikulum.html'),
      stat('Subjek belum disahkan', s.subjects_unverified, '/admin/kurikulum.html'),
      stat('Sekolah menunggu pengesahan', s.schools_pending, '/admin/sekolah.html')));
})();
