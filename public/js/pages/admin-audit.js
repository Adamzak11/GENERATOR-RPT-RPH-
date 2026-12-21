// Admin — log audit (baca sahaja; log tidak boleh diubah atau dipadam di pangkalan data).
import { h, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toastError, table, emptyState, loading } from '../core/ui.js';
import { fmtDateTime } from '../core/format.js';

const PAGE = 100;

(async () => {
  const { ctx, main } = await mountPage({ active: 'audit', title: 'Log Audit', area: 'admin' });
  const { client } = ctx;
  const action = h('input', { type: 'search', id: 'audit-action', maxlength: 80, placeholder: 'cth. admin_grant_pro' });
  const box = h('div');
  let page = 0;
  append(main, h('form', { class: 'form-inline', role: 'search', onsubmit: (e) => { e.preventDefault(); page = 0; load(); } },
    h('div', { class: 'field' }, h('label', { for: 'audit-action' }, 'Tindakan'), action),
    h('button', { type: 'submit', class: 'button' }, 'Tapis')), box);

  async function load() {
    loading(box);
    let q = client.from('audit_logs').select('id, actor_id, action, target_table, target_id, details, created_at')
      .order('id', { ascending: false }).range(page * PAGE, page * PAGE + PAGE);
    const term = action.value.trim().replace(/[%_,()\\]/g, '');
    if (term) q = q.ilike('action', `%${term}%`);
    const { data, error } = await q;
    if (error) return toastError(error);
    const actors = [...new Set(data.map((r) => r.actor_id).filter(Boolean))];
    const { data: people } = actors.length ? await client.from('profiles').select('id, email').in('id', actors) : { data: [] };
    const email = new Map((people ?? []).map((p) => [p.id, p.email]));
    const rows = data.slice(0, PAGE);
    fill(box, rows.length ? table(['Masa', 'Pelaku', 'Tindakan', 'Sasaran', 'Butiran'], rows.map((r) => h('tr', {},
      h('td', { class: 'small' }, fmtDateTime(r.created_at)),
      h('td', { class: 'small' }, r.actor_id ? (email.get(r.actor_id) ?? r.actor_id) : 'Sistem'),
      h('td', {}, r.action),
      h('td', { class: 'small' }, [r.target_table, r.target_id].filter(Boolean).join(' / ')),
      h('td', {}, h('code', { class: 'small code-wrap' }, JSON.stringify(r.details))))))
      : emptyState('Tiada log.'),
    h('div', { class: 'row' },
      page > 0 ? h('button', { type: 'button', class: 'button button-secondary', onclick: () => { page--; load(); } }, '← Lebih baharu') : null,
      data.length > PAGE ? h('button', { type: 'button', class: 'button button-secondary', onclick: () => { page++; load(); } }, 'Lebih lama →') : null));
  }

  load();
})();
