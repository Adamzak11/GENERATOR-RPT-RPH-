// Webhook BCL: terima notifikasi, SAHKAN SEMULA dengan API BCL, kemudian aktifkan PRO.
// URL: /functions/v1/bcl-webhook?token=<bcl_webhook_token>
// BCL menghantar setiap acara SEKALI sahaja dan tidak mencuba semula; respons 2xx = diterima.

import { json, readBody, safeEqual, HttpError } from '../_shared/http.ts';
import { Db, DbError } from '../_shared/db.ts';
import { ORDER_RE, unpaidReasons, applyArgs, type FetchResult } from '../_shared/bcl.ts';

export interface WebhookDeps {
  db: Db;
  fetchTxn: (order: string) => Promise<FetchResult>;
}

let cachedToken: { value: string; at: number } | null = null;

async function webhookToken(db: Db): Promise<string> {
  if (cachedToken && Date.now() - cachedToken.at < 60_000) return cachedToken.value;
  const v = await db.setting<string>('bcl_webhook_token');
  const value = typeof v === 'string' && v.length >= 32 ? v : '';
  cachedToken = { value, at: Date.now() };
  return value;
}

export function resetTokenCache() {
  cachedToken = null;
}

export function createWebhookHandler(deps: WebhookDeps) {
  return async (req: Request): Promise<Response> => {
    try {
      if (req.method !== 'POST') return json({ error: 'Kaedah tidak dibenarkan.' }, 405, { Allow: 'POST' });

      const expected = await webhookToken(deps.db);
      const given = new URL(req.url).searchParams.get('token') ?? '';
      if (!expected) return json({ error: 'Webhook belum dikonfigurasi.' }, 503);
      if (!safeEqual(given, expected)) return json({ error: 'Tidak dibenarkan.' }, 401);

      let body: Record<string, unknown>;
      try {
        body = JSON.parse(await readBody(req));
      } catch (e) {
        if (e instanceof HttpError) throw e;
        return json({ error: 'JSON tidak sah.' }, 400);
      }
      if (!body || typeof body !== 'object' || Array.isArray(body)) return json({ error: 'Format tidak sah.' }, 400);
      const data = (body.data && typeof body.data === 'object') ? body.data as Record<string, unknown> : {};
      const main = (data.main_data && typeof data.main_data === 'object') ? data.main_data as Record<string, unknown> : {};
      const order = String(main.order_number ?? data.record_id ?? '');
      const event = String(body.event ?? 'unknown').slice(0, 60).replace(/[^A-Za-z0-9_.:-]/g, '_') || 'unknown';
      if (!ORDER_RE.test(order)) return json({ error: 'Nombor pesanan tidak sah.' }, 400);

      // 1) Rekod acara (idempotensi: dedupe_key unik).
      const inserted = await deps.db.insert<{ id: string }>('webhook_events', {
        provider: 'bcl', event_type: event, external_id: order, dedupe_key: `${event}:${order}`, payload: body,
      }, { onConflict: 'dedupe_key', ignoreDuplicates: true });
      if (!inserted.length) return json({ result: 'duplicate' });
      const eventId = inserted[0].id;
      const finish = (outcome: string, message = '', paymentId: string | null = null) =>
        deps.db.update('webhook_events', `id=eq.${eventId}`, {
          outcome, error_message: message.slice(0, 2000), payment_id: paymentId, processed_at: new Date().toISOString(),
        });

      if (/fail|submit/i.test(event)) {
        await finish('ignored', 'Acara bukan bayaran berjaya.');
        return json({ result: 'ignored' });
      }

      // 2) Sahkan semula dengan API BCL — JANGAN percaya data webhook.
      const fetched = await deps.fetchTxn(order);
      if (!fetched.ok) {
        await finish(fetched.status === 503 ? 'needs_review' : 'error', fetched.message);
        return json({ result: 'not_verified' });
      }
      const reasons = unpaidReasons(fetched.txn);
      if (reasons.length) {
        await finish('ignored', reasons.join(' '));
        return json({ result: 'not_paid' });
      }

      // 3) Padankan & aktifkan (pangkalan data menyemak jumlah, borang, e-mel dan pendua).
      const result = await deps.db.rpc<{ result: string; payment_id?: string; reasons?: string[] }>(
        'apply_bcl_payment', applyArgs(fetched.txn, null));
      const outcome = result.result === 'processed' ? 'processed'
        : result.result === 'already_processed' ? 'duplicate'
        : result.result === 'rejected' ? 'rejected' : 'needs_review';
      await finish(outcome, (result.reasons ?? []).join(' '), result.payment_id ?? null);
      return json({ result: result.result });
    } catch (e) {
      if (e instanceof HttpError) return json({ error: e.message }, e.status);
      console.error('bcl-webhook', e instanceof DbError ? `${e.status} ${e.message}` : e);
      return json({ error: 'Ralat dalaman.' }, 500);
    }
  };
}
