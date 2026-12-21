// Halaman selepas BCL. PENTING: halaman ini BUKAN bukti bayaran.
// PRO hanya diaktifkan oleh pelayan selepas transaksi disahkan dengan API BCL.
import { h, fill } from '../core/dom.js';
import { getClient } from '../core/supabase-client.js';
import { currentSession } from '../core/session.js';
import { fmtDateTime } from '../core/format.js';

const root = document.getElementById('app');

function view(title, body, kind = 'info') {
  fill(root, h('main', { class: 'auth-wrap' }, h('div', { class: 'auth-card' },
    h('h1', {}, title), h('div', { class: `alert alert-${kind}`, role: 'status' }, body),
    h('a', { class: 'button button-block', href: '/app/langganan.html' }, 'Ke Langganan Saya'))));
}

(async () => {
  const { session } = await currentSession();
  if (!session) return view('Terima kasih', 'Sila log masuk untuk melihat status langganan anda.');
  const client = getClient();
  view('Mengesahkan bayaran…', 'Kami sedang menunggu pengesahan daripada BCL. Ini biasanya mengambil masa kurang daripada seminit.');
  for (let i = 0; i < 20; i++) {
    const { data } = await client.rpc('my_subscription');
    if (data?.is_pro && new Date(data.pro_expires_at) > new Date(Date.now() + 300 * 24 * 3600 * 1000)) {
      return view('Bayaran berjaya', `PRO anda aktif sehingga ${fmtDateTime(data.pro_expires_at)}. Terima kasih!`, 'ok');
    }
    await new Promise((r) => setTimeout(r, 3000));
  }
  view('Masih menunggu', 'Pengesahan belum diterima. Jika anda telah membayar, buka Langganan Saya dan masukkan nombor pesanan BCL untuk semakan.', 'warn');
})();
