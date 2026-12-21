// Cipta rekod bayaran "pending" dan pulangkan URL borang BCL (e-mel guru diisi awal).
// Status PRO TIDAK berubah di sini — hanya selepas bayaran disahkan dengan API BCL.

import { json, bearer, corsHeaders, HttpError } from '../_shared/http.ts';
import { Db, DbError } from '../_shared/db.ts';

export interface CheckoutDeps {
  db: Db;
}

interface Plan { id: string; price_sen: number; bcl_form_url: string | null; is_active: boolean }
interface Profile { email: string; full_name: string; is_suspended: boolean }

export function createCheckoutHandler(deps: CheckoutDeps) {
  return async (req: Request): Promise<Response> => {
    let cors: Record<string, string> = {};
    try {
      cors = corsHeaders(req.headers.get('origin'), await deps.db.allowedOrigins());
      if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
      if (req.method !== 'POST') return json({ error: 'Kaedah tidak dibenarkan.' }, 405, cors);

      const jwt = bearer(req);
      const user = jwt ? await deps.db.getUser(jwt) : null;
      if (!user) return json({ error: 'Sila log masuk semula.' }, 401, cors);

      const [profile] = await deps.db.select<Profile>('profiles', `select=email,full_name,is_suspended&id=eq.${user.id}`);
      if (!profile) return json({ error: 'Profil tidak dijumpai.' }, 404, cors);
      if (profile.is_suspended) return json({ error: 'Akaun anda digantung. Sila hubungi admin.' }, 403, cors);

      const [plan] = await deps.db.select<Plan>('subscription_plans', 'select=id,price_sen,bcl_form_url,is_active&code=eq.pro');
      if (!plan || !plan.is_active || !plan.bcl_form_url) {
        return json({ error: 'Pembayaran PRO belum dibuka. Sila cuba kemudian.' }, 503, cors);
      }

      const hourAgo = new Date(Date.now() - 3600_000).toISOString();
      const recent = await deps.db.select<{ id: string; reference: string; created_at: string }>('payments',
        `select=id,reference,created_at&user_id=eq.${user.id}&created_at=gte.${encodeURIComponent(hourAgo)}&order=created_at.desc`);
      if (recent.length >= 10) return json({ error: 'Terlalu banyak cubaan. Cuba lagi selepas sejam.' }, 429, cors);

      // Guna semula rekod pending terkini (< 30 minit) supaya tiada rekod bertindih.
      const thirtyMin = Date.now() - 30 * 60_000;
      const pending = await deps.db.select<{ id: string; reference: string; created_at: string }>('payments',
        `select=id,reference,created_at&user_id=eq.${user.id}&plan_id=eq.${plan.id}&status=eq.pending&bcl_order_number=is.null&order=created_at.desc&limit=1`);
      let payment = pending.find((p) => Date.parse(p.created_at) > thirtyMin);
      if (!payment) {
        const [created] = await deps.db.insert<{ id: string; reference: string; created_at: string }>('payments', {
          user_id: user.id, plan_id: plan.id, amount_sen: plan.price_sen, payer_email: profile.email.toLowerCase(),
        });
        payment = created;
      }

      const url = new URL(plan.bcl_form_url);
      if (profile.full_name) url.searchParams.set('name', profile.full_name.slice(0, 100));
      url.searchParams.set('email', profile.email);
      return json({ url: url.toString(), payment_id: payment.id, reference: payment.reference }, 200, cors);
    } catch (e) {
      if (e instanceof HttpError) return json({ error: e.message }, e.status, cors);
      console.error('create-checkout', e instanceof DbError ? `${e.status} ${e.message}` : e);
      return json({ error: 'Ralat dalaman. Sila cuba lagi.' }, 500, cors);
    }
  };
}
