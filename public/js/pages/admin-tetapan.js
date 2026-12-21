// Admin — pelan langganan (kuota, had harian, borang BCL) dan tetapan sistem. Super admin sahaja.
import { h, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, field, table, loading, busy } from '../core/ui.js';
import { fmtRM, fmtDateTime } from '../core/format.js';

// Tetapan yang boleh diubah dari UI dan jenisnya. Rahsia (cth. token webhook) TIDAK dipaparkan.
const EDITABLE = {
  require_two_person_review: { type: 'boolean', label: 'Semakan dua orang (penyemak ≠ pemasuk data)' },
  site_url: { type: 'url', label: 'URL laman (untuk CORS fungsi pelayan)' },
  extra_allowed_origins: { type: 'list', label: 'Asal tambahan dibenarkan (satu setiap baris, https://)' },
};
const HIDDEN = new Set(['bcl_webhook_token', 'bootstrap_admin_email']);

(async () => {
  const { ctx, main } = await mountPage({ active: 'tetapan', title: 'Pelan & Tetapan', area: 'admin', adminRoles: ['super_admin'] });
  const { client } = ctx;
  const plansBox = h('div');
  const setBox = h('div');
  append(main, h('h2', {}, 'Pelan langganan'), plansBox, h('h2', {}, 'Tetapan sistem'), setBox);

  async function loadPlans() {
    loading(plansBox);
    const { data, error } = await client.from('subscription_plans').select('*').order('price_sen');
    if (error) return toastError(error);
    fill(plansBox, data.map((p) => {
      const form = h('form', { class: 'form', onsubmit: async (e) => {
        e.preventDefault();
        const f = e.currentTarget;
        if (!f.reportValidity()) return;
        const num = (x) => (x === '' ? null : Number(x));
        const row = { rpt_quota: num(f.elements.rpt_quota.value), rph_quota: num(f.elements.rph_quota.value),
          daily_doc_limit: Number(f.elements.daily_doc_limit.value), is_active: f.elements.is_active.checked };
        if (p.code === 'pro') {
          row.bcl_form_url = f.elements.bcl_form_url.value.trim() || null;
          row.bcl_form_id = num(f.elements.bcl_form_id.value);
          if (row.bcl_form_url && !/^https:\/\/[a-z0-9.-]+\.bcl\.my\/form\/[A-Za-z0-9_-]+$/.test(row.bcl_form_url)) {
            return toast('URL borang BCL tidak sah (cth. https://nama.bcl.my/form/slug).', 'error');
          }
        }
        await busy(f.querySelector('button[type=submit]'), async () => {
          const { error: err } = await client.from('subscription_plans').update(row).eq('id', p.id);
          if (err) return toastError(err);
          toast(`Pelan ${p.name} disimpan.`);
          loadPlans();
        });
      } },
      h('p', { class: 'muted' }, `Harga ${fmtRM(p.price_sen)}${p.duration_months ? ` · ${p.duration_months} bulan` : ''}. Harga dan tempoh ditetapkan dalam migrasi pangkalan data (tidak diubah dari UI untuk mengelakkan ralat bayaran).`),
      h('div', { class: 'form-inline' },
        field({ name: 'rpt_quota', label: 'Kuota RPT setahun (kosong = tiada had)', type: 'number', min: 0, value: p.rpt_quota ?? '' }),
        field({ name: 'rph_quota', label: 'Kuota RPH setahun (kosong = tiada had)', type: 'number', min: 0, value: p.rph_quota ?? '' }),
        field({ name: 'daily_doc_limit', label: 'Had dokumen sehari (penggunaan wajar)', type: 'number', min: 1, max: 10000, required: true, value: p.daily_doc_limit })),
      p.code === 'pro' ? h('div', { class: 'form-inline' },
        field({ name: 'bcl_form_url', label: 'URL borang BCL', type: 'url', value: p.bcl_form_url ?? '' }),
        field({ name: 'bcl_form_id', label: 'ID borang BCL', type: 'number', min: 1, value: p.bcl_form_id ?? '' })) : null,
      field({ name: 'is_active', label: 'Pelan aktif', type: 'checkbox', value: p.is_active }),
      h('div', { class: 'actions' }, h('button', { type: 'submit', class: 'button' }, 'Simpan')));
      return h('section', { class: 'panel' }, h('h3', {}, p.name), form);
    }));
  }

  async function loadSettings() {
    loading(setBox);
    const { data, error } = await client.from('system_settings').select('key, value, description, is_public, updated_at').order('key');
    if (error) return toastError(error);
    const rows = data.filter((s) => !HIDDEN.has(s.key));
    fill(setBox, table(['Tetapan', 'Nilai', 'Dikemas kini', ''], rows.map((s) => {
      const def = EDITABLE[s.key];
      let input = null;
      if (def?.type === 'boolean') input = h('input', { type: 'checkbox', checked: s.value === true, 'aria-label': def.label });
      else if (def?.type === 'url') input = h('input', { type: 'url', value: typeof s.value === 'string' ? s.value : '', 'aria-label': def.label });
      else if (def?.type === 'list') { input = h('textarea', { rows: 3, 'aria-label': def.label }); input.value = Array.isArray(s.value) ? s.value.join('\n') : ''; }
      return h('tr', {},
        h('td', {}, h('strong', {}, def?.label ?? s.key), h('div', { class: 'small muted' }, s.description)),
        h('td', {}, input ?? h('code', {}, JSON.stringify(s.value))),
        h('td', { class: 'small' }, fmtDateTime(s.updated_at)),
        h('td', {}, input ? h('button', { type: 'button', class: 'button button-small', onclick: async (e) => {
          let value;
          if (def.type === 'boolean') value = input.checked;
          else if (def.type === 'url') {
            value = input.value.trim();
            if (!/^https?:\/\/[^\s/]+$/.test(value)) return toast('URL tidak sah (tanpa garis miring di hujung).', 'error');
          } else {
            value = input.value.split('\n').map((x) => x.trim()).filter(Boolean);
            if (value.some((x) => !/^https:\/\/[^\s/]+$/.test(x))) return toast('Setiap asal mesti bermula https:// tanpa laluan.', 'error');
          }
          await busy(e.currentTarget, async () => {
            const { error: err } = await client.from('system_settings').update({ value }).eq('key', s.key);
            if (err) return toastError(err);
            toast('Tetapan disimpan.');
            loadSettings();
          });
        } }, 'Simpan') : null));
    })), h('p', { class: 'small muted' }, 'Token webhook BCL dan rahsia lain tidak dipaparkan di sini.'));
  }

  loadPlans();
  loadSettings();
})();
