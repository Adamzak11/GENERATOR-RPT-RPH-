// Titik masuk Edge Function "create-checkout". Token pengguna disahkan dengan /auth/v1/user.
import { createCheckoutHandler } from './handler.ts';
import { dbFromEnv } from '../_shared/db.ts';

Deno.serve(createCheckoutHandler({ db: dbFromEnv(Deno.env) }));
