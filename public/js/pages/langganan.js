// Langganan Saya: status pelan, kuota, bayaran PRO melalui BCL dan sejarah bayaran.
import { h, fill, append } from '../core/dom.js';
import { mountPage } from '../core/layout.js';
import { field, toast, toastError, busy, table, badge, emptyState } from '../core/ui.js';
import { fmtDateTime, fmtRM, STATUS_BAYARAN } from '../core/format.js';
import { quotaBlock } from '../core/widgets.js';
import { callFunction } from '../core/supabase-client.js';
import { friendlyError } from '../core/errors.js';

(async () => {
  const { ctx, main } = await mountPage({ active: 'langganan', title: 'Langganan Saya' });
  const { client } = ctx;
  const statusBox = h('div');
  const historyBox = h('div');
  append(main, statusBox, historyBox);

  async function load() {
    const [{ data: sub, error }, { data: plans }, { data: pays, error: e2 }] = await Promise.all([
      client.rpc('my_subscription'),
      client.from('subscription_plans').select('code, name, price_sen, duration_months, rpt_quota, rph_quota, daily_doc_limit, is_active, bcl_form_url'),
      client.from('payments').select('id, status, amount_sen, bcl_order_number, paid_at, created_at, review_notes').order('created_at', { ascending: false }).limit(20),
    ]);
    if (error || e2) return toastError(error || e2);
    const pro = plans.find((p) => p.code === 'pro');
    const free = plans.find((p) => p.code === 'free');
    const payOpen = Boolean(pro?.is_active && pro?.bcl_form_url);

    fill(statusBox, 
      h('div', { class: 'grid-2' },
        h('section', { class: 'panel' },
          h('h2', {}, 'Pelan semasa: ', sub.is_pro ? badge('PRO', 'ok') : badge('PERCUMA', 'neutral')),
          sub.is_pro ? h('p', {}, `PRO aktif sehingga `, h('strong', {}, fmtDateTime(sub.pro_expires_at)), '.')
            : sub.pro_expires_at ? h('p', {}, `PRO anda tamat pada ${fmtDateTime(sub.pro_expires_at)}. Akaun kini kembali ke PERCUMA.`)
              : h('p', {}, 'Anda menggunakan pelan PERCUMA.'),
          quotaBlock(sub)),
        h('section', { class: 'panel' },
          h('h2', {}, sub.is_pro ? 'Perbaharui PRO' : 'Naik taraf ke PRO'),
          h('p', { class: 'price' }, fmtRM(pro?.price_sen ?? 1500), h('span', {}, ` / ${pro?.duration_months ?? 12} bulan`)),
          h('ul', {},
            h('li', {}, 'Semua ciri sama seperti PERCUMA — perbezaan hanyalah kuota.'),
            h('li', {}, `Kuota RPT/RPH: ${pro?.rpt_quota ?? 'tiada had'} (tertakluk kepada had harian ${pro?.daily_doc_limit ?? 50} dokumen).`),
            h('li', {}, `PERCUMA: ${free?.rpt_quota ?? '-'} RPT dan ${free?.rph_quota ?? '-'} RPH setahun.`),
            h('li', {}, 'Bayaran sekali. TIADA caj automatik. Perbaharui secara manual bila-bila masa.'),
            h('li', {}, sub.is_pro ? 'Pembaharuan semasa PRO masih aktif akan disambung dari tarikh tamat sedia ada.'
              : 'PRO aktif 12 bulan dari tarikh bayaran berjaya.')),
          h('div', { class: 'alert alert-info small' },
            'Gunakan e-mel yang SAMA dengan akaun ini semasa membayar. E-mel sudah diisi untuk anda.'),
          payOpen
            ? h('button', { type: 'button', class: 'button button-block', id: 'btn-pay', onclick: (e) => pay(e.currentTarget) },
              sub.is_pro ? 'Perbaharui PRO — bayar melalui BCL' : 'Naik taraf ke PRO — bayar melalui BCL')
            : h('div', { class: 'alert alert-warn' }, 'Pembayaran PRO belum dibuka. Sila cuba kemudian.'))));

    const verifyForm = h('form', { class: 'form-inline', onsubmit: async (e) => {
      e.preventDefault();
      const order = e.currentTarget.elements.order.value.trim();
      const btn = e.currentTarget.querySelector('button');
      await busy(btn, async () => {
        try {
          const r = await callFunction(client, 'bcl-verify', { order_number: order });
          if (r.result === 'processed' || r.result === 'already_processed') {
            toast('Bayaran disahkan. PRO anda aktif.');
            setTimeout(() => location.reload(), 800);
          } else if (r.result === 'needs_review') {
            toast('Bayaran dijumpai tetapi perlu disemak oleh admin. Kami akan memprosesnya secepat mungkin.', 'error');
            load();
          } else {
            toast(r.message || 'Bayaran belum berjaya.', 'error');
          }
        } catch (err) {
          toast(friendlyError(err), 'error');
        }
      });
    } },
    field({ name: 'order', label: 'Nombor pesanan BCL (dalam resit/e-mel BCL)', required: true, placeholder: 'cth. LINK-02046',
      maxlength: 60, pattern: '[A-Za-z0-9_-]{3,60}' }),
    h('button', { type: 'submit', class: 'button button-secondary' }, 'Semak bayaran'));

    fill(historyBox, h('section', { class: 'panel' },
      h('h2', {}, 'Sejarah bayaran'),
      pays.length ? table(['Tarikh', 'Jumlah', 'Status', 'No. pesanan BCL', 'Catatan'],
        pays.map((p) => h('tr', {},
          h('td', {}, fmtDateTime(p.paid_at || p.created_at)), h('td', {}, fmtRM(p.amount_sen)),
          h('td', {}, badge(STATUS_BAYARAN[p.status] ?? p.status,
            p.status === 'paid' ? 'ok' : p.status === 'needs_review' ? 'warn' : p.status === 'rejected' ? 'err' : 'neutral')),
          h('td', {}, p.bcl_order_number ?? '—'), h('td', { class: 'small' }, p.review_notes || ''))))
        : emptyState('Belum ada bayaran.'),
      h('h3', {}, 'Sudah bayar tetapi PRO belum aktif?'),
      h('p', { class: 'muted small' }, 'Biasanya PRO aktif dalam masa seminit. Jika tidak, masukkan nombor pesanan BCL untuk semakan segera.'),
      verifyForm));
  }

  async function pay(btn) {
    await busy(btn, async () => {
      try {
        const r = await callFunction(client, 'create-checkout');
        const url = new URL(r.url);
        if (url.protocol !== 'https:' || !/\.bcl\.my$/.test(url.hostname)) throw new Error('URL pembayaran tidak sah.');
        location.assign(url.toString());
      } catch (err) {
        toastError(err);
      }
    });
  }

  await load();
})();
