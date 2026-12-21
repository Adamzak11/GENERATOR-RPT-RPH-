// Semakan manual bayaran BCL (jika webhook terlepas — BCL tidak mencuba semula).
// - Guru: hanya boleh menuntut bayaran yang e-mel pembayarnya sama dengan e-mel akaun sendiri.
// - Admin (super_admin/support): boleh menyemak mana-mana nombor pesanan.

import { json, readBody, bearer, corsHeaders, HttpError } from '../_shared/http.ts';
import { Db, DbError } from '../_shared/db.ts';
import { ORDER_RE, unpaidReasons, applyArgs, type FetchResult } from '../_shared/bcl.ts';

export interface VerifyDeps {
  db: Db;
  fetchTxn: (order: string) => Promise<FetchResult>;
}

const LIMIT_PER_HOUR = 10;

export function createVerifyHandler(deps: VerifyDeps) {
  return async (req: Request): Promise<Response> => {
    let cors: Record<string, string> = {};
    try {
      cors = corsHeaders(req.headers.get('origin'), await deps.db.allowedOrigins());
      if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
      if (req.method !== 'POST') return json({ error: 'Kaedah tidak dibenarkan.' }, 405, cors);

      const jwt = bearer(req);
      const user = jwt ? await deps.db.getUser(jwt) : null;
      if (!user) return json({ error: 'Sila log masuk semula.' }, 401, cors);

      let order = '';
      try {
        order = String((JSON.parse(await readBody(req, 4096)) as { order_number?: unknown }).order_number ?? '').trim().toUpperCase();
      } catch (e) {
        if (e instanceof HttpError) throw e;
      }
      if (!ORDER_RE.test(order)) return json({ error: 'Nombor pesanan tidak sah. Contoh: LINK-02046' }, 400, cors);

      const admin = await deps.db.select<{ role: string }>('admin_users', `select=role&user_id=eq.${user.id}`);
      const isAdmin = admin.some((a) => a.role === 'super_admin' || a.role === 'support');

      if (!isAdmin) {
        const since = new Date(Date.now() - 3600_000).toISOString();
        const recent = await deps.db.select('webhook_events',
          `select=id&event_type=eq.semakan_manual&payload->>requested_by=eq.${user.id}&received_at=gte.${encodeURIComponent(since)}`);
        if (recent.length >= LIMIT_PER_HOUR) {
          return json({ error: 'Terlalu banyak semakan. Cuba lagi selepas sejam.' }, 429, cors);
        }
      }

      const inserted = await deps.db.insert<{ id: string }>('webhook_events', {
        provider: 'bcl', event_type: 'semakan_manual', external_id: order,
        dedupe_key: `manual:${order}:${crypto.randomUUID()}`,
        payload: { requested_by: user.id, order_number: order, as_admin: isAdmin },
      });
      const eventId = inserted[0].id;
      const finish = (outcome: string, message = '', paymentId: string | null = null) =>
        deps.db.update('webhook_events', `id=eq.${eventId}`, {
          outcome, error_message: message.slice(0, 2000), payment_id: paymentId, processed_at: new Date().toISOString(),
        });

      const fetched = await deps.fetchTxn(order);
      if (!fetched.ok) {
        await finish('error', fetched.message);
        return json({ error: fetched.message }, fetched.status === 404 ? 404 : 502, cors);
      }
      const reasons = unpaidReasons(fetched.txn);
      if (reasons.length) {
        await finish('ignored', reasons.join(' '));
        return json({ result: 'not_paid', message: 'Bayaran ini belum berjaya di BCL.' }, 200, cors);
      }

      try {
        const result = await deps.db.rpc<{ result: string; payment_id?: string; reasons?: string[]; pro_expires_at?: string }>(
          'apply_bcl_payment', applyArgs(fetched.txn, isAdmin ? null : user.id));
        await finish(result.result === 'processed' ? 'processed' : result.result === 'already_processed' ? 'duplicate' : 'needs_review',
          (result.reasons ?? []).join(' '), result.payment_id ?? null);
        return json(result, 200, cors);
      } catch (e) {
        if (e instanceof DbError && e.status < 500) {
          await finish('rejected', e.message);
          return json({ error: e.message }, 400, cors);
        }
        throw e;
      }
    } catch (e) {
      if (e instanceof HttpError) return json({ error: e.message }, e.status, cors);
      console.error('bcl-verify', e instanceof DbError ? `${e.status} ${e.message}` : e);
      return json({ error: 'Ralat dalaman. Sila cuba lagi.' }, 500, cors);
    }
  };
}
