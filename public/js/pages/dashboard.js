// Dashboard guru.
import { h, param, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { fmtDate, fmtDateTime, KATEGORI } from '../core/format.js';
import { toastError } from '../core/ui.js';
import { quotaBlock } from '../core/widgets.js';

(async () => {
  const { ctx, main } = await mountPage({ active: 'dashboard', title: 'Dashboard' });
  const { client, profile } = ctx;
  if (param('akses') === 'ditolak') {
    append(main, h('div', { class: 'alert alert-warn', role: 'alert' }, 'Anda tiada akses ke halaman admin.'));
  }
  append(main, h('p', { class: 'lead' }, `Selamat datang${profile.full_name ? ', ' + profile.full_name : ''}.`));
  if (!profile.full_name) {
    append(main, h('div', { class: 'alert alert-info' }, 'Lengkapkan nama anda di ', h('a', { href: '/app/profil.html' }, 'Profil Saya'),
      ' supaya nama dipaparkan pada dokumen yang dieksport.'));
  }

  try {
    const [subRes, rptRes, rphRes] = await Promise.all([
      client.rpc('my_subscription'),
      client.from('rpt_documents').select('id, title, education_category, year_level, updated_at, subjects(name)')
        .order('updated_at', { ascending: false }).limit(5),
      client.from('rph_documents').select('id, title, lesson_date, subjects(name)')
        .order('lesson_date', { ascending: false }).limit(5),
    ]);
    if (subRes.error) throw subRes.error;
    if (rptRes.error) throw rptRes.error;
    if (rphRes.error) throw rphRes.error;
    const sub = subRes.data;

    append(main,
      h('div', { class: 'row' },
        h('a', { class: 'button', href: '/app/jana-rpt.html' }, '+ Jana RPT'),
        h('a', { class: 'button', href: '/app/jana-rph.html' }, '+ Jana RPH')),
      h('div', { class: 'grid-2' },
        h('section', { class: 'panel', 'aria-labelledby': 'h-plan' },
          h('h2', { id: 'h-plan' }, 'Pelan anda: ', sub.is_pro ? 'PRO' : 'PERCUMA'),
          sub.is_pro ? h('p', {}, `PRO aktif sehingga ${fmtDateTime(sub.pro_expires_at)}.`)
            : h('p', {}, 'Naik taraf ke PRO (RM15 / 12 bulan) untuk kuota lebih tinggi. ',
              h('a', { href: '/app/langganan.html' }, 'Lihat langganan')),
          quotaBlock(sub)),
        h('section', { class: 'panel', 'aria-labelledby': 'h-rpt' },
          h('h2', { id: 'h-rpt' }, 'RPT terkini'),
          rptRes.data.length ? h('ul', { class: 'list-plain' }, rptRes.data.map((r) => h('li', { class: 'doc-list-item' },
            h('a', { href: `/app/rpt-edit.html?id=${r.id}` }, r.title),
            h('span', { class: 'small muted' }, `${r.subjects?.name ?? ''} · ${KATEGORI[r.education_category]} T${r.year_level}`))))
            : h('p', { class: 'muted' }, 'Belum ada RPT.'),
          h('p', {}, h('a', { href: '/app/rpt.html' }, 'Semua RPT →'))),
        h('section', { class: 'panel', 'aria-labelledby': 'h-rph' },
          h('h2', { id: 'h-rph' }, 'RPH terkini'),
          rphRes.data.length ? h('ul', { class: 'list-plain' }, rphRes.data.map((r) => h('li', { class: 'doc-list-item' },
            h('a', { href: `/app/rph-edit.html?id=${r.id}` }, r.title),
            h('span', { class: 'small muted' }, `${fmtDate(r.lesson_date)} · ${r.subjects?.name ?? ''}`))))
            : h('p', { class: 'muted' }, 'Belum ada RPH.'),
          h('p', {}, h('a', { href: '/app/rph.html' }, 'Semua RPH →')))));
  } catch (e) {
    toastError(e);
  }
})();
