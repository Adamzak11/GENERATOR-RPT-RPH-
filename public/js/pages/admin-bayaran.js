// Admin — bayaran: senarai, semak semula dengan BCL, selesaikan kes "perlu semakan", log webhook.
import { h, param, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, formDialog, table, badge, emptyState, loading } from '../core/ui.js';
import { fmtDateTime, fmtRM, STATUS_BAYARAN } from '../core/format.js';
import { callFunction } from '../core/supabase-client.js';
import { friendlyError } from '../core/errors.js';

const KIND = { paid: 'ok', pending: 'neutral', needs_review: 'warn', failed: 'err', rejected: 'err', expired: 'neutral' };

(async () => {
  const { ctx, main } = await mountPage({ active: 'bayaran', title: 'Bayaran', area: 'admin', adminRoles: ['super_admin', 'support'] });
  const { client } = ctx;
  const statusSel = h('select', { id: 'bayar-status' }, h('option', { value: '' }, 'Semua status'),
    Object.entries(STATUS_BAYARAN).map(([k, v]) => h('option', { value: k, selected: param('status') === k }, v)));
  const q = h('input', { type: 'search', id: 'bayar-q', maxlength: 60, placeholder: 'No. pesanan / e-mel pembayar' });
  const box = h('div');
  const hooks = h('div');
  append(main,
    h('section', { class: 'panel' }, h('h2', {}, 'Semak transaksi BCL'),
      h('p', { class: 'small muted' }, 'Semakan dibuat terus dengan API BCL. PRO hanya diaktifkan jika transaksi berjaya, jumlah RM15, mata wang MYR, borang betul dan e-mel sepadan dengan tepat satu akaun.'),
      h('form', { class: 'form-inline', onsubmit: verify },
        h('div', { class: 'field' }, h('label', { for: 'semak-order' }, 'No. pesanan BCL'),
          h('input', { id: 'semak-order', name: 'order', required: true, maxlength: 60, pattern: '[A-Za-z0-9_-]{3,60}' })),
        h('button', { type: 'submit', class: 'button' }, 'Semak'))),
    h('form', { class: 'form-inline', role: 'search', onsubmit: (e) => { e.preventDefault(); load(); } },
      h('div', { class: 'field' }, h('label', { for: 'bayar-status' }, 'Status'), statusSel),
      h('div', { class: 'field' }, h('label', { for: 'bayar-q' }, 'Carian'), q),
      h('button', { type: 'submit', class: 'button' }, 'Tapis')),
    box,
    h('h2', {}, 'Log webhook terkini'), hooks);

  async function verify(e) {
    e.preventDefault();
    const f = e.currentTarget;
    const btn = f.querySelector('button');
    btn.disabled = true;
    try {
      const r = await callFunction(client, 'bcl-verify', { order_number: f.elements.order.value.trim() });
      const label = { processed: 'PRO diaktifkan', already_processed: 'Sudah diproses sebelum ini', needs_review: 'Perlu semakan admin',
        rejected: 'Ditolak', not_paid: 'Belum dibayar di BCL' }[r.result] ?? r.result;
      toast(`${label}${r.reasons?.length ? ' — ' + r.reasons.join(' ') : ''}`, ['processed', 'already_processed'].includes(r.result) ? 'ok' : 'error');
      load();
    } catch (err) {
      toast(friendlyError(err), 'error');
    } finally {
      btn.disabled = false;
    }
  }

  async function load() {
    loading(box);
    let query = client.from('payments')
      .select('id, reference, status, amount_sen, bcl_order_number, payer_email, paid_at, created_at, review_notes, user_id, profiles(email, full_name)')
      .order('created_at', { ascending: false }).limit(100);
    if (statusSel.value) query = query.eq('status', statusSel.value);
    const term = q.value.trim().replace(/[%_,()\\]/g, '');
    if (term) query = query.or(`bcl_order_number.ilike.%${term}%,payer_email.ilike.%${term}%`);
    const { data, error } = await query;
    if (error) return toastError(error);
    fill(box, data.length ? table(['Tarikh', 'Guru', 'Pesanan BCL', 'Jumlah', 'Status', 'Catatan', 'Tindakan'], data.map((p) => h('tr', {},
      h('td', { class: 'small' }, fmtDateTime(p.created_at), p.paid_at ? h('div', { class: 'muted' }, `Dibayar ${fmtDateTime(p.paid_at)}`) : null),
      h('td', { class: 'small' }, p.profiles?.email ?? '—', p.payer_email && p.payer_email !== p.profiles?.email ? h('div', { class: 'muted' }, `Pembayar: ${p.payer_email}`) : null),
      h('td', { class: 'small' }, p.bcl_order_number ?? '—'),
      h('td', {}, fmtRM(p.amount_sen)),
      h('td', {}, badge(STATUS_BAYARAN[p.status] ?? p.status, KIND[p.status] ?? 'neutral')),
      h('td', { class: 'small' }, p.review_notes || ''),
      h('td', {}, p.status === 'needs_review' && ctx.adminRole === 'super_admin'
        ? h('div', { class: 'row' },
          h('button', { type: 'button', class: 'button button-small', onclick: () => resolve(p, true) }, 'Luluskan'),
          h('button', { type: 'button', class: 'button button-small button-danger', onclick: () => resolve(p, false) }, 'Tolak'))
        : null))))
      : emptyState('Tiada rekod bayaran.'));
    loadHooks();
  }

  async function loadHooks() {
    const { data, error } = await client.from('webhook_events')
      .select('id, event_type, external_id, outcome, error_message, received_at').order('received_at', { ascending: false }).limit(30);
    if (error) return toastError(error);
    fill(hooks, data.length ? table(['Diterima', 'Acara', 'Pesanan', 'Keputusan', 'Mesej'], data.map((w) => h('tr', {},
      h('td', { class: 'small' }, fmtDateTime(w.received_at)), h('td', {}, w.event_type), h('td', {}, w.external_id),
      h('td', {}, badge(w.outcome, w.outcome === 'processed' ? 'ok' : ['error', 'rejected', 'needs_review'].includes(w.outcome) ? 'warn' : 'neutral')),
      h('td', { class: 'small' }, w.error_message))))
      : emptyState('Tiada webhook diterima lagi.'));
  }

  async function resolve(p, approve) {
    let userId = p.user_id;
    const fields = [];
    if (approve) {
      const v0 = await formDialog({ title: 'Cari akaun guru', submitText: 'Cari',
        intro: 'Pastikan pembayaran benar-benar milik guru ini (semak e-mel/resit dengan guru).',
        fields: [{ name: 'email', label: 'E-mel guru', type: 'email', required: true, value: p.profiles?.email ?? p.payer_email ?? '' }] });
      if (!v0) return;
      const { data: found, error } = await client.rpc('admin_list_teachers', { p_search: v0.email, p_limit: 5, p_offset: 0 });
      if (error) return toastError(error);
      const exact = found.filter((t) => t.email.toLowerCase() === v0.email.toLowerCase());
      if (exact.length !== 1) return toast('Akaun dengan e-mel itu tidak dijumpai.', 'error');
      userId = exact[0].id;
      fields.push({ name: 'confirm', label: `Aktifkan PRO untuk ${exact[0].email}`, type: 'checkbox' });
    }
    fields.push({ name: 'notes', label: 'Catatan semakan', type: 'textarea', required: true, maxlength: 1000 });
    const v = await formDialog({ title: approve ? 'Luluskan bayaran' : 'Tolak bayaran', fields, submitText: approve ? 'Luluskan' : 'Tolak' });
    if (!v) return;
    if (approve && !v.confirm) return toast('Sila tandakan pengesahan.', 'error');
    const { error } = await client.rpc('admin_resolve_payment', { p_payment: p.id, p_approve: approve, p_user: userId, p_notes: v.notes });
    if (error) return toastError(error);
    toast(approve ? 'Bayaran diluluskan.' : 'Bayaran ditolak.');
    load();
  }

  load();
})();
