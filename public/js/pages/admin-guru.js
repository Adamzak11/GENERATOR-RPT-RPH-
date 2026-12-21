// Admin — guru: cari, beri PRO manual, gantung/aktifkan, tetapkan peranan admin.
// Admin TIDAK boleh membaca kandungan RPT/RPH guru (hanya bilangan).
import { h, clear, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, formDialog, confirmDialog, table, badge, emptyState, loading } from '../core/ui.js';
import { fmtDate, fmtDateTime } from '../core/format.js';

const PERANAN = { super_admin: 'Super admin', curriculum_admin: 'Admin kurikulum', support: 'Sokongan' };
const PAGE = 50;

(async () => {
  const { ctx, main } = await mountPage({ active: 'guru', title: 'Guru', area: 'admin', adminRoles: ['super_admin', 'support'] });
  const { client } = ctx;
  const isSuper = ctx.adminRole === 'super_admin';
  const q = h('input', { type: 'search', id: 'cari-guru', maxlength: 100, placeholder: 'E-mel atau nama' });
  const box = h('div');
  let page = 0;
  append(main, h('form', { class: 'form-inline', role: 'search', onsubmit: (e) => { e.preventDefault(); page = 0; load(); } },
    h('div', { class: 'field' }, h('label', { for: 'cari-guru' }, 'Cari guru'), q),
    h('button', { type: 'submit', class: 'button' }, 'Cari')), box);

  async function load() {
    loading(box);
    const { data, error } = await client.rpc('admin_list_teachers', { p_search: q.value.trim(), p_limit: PAGE + 1, p_offset: page * PAGE });
    if (error) return toastError(error);
    const rows = data.slice(0, PAGE);
    clear(box);
    if (!rows.length) return append(box, emptyState('Tiada guru dijumpai.'));
    append(box, table(['Guru', 'Langganan', 'Dokumen', 'Sekolah', 'Daftar', 'Tindakan'], rows.map((t) => h('tr', {},
      h('td', {}, h('strong', {}, t.full_name || '—'), h('div', { class: 'small' }, t.email),
        t.admin_role ? badge(PERANAN[t.admin_role], 'info') : null, t.is_suspended ? badge('Digantung', 'err') : null),
      h('td', {}, t.is_pro ? badge('PRO', 'ok') : badge('PERCUMA', 'neutral'),
        t.pro_expires_at ? h('div', { class: 'small muted' }, `${t.is_pro ? 'Tamat' : 'Tamat pada'} ${fmtDate(t.pro_expires_at.slice(0, 10))}`) : null),
      h('td', { class: 'small' }, `RPT ${t.rpt_count} · RPH ${t.rph_count}`),
      h('td', { class: 'small' }, t.schools || '—'),
      h('td', { class: 'small' }, fmtDateTime(t.created_at)),
      h('td', {},
        h('div', { class: 'row' },
          isSuper ? h('button', { type: 'button', class: 'button button-small', onclick: () => grantPro(t) }, 'Beri PRO') : null,
          t.id !== ctx.user.id ? h('button', { type: 'button', class: `button button-small ${t.is_suspended ? 'button-secondary' : 'button-danger'}`,
            onclick: () => suspend(t) }, t.is_suspended ? 'Aktifkan' : 'Gantung') : null,
          isSuper && t.id !== ctx.user.id ? h('button', { type: 'button', class: 'button button-small button-secondary', onclick: () => setRole(t) }, 'Peranan') : null))))),
    h('div', { class: 'row' },
      page > 0 ? h('button', { type: 'button', class: 'button button-secondary', onclick: () => { page--; load(); } }, '← Sebelumnya') : null,
      data.length > PAGE ? h('button', { type: 'button', class: 'button button-secondary', onclick: () => { page++; load(); } }, 'Seterusnya →') : null));
  }

  async function grantPro(t) {
    const v = await formDialog({ title: `Beri PRO — ${t.email}`,
      intro: 'Gunakan hanya untuk kes yang disahkan (contoh: bayaran bermasalah yang telah disemak). Tindakan direkod dalam log audit.',
      fields: [{ name: 'months', label: 'Bilangan bulan (1–24)', type: 'number', min: 1, max: 24, value: 12, required: true },
        { name: 'notes', label: 'Sebab', type: 'textarea', required: true, maxlength: 1000 }], submitText: 'Beri PRO' });
    if (!v) return;
    const { data, error } = await client.rpc('admin_grant_pro', { p_user: t.id, p_months: Number(v.months), p_notes: v.notes });
    if (error) return toastError(error);
    toast(`PRO aktif sehingga ${fmtDateTime(data)}.`);
    load();
  }

  async function suspend(t) {
    const v = await formDialog({ title: t.is_suspended ? `Aktifkan semula — ${t.email}` : `Gantung akaun — ${t.email}`,
      intro: t.is_suspended ? 'Guru boleh mencipta dan mengubah dokumen semula.' : 'Guru masih boleh melihat dokumen sendiri tetapi tidak boleh mencipta atau mengubahnya.',
      fields: [{ name: 'reason', label: 'Sebab', type: 'textarea', required: true, maxlength: 1000 }],
      submitText: t.is_suspended ? 'Aktifkan' : 'Gantung' });
    if (!v) return;
    const { error } = await client.rpc('admin_set_suspended', { p_user: t.id, p_suspended: !t.is_suspended, p_reason: v.reason });
    if (error) return toastError(error);
    toast('Status akaun dikemas kini.');
    load();
  }

  async function setRole(t) {
    const v = await formDialog({ title: `Peranan admin — ${t.email}`, submitText: 'Simpan',
      fields: [{ name: 'role', label: 'Peranan', value: t.admin_role ?? '',
        options: [{ value: '', label: '— Bukan admin —' }, ...Object.entries(PERANAN).map(([value, label]) => ({ value, label }))] }] });
    if (!v) return;
    if (v.role === 'super_admin' && !await confirmDialog({ title: 'Beri akses super admin?', danger: true, confirmText: 'Ya',
      message: 'Super admin boleh mengurus semua guru, bayaran, pelan dan tetapan sistem.' })) return;
    const { error } = await client.rpc('admin_set_role', { p_user: t.id, p_role: v.role || null });
    if (error) return toastError(error);
    toast('Peranan dikemas kini.');
    load();
  }

  load();
})();
