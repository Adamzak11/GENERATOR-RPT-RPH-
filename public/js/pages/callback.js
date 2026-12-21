// Halaman kembali selepas Google / pautan e-mel. Pustaka Supabase menukar ?code= kepada sesi (PKCE).
import { h, param, fill } from '../core/dom.js';
import { getClient } from '../core/supabase-client.js';
import { safeNext } from '../core/session.js';

const root = document.getElementById('app');

function fail(message) {
  fill(root, h('main', { class: 'auth-wrap' },
    h('div', { class: 'auth-card' },
      h('h1', {}, 'Log masuk tidak berjaya'),
      h('div', { class: 'alert alert-error', role: 'alert' }, message),
      h('a', { class: 'button button-block', href: '/log-masuk.html' }, 'Cuba lagi'))));
}

(async () => {
  const urlError = param('error_description') || param('error');
  if (urlError) {
    fail(/expired|invalid/i.test(urlError)
      ? 'Pautan log masuk telah tamat tempoh atau telah digunakan. Sila minta pautan baharu.'
      : 'Log masuk dibatalkan atau ditolak.');
    return;
  }
  const client = getClient();
  if (!client) return fail('Aplikasi belum dikonfigurasi.');

  const code = param('code');
  let { data: { session } } = await client.auth.getSession();
  if (!session && code) {
    const { data, error } = await client.auth.exchangeCodeForSession(code);
    if (error) {
      return fail(/verifier|code challenge/i.test(error.message || '')
        ? 'Sila buka pautan log masuk dalam pelayar dan peranti yang SAMA tempat anda memintanya, atau minta pautan baharu.'
        : 'Pautan log masuk tidak sah atau telah tamat tempoh. Sila minta pautan baharu.');
    }
    session = data.session;
  }
  if (!session) return fail('Sesi tidak dapat diwujudkan. Sila cuba lagi.');

  const next = safeNext(sessionStorage.getItem('rpt_next') || '/app/');
  sessionStorage.removeItem('rpt_next');
  location.replace(next);
})();
