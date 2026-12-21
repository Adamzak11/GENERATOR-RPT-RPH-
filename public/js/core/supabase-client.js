// Sambungan Supabase (satu contoh untuk seluruh halaman).
// Hanya kunci PUBLISHABLE digunakan — keselamatan data dikuatkuasakan oleh RLS dalam pangkalan data.
import { SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY } from '../config.js';
import { checkConfig } from './config-guard.js';

let client = null;

export const config = checkConfig({ url: SUPABASE_URL, key: SUPABASE_PUBLISHABLE_KEY });

export function getClient() {
  if (client) return client;
  if (!config.configured) return null;
  if (!window.supabase?.createClient) throw new Error('Pustaka Supabase tidak dimuatkan.');
  client = window.supabase.createClient(config.supabaseUrl, config.supabaseKey, {
    auth: {
      flowType: 'pkce',
      persistSession: true,
      autoRefreshToken: true,
      detectSessionInUrl: true,
    },
  });
  return client;
}

export function functionsUrl(name) {
  return `${config.supabaseUrl}/functions/v1/${name}`;
}

/** Panggil Edge Function dengan token sesi pengguna. */
export async function callFunction(client, name, body) {
  const { data: { session } } = await client.auth.getSession();
  const res = await fetch(functionsUrl(name), {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${session.access_token}` },
    body: JSON.stringify(body ?? {}),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(json.error || `Ralat ${res.status}`);
  return json;
}
