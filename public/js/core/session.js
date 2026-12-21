// Sesi log masuk & profil. Halaman yang dilindungi memanggil requireSession().
// NOTA: Semakan di pelayar hanya untuk paparan. Akses sebenar dikawal oleh RLS di pangkalan data.
import { getClient, config } from './supabase-client.js';

const SAFE_NEXT = /^\/(app|admin)\/[A-Za-z0-9._/-]*(\?[A-Za-z0-9=&._%-]*)?$/;

export function safeNext(path) {
  return typeof path === 'string' && SAFE_NEXT.test(path) && !path.includes('//') ? path : '/app/';
}

export async function currentSession() {
  const client = getClient();
  if (!client) return { client: null, session: null };
  const { data } = await client.auth.getSession();
  return { client, session: data.session };
}

/**
 * Pastikan pengguna log masuk. Jika tidak, pergi ke halaman log masuk.
 * @param {{ adminRoles?: string[] }} opts adminRoles: jika diberi, pengguna mesti mempunyai salah satu peranan.
 */
export async function requireSession(opts = {}) {
  if (!config.configured) {
    throw new Error(config.errors.length ? 'Ralat konfigurasi: ' + config.errors.join(' ') : 'Supabase belum dikonfigurasi.');
  }
  const { client, session } = await currentSession();
  if (!session) {
    location.replace(`/log-masuk.html?next=${encodeURIComponent(location.pathname + location.search)}`);
    return new Promise(() => {}); // berhenti di sini
  }
  const uid = session.user.id;
  const [{ data: profile, error: pErr }, { data: adminRow }] = await Promise.all([
    client.from('profiles').select('id, email, full_name, pro_expires_at, is_suspended').eq('id', uid).single(),
    client.from('admin_users').select('role').eq('user_id', uid).maybeSingle(),
  ]);
  if (pErr) throw pErr;
  const adminRole = adminRow?.role ?? null;
  if (opts.adminRoles && !(adminRole && opts.adminRoles.includes(adminRole))) {
    location.replace('/app/?akses=ditolak');
    return new Promise(() => {});
  }
  return { client, session, user: session.user, profile, adminRole };
}

export async function signOut() {
  const client = getClient();
  if (client) await client.auth.signOut().catch(() => {});
  location.replace('/log-masuk.html?keluar=1');
}
