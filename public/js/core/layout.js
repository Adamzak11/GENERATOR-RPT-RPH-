// Susun atur aplikasi: kepala, navigasi guru / admin, kandungan utama.
import { h, fill, append } from './dom.js';
import { requireSession, signOut } from './session.js';
import { friendlyError } from './errors.js';

export const TEACHER_NAV = [
  ['dashboard', 'Dashboard', '/app/'],
  ['rpt', 'RPT Saya', '/app/rpt.html'],
  ['rph', 'RPH Saya', '/app/rph.html'],
  ['jana-rpt', 'Jana RPT', '/app/jana-rpt.html'],
  ['jana-rph', 'Jana RPH', '/app/jana-rph.html'],
  ['langganan', 'Langganan Saya', '/app/langganan.html'],
  ['profil', 'Profil Saya', '/app/profil.html'],
];

export const ADMIN_NAV = [
  ['admin', 'Ringkasan', '/admin/', null],
  ['guru', 'Guru', '/admin/guru.html', ['super_admin', 'support']],
  ['bayaran', 'Bayaran', '/admin/bayaran.html', ['super_admin', 'support']],
  ['kurikulum', 'Kurikulum', '/admin/kurikulum.html', ['super_admin', 'curriculum_admin']],
  ['kalendar', 'Kalendar', '/admin/kalendar.html', ['super_admin', 'curriculum_admin']],
  ['sekolah', 'Sekolah', '/admin/sekolah.html', ['super_admin', 'support']],
  ['tetapan', 'Pelan & Tetapan', '/admin/tetapan.html', ['super_admin']],
  ['audit', 'Log Audit', '/admin/audit.html', null],
];

/**
 * Bina halaman. Pulangkan { ctx, main } di mana ctx = { client, user, profile, adminRole }.
 * @param {{ active: string, title: string, area?: 'app'|'admin', adminRoles?: string[] }} opts
 */
export async function mountPage({ active, title, area = 'app', adminRoles }) {
  const root = document.getElementById('app');
  let ctx;
  try {
    ctx = await requireSession(area === 'admin'
      ? { adminRoles: adminRoles ?? ['super_admin', 'curriculum_admin', 'support'] } : {});
  } catch (e) {
    fill(root, h('main', { class: 'container main' }, h('div', { class: 'alert alert-error' }, friendlyError(e))));
    throw e;
  }
  document.title = `${title} — RPT & RPH Generator 2027`;

  const nav = area === 'admin'
    ? ADMIN_NAV.filter(([, , , roles]) => !roles || roles.includes(ctx.adminRole))
    : TEACHER_NAV;

  const main = h('main', { id: 'kandungan', class: 'container main', tabindex: '-1' });
  const isPro = ctx.profile.pro_expires_at && new Date(ctx.profile.pro_expires_at) > new Date();

  fill(root, 
    h('a', { class: 'skip-link', href: '#kandungan' }, 'Langkau ke kandungan'),
    h('header', { class: 'app-header' },
      h('div', { class: 'container header-inner' },
        h('a', { class: 'brand', href: area === 'admin' ? '/admin/' : '/app/' },
          'RPT & RPH ', h('span', {}, '2027'), area === 'admin' ? h('span', { class: 'brand-tag' }, 'Admin') : null),
        h('div', { class: 'user-box' },
          h('span', { class: 'user-email', title: ctx.profile.email }, ctx.profile.full_name || ctx.profile.email),
          area === 'app' ? h('span', { class: `badge ${isPro ? 'badge-ok' : 'badge-neutral'}` }, isPro ? 'PRO' : 'PERCUMA') : null,
          ctx.adminRole && area === 'app' ? h('a', { class: 'link-small', href: '/admin/' }, 'Admin') : null,
          area === 'admin' ? h('a', { class: 'link-small', href: '/app/' }, 'Ke aplikasi guru') : null,
          h('button', { type: 'button', class: 'button button-small button-secondary', onclick: signOut }, 'Log keluar'))),
      h('nav', { class: 'app-nav', 'aria-label': area === 'admin' ? 'Navigasi admin' : 'Navigasi utama' },
        h('div', { class: 'container' },
          h('ul', {}, nav.map(([key, label, href]) => h('li', {},
            h('a', { href, 'aria-current': key === active ? 'page' : null, class: key === active ? 'active' : null }, label))))))),
    ctx.profile.is_suspended
      ? h('div', { class: 'banner banner-error', role: 'alert' },
        'Akaun anda telah digantung. Anda boleh melihat dokumen tetapi tidak boleh mencipta atau mengubahnya. Sila hubungi admin.')
      : null,
    main,
    h('footer', { class: 'site-footer' },
      h('div', { class: 'container' },
        h('p', {}, 'Kandungan kurikulum rasmi adalah hak milik Kementerian Pendidikan Malaysia. ',
          h('a', { href: '/privasi.html' }, 'Privasi'), ' · ', h('a', { href: '/terma.html' }, 'Terma')))),
  );
  append(main, h('h1', {}, title));
  return { ctx, main };
}
