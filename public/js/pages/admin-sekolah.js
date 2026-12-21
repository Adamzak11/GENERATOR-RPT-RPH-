// Admin — sekolah: sahkan atau tolak sekolah yang ditambah oleh guru.
import { h, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { toast, toastError, table, emptyState, loading } from '../core/ui.js';
import { fmtDateTime } from '../core/format.js';
import { statusBadge } from '../core/admin-tools.js';

(async () => {
  const { ctx, main } = await mountPage({ active: 'sekolah', title: 'Sekolah', area: 'admin', adminRoles: ['super_admin', 'support'] });
  const { client } = ctx;
  const statusSel = h('select', { id: 'sek-status' },
    [['menunggu', 'Menunggu'], ['disahkan', 'Disahkan'], ['ditolak', 'Ditolak'], ['', 'Semua']].map(([v, l]) => h('option', { value: v }, l)));
  const box = h('div');
  append(main,
    h('p', { class: 'muted' }, 'Semak kod sekolah dengan senarai rasmi KPM sebelum mengesahkan. Keahlian sekolah tidak berkongsi dokumen antara guru.'),
    h('div', { class: 'field' }, h('label', { for: 'sek-status' }, 'Status'), statusSel), box);
  statusSel.addEventListener('change', load);

  async function load() {
    loading(box);
    let q = client.from('schools').select('id, school_code, name, state, district, status, created_at, school_members(count)').order('created_at', { ascending: false }).limit(200);
    if (statusSel.value) q = q.eq('status', statusSel.value);
    const { data, error } = await q;
    if (error) return toastError(error);
    fill(box, data.length ? table(['Kod', 'Nama', 'Negeri / daerah', 'Ahli', 'Status', 'Ditambah', 'Tindakan'], data.map((s) => h('tr', {},
      h('td', {}, s.school_code), h('td', {}, s.name), h('td', { class: 'small' }, `${s.state}${s.district ? ' / ' + s.district : ''}`),
      h('td', {}, String(s.school_members?.[0]?.count ?? 0)),
      h('td', {}, statusBadge(s.status)), h('td', { class: 'small' }, fmtDateTime(s.created_at)),
      h('td', {}, h('div', { class: 'row' },
        s.status !== 'disahkan' ? h('button', { type: 'button', class: 'button button-small', onclick: () => set(s, 'disahkan') }, 'Sahkan') : null,
        s.status !== 'ditolak' ? h('button', { type: 'button', class: 'button button-small button-danger', onclick: () => set(s, 'ditolak') }, 'Tolak') : null)))))
      : emptyState('Tiada sekolah.'));
  }

  async function set(s, status) {
    const { error } = await client.from('schools').update({ status }).eq('id', s.id);
    if (error) return toastError(error);
    toast(status === 'disahkan' ? 'Sekolah disahkan.' : 'Sekolah ditolak.');
    load();
  }

  load();
})();
