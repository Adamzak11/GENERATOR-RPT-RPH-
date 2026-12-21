// Titik masuk Edge Function "bcl-webhook" (verify_jwt = false: BCL tidak menghantar JWT;
// pengesahan dibuat melalui token URL + semakan semula API BCL).
import { createWebhookHandler } from './handler.ts';
import { dbFromEnv } from '../_shared/db.ts';
import { bclFromEnv } from '../_shared/bcl.ts';

Deno.serve(createWebhookHandler({ db: dbFromEnv(Deno.env), fetchTxn: bclFromEnv(Deno.env) }));
