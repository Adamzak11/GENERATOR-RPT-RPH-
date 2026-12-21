// Titik masuk Edge Function "bcl-verify". Token pengguna disahkan dengan /auth/v1/user.
import { createVerifyHandler } from './handler.ts';
import { dbFromEnv } from '../_shared/db.ts';
import { bclFromEnv } from '../_shared/bcl.ts';

Deno.serve(createVerifyHandler({ db: dbFromEnv(Deno.env), fetchTxn: bclFromEnv(Deno.env) }));
