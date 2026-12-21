// Log masuk: Google atau pautan e-mel (Magic Link). TIADA kata laluan.
import { h, param, fill } from '../core/dom.js';
import { getClient, config } from '../core/supabase-client.js';
import { currentSession, safeNext } from '../core/session.js';
import { friendlyError } from '../core/errors.js';

const root = document.getElementById('app');
const next = safeNext(param('next') || '/app/');
const callbackUrl = `${location.origin}/auth/callback.html`;

function render(state = {}) {
  const msg = state.message
    ? h('div', { class: `alert alert-${state.kind || 'info'}`, role: state.kind === 'error' ? 'alert' : 'status' }, state.message)
    : null;
  const emailInput = h('input', { type: 'email', id: 'email', name: 'email', required: true, autocomplete: 'email',
    placeholder: 'nama@moe.gov.my', maxlength: 254, value: state.email || '' });
  const form = h('form', { class: 'form', novalidate: false, onsubmit: onEmail },
    h('div', { class: 'field' }, h('label', { for: 'email' }, 'E-mel'), emailInput),
    h('button', { type: 'submit', class: 'button button-block', id: 'btn-email' }, 'Hantar pautan log masuk'));

  fill(root, h('main', { class: 'auth-wrap' },
    h('div', { class: 'auth-card' },
      h('a', { class: 'brand', href: '/' }, 'RPT & RPH Generator ', h('span', {}, '2027')),
      h('h1', { class: 'auth-title' }, 'Log masuk'),
      h('p', { class: 'muted' }, 'Tiada kata laluan diperlukan. Pilih salah satu cara di bawah.'),
      param('keluar') ? h('div', { class: 'alert alert-ok', role: 'status' }, 'Anda telah log keluar.') : null,
      !config.configured ? h('div', { class: 'alert alert-error', role: 'alert' },
        config.errors.length ? 'Ralat konfigurasi: ' + config.errors.join(' ') : 'Aplikasi belum disambungkan ke pelayan.') : null,
      msg,
      h('button', { type: 'button', class: 'button button-google', id: 'btn-google', onclick: onGoogle, disabled: !config.configured },
        'Log masuk dengan Google'),
      h('div', { class: 'divider' }, 'atau'),
      form,
      h('p', { class: 'small muted' },
        'Kami akan menghantar pautan log masuk ke e-mel anda. Buka pautan itu dalam pelayar yang SAMA. Pautan sah selama 15 minit.'),
      h('p', { class: 'small muted' }, 'Dengan log masuk, anda bersetuju dengan ',
        h('a', { href: '/terma.html' }, 'Terma'), ' dan ', h('a', { href: '/privasi.html' }, 'Notis Privasi'), '.'))));
}

async function onGoogle(e) {
  const btn = e.currentTarget;
  btn.disabled = true;
  sessionStorage.setItem('rpt_next', next);
  const { error } = await getClient().auth.signInWithOAuth({ provider: 'google', options: { redirectTo: callbackUrl } });
  if (error) {
    btn.disabled = false;
    render({ message: friendlyError(error), kind: 'error' });
  }
}

async function onEmail(e) {
  e.preventDefault();
  const form = e.currentTarget;
  if (!form.reportValidity()) return;
  const email = form.elements.email.value.trim().toLowerCase();
  const btn = form.querySelector('#btn-email');
  btn.disabled = true;
  btn.textContent = 'Menghantar…';
  sessionStorage.setItem('rpt_next', next);
  const { error } = await getClient().auth.signInWithOtp({
    email, options: { emailRedirectTo: callbackUrl, shouldCreateUser: true },
  });
  if (error) {
    const rate = /rate|seconds|too many/i.test(error.message || '');
    render({ email, kind: 'error',
      message: rate ? 'Terlalu banyak permintaan. Sila tunggu seminit sebelum mencuba lagi.' : friendlyError(error) });
    return;
  }
  render({ email, kind: 'ok',
    message: `Pautan log masuk telah dihantar ke ${email}. Semak peti masuk (dan folder spam), kemudian klik pautan itu.` });
}

(async () => {
  if (config.configured) {
    const { session } = await currentSession();
    if (session) {
      location.replace(next);
      return;
    }
  }
  render();
})();
