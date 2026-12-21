// Pelayan setempat untuk SEMUA Edge Functions (ujian hujung-ke-hujung sahaja).
// Laluan: /<nama-fungsi>?... → pengendali fungsi itu.
import { createWebhookHandler } from '../bcl-webhook/handler.ts';
import { createVerifyHandler } from '../bcl-verify/handler.ts';
import { createCheckoutHandler } from '../create-checkout/handler.ts';
import { dbFromEnv } from '../_shared/db.ts';
import { bclFromEnv } from '../_shared/bcl.ts';

const db = dbFromEnv(Deno.env);
const fetchTxn = bclFromEnv(Deno.env);
const handlers: Record<string, (req: Request) => Promise<Response>> = {
  'bcl-webhook': createWebhookHandler({ db, fetchTxn }),
  'bcl-verify': createVerifyHandler({ db, fetchTxn }),
  'create-checkout': createCheckoutHandler({ db }),
};

Deno.serve({
  hostname: '127.0.0.1',
  port: Number(Deno.env.get('PORT') ?? '54325'),
  onListen: () => console.log('FUNCTIONS_READY'),
}, (req) => {
  const name = new URL(req.url).pathname.split('/')[1] ?? '';
  const h = handlers[name];
  return h ? h(req) : Promise.resolve(new Response('Not found', { status: 404 }));
});
