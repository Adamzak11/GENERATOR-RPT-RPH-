// Tumpukan ujian setempat — meniru Supabase untuk ujian hujung-ke-hujung (E2E).
//   PostgreSQL (migrasi sebenar + RLS)  ←  PostgREST 12 (API REST yang sama seperti Supabase)
//   Gateway Node (port 54321):
//     /rest/v1/*       → PostgREST
//     /auth/v1/*       → pelayan Auth TIRUAN (Magic Link & Google melalui aliran PKCE, tanpa kata laluan)
//     /functions/v1/*  → Edge Functions sebenar (Deno)
//     /storage/v1/*    → Storage tiruan (polisi RLS storage.objects sebenar digunakan)
//     /__bcl/v1/*      → API BCL TIRUAN
//     /__test/*        → kawalan ujian (pautan Magic Link, transaksi BCL, dsb.)
// TIDAK digunakan di produksi.

import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { createHmac, createHash, randomBytes, randomUUID } from 'node:crypto';
import { writeFileSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { resetDb, psql, sqlRows, SOCKET_DIR, PG_PORT } from './db-local.mjs';
import { ensureTools } from './tools.mjs';
import { createDevServer } from './dev-server.mjs';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const b64url = (buf) => Buffer.from(buf).toString('base64url');

export function signJwt(payload, secret) {
  const head = b64url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
  const body = b64url(JSON.stringify(payload));
  const sig = createHmac('sha256', secret).update(`${head}.${body}`).digest('base64url');
  return `${head}.${body}.${sig}`;
}

export function verifyJwt(token, secret) {
  const [h, b, s] = String(token || '').split('.');
  if (!h || !b || !s) return null;
  const expect = createHmac('sha256', secret).update(`${h}.${b}`).digest('base64url');
  if (expect !== s) return null;
  const p = JSON.parse(Buffer.from(b, 'base64url').toString());
  if (p.exp && p.exp < Date.now() / 1000) return null;
  return p;
}

function readJson(req) {
  return new Promise((resolve) => {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () => {
      const raw = Buffer.concat(chunks);
      try { resolve({ raw, json: raw.length ? JSON.parse(raw.toString()) : {} }); } catch { resolve({ raw, json: null }); }
    });
  });
}

function waitFor(proc, marker, name, timeoutMs = 30000) {
  return new Promise((resolve, reject) => {
    let out = '';
    const t = setTimeout(() => reject(new Error(`${name} tidak bermula:\n${out}`)), timeoutMs);
    const on = (d) => {
      out += d.toString();
      if (out.includes(marker)) { clearTimeout(t); resolve(); }
    };
    proc.stdout.on('data', on);
    proc.stderr.on('data', on);
    proc.on('exit', (code) => { clearTimeout(t); reject(new Error(`${name} berhenti (${code}):\n${out}`)); });
  });
}

/**
 * Mulakan tumpukan. Pulangkan objek kawalan.
 * @param {{ db?: string, gatewayPort?: number, sitePort?: number }} opts
 */
export async function startStack(opts = {}) {
  const db = opts.db ?? 'rpt_e2e';
  const gatewayPort = opts.gatewayPort ?? 54321;
  const pgrstPort = gatewayPort + 1;
  const fnPort = gatewayPort + 4;
  const sitePort = opts.sitePort ?? 8888;
  const gatewayUrl = `http://127.0.0.1:${gatewayPort}`;
  const siteUrl = `http://127.0.0.1:${sitePort}`;
  const secret = randomBytes(32).toString('hex');
  const now = () => Math.floor(Date.now() / 1000);
  const anonKey = signJwt({ role: 'anon', iss: 'supabase', iat: now(), exp: now() + 86400 }, secret);
  const serviceKey = signJwt({ role: 'service_role', iss: 'supabase', iat: now(), exp: now() + 86400 }, secret);
  const webhookToken = randomBytes(24).toString('hex');
  const tools = ensureTools();

  // 1) Pangkalan data
  resetDb(db);
  const sql = (q) => sqlRows(db, q);
  psql(db, ['-c', `
    do $$ begin
      if not exists (select 1 from pg_roles where rolname = 'authenticator') then
        create role authenticator login noinherit;
      end if;
    end $$;
    grant anon, authenticated, service_role to authenticator;
    insert into public.system_settings (key, value, is_public) values
      ('site_url', to_jsonb('${siteUrl}'::text), true),
      ('bcl_webhook_token', to_jsonb('${webhookToken}'::text), false)
    on conflict (key) do update set value = excluded.value;
    update public.subscription_plans
       set bcl_form_id = 26005, bcl_form_url = 'https://mamatkilat.bcl.my/form/rpt-rph-generator-2027-pro'
     where code = 'pro';`]);

  const tmp = mkdtempSync(join(tmpdir(), 'rpt-stack-'));
  const procs = [];

  // 2) PostgREST
  const conf = join(tmp, 'postgrest.conf');
  writeFileSync(conf, [
    `db-uri = "postgres://authenticator@/${db}?host=${SOCKET_DIR}&port=${PG_PORT}"`,
    'db-schemas = "public"',
    'db-anon-role = "anon"',
    `jwt-secret = "${secret}"`,
    'server-host = "127.0.0.1"',
    `server-port = ${pgrstPort}`,
    'db-pool = 5',
    'log-level = "info"',
  ].join('\n'));
  const pgrst = spawn(tools.postgrest, [conf], { stdio: ['ignore', 'pipe', 'pipe'] });
  procs.push(pgrst);
  await waitFor(pgrst, 'Schema cache loaded', 'PostgREST');

  // 3) Edge Functions (Deno)
  const fn = spawn(tools.deno, ['run', '--allow-net=127.0.0.1', '--allow-env', '--no-prompt',
    join(ROOT, 'supabase', 'functions', 'tests', 'serve-local.ts')], {
    stdio: ['ignore', 'pipe', 'pipe'],
    env: {
      PATH: process.env.PATH, HOME: process.env.HOME, DENO_DIR: join(ROOT, '.tools', 'deno-cache'),
      PORT: String(fnPort), SUPABASE_URL: gatewayUrl, SUPABASE_SERVICE_ROLE_KEY: serviceKey,
      BCL_API_BASE: `${gatewayUrl}/__bcl/v1`, BCL_API_TOKEN: 'token-ujian-bcl',
    },
  });
  procs.push(fn);
  const fnLogs = [];
  fn.stderr.on('data', (d) => fnLogs.push(d.toString()));
  await waitFor(fn, 'FUNCTIONS_READY', 'Edge Functions', 120000);

  // 4) Gateway
  const pendingCodes = new Map(); // code → { email, challenge, method, meta, provider }
  const magicLinks = new Map();   // email → link
  const refreshTokens = new Map(); // token → userId
  const bclTxns = new Map();      // order → body
  const files = new Map();        // bucket/path → Buffer
  let nextGoogle = { email: 'guru.google@ujian.test', name: 'Guru Google' };

  const userById = (id) => {
    const [row] = sql(`select id, email, coalesce(raw_user_meta_data::text, '{}'), created_at from auth.users where id = '${id}'`);
    return row ? { id: row[0], aud: 'authenticated', role: 'authenticated', email: row[1], user_metadata: JSON.parse(row[2]),
      app_metadata: { provider: 'email' }, created_at: row[3] } : null;
  };
  const ensureUser = (email, meta = {}) => {
    const e = email.replace(/'/g, "''");
    const [existing] = sql(`select id from auth.users where lower(email) = lower('${e}')`);
    if (existing) return existing[0];
    const id = randomUUID();
    const metaSql = JSON.stringify(meta).replace(/'/g, "''");
    sql(`insert into auth.users (id, email, raw_user_meta_data) values ('${id}', '${e}', '${metaSql}'::jsonb)`);
    return id;
  };
  const session = (userId) => {
    const user = userById(userId);
    const iat = now();
    const access = signJwt({ sub: userId, role: 'authenticated', aud: 'authenticated', email: user.email, iat, exp: iat + 3600 }, secret);
    const refresh = randomBytes(16).toString('hex');
    refreshTokens.set(refresh, userId);
    return { access_token: access, token_type: 'bearer', expires_in: 3600, expires_at: iat + 3600, refresh_token: refresh, user };
  };
  const send = (res, status, body, headers = {}) => {
    res.writeHead(status, { 'Content-Type': 'application/json', ...headers });
    res.end(body === undefined ? '' : JSON.stringify(body));
  };
  const userFromReq = (req) => {
    const p = verifyJwt((req.headers.authorization || '').replace(/^Bearer\s+/i, ''), secret);
    return p && p.role === 'authenticated' ? p : null;
  };
  // Jalankan SQL storage sebagai pengguna (RLS storage.objects sebenar terpakai).
  const asUserSql = (uid, q) => sql(`begin; set local role authenticated;
    select set_config('request.jwt.claims', '{"sub":"${uid}","role":"authenticated"}', true); ${q}; commit;`);

  const cors = {
    'Access-Control-Allow-Origin': siteUrl,
    'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info, prefer, range, accept-profile, content-profile, x-upsert, cache-control, x-supabase-api-version',
    'Access-Control-Allow-Methods': 'GET, POST, PATCH, PUT, DELETE, OPTIONS',
    'Access-Control-Expose-Headers': 'content-range, content-location',
  };

  const gateway = createServer(async (req, res) => {
    const url = new URL(req.url, gatewayUrl);
    const path = url.pathname;
    if (req.method === 'OPTIONS' && !path.startsWith('/functions/')) {
      res.writeHead(204, cors).end();
      return;
    }
    for (const [k, v] of Object.entries(cors)) res.setHeader(k, v);

    try {
      // ---------- REST → PostgREST ----------
      if (path.startsWith('/rest/v1/')) {
        const { raw } = await readJson(req);
        const headers = {};
        for (const h of ['authorization', 'content-type', 'prefer', 'accept', 'range', 'range-unit', 'accept-profile', 'content-profile']) {
          if (req.headers[h]) headers[h] = req.headers[h];
        }
        if (!headers.authorization) headers.authorization = `Bearer ${req.headers.apikey || anonKey}`;
        const r = await fetch(`http://127.0.0.1:${pgrstPort}${path.slice('/rest/v1'.length)}${url.search}`, {
          method: req.method, headers, body: ['GET', 'HEAD'].includes(req.method) ? undefined : raw,
        });
        const out = Buffer.from(await r.arrayBuffer());
        const pass = {};
        for (const h of ['content-type', 'content-range', 'content-location']) if (r.headers.get(h)) pass[h] = r.headers.get(h);
        res.writeHead(r.status, pass).end(out);
        return;
      }

      // ---------- Edge Functions ----------
      if (path.startsWith('/functions/v1/')) {
        const { raw } = await readJson(req);
        const headers = {};
        for (const [k, v] of Object.entries(req.headers)) if (!['host', 'connection', 'content-length'].includes(k)) headers[k] = v;
        const r = await fetch(`http://127.0.0.1:${fnPort}/${path.slice('/functions/v1/'.length)}${url.search}`, {
          method: req.method, headers, body: ['GET', 'HEAD'].includes(req.method) ? undefined : raw,
        });
        const out = Buffer.from(await r.arrayBuffer());
        const pass = {};
        r.headers.forEach((v, k) => { if (k !== 'content-length' && k !== 'transfer-encoding') pass[k] = v; });
        for (const k of Object.keys(cors)) res.removeHeader(k);
        res.writeHead(r.status, pass).end(out);
        return;
      }

      // ---------- Auth tiruan ----------
      if (path === '/auth/v1/otp' && req.method === 'POST') {
        const { json } = await readJson(req);
        if (!json?.email || !/^[^@\s]+@[^@\s]+$/.test(json.email)) return send(res, 400, { msg: 'Invalid email' });
        if (json.password) return send(res, 400, { msg: 'Password not allowed' });
        const code = randomUUID();
        pendingCodes.set(code, { email: json.email, challenge: json.code_challenge, method: json.code_challenge_method,
          meta: json.data || {}, provider: 'email' });
        const redirect = url.searchParams.get('redirect_to') || siteUrl;
        const link = new URL(redirect);
        link.searchParams.set('code', code);
        magicLinks.set(json.email.toLowerCase(), link.toString());
        return send(res, 200, {});
      }
      if (path === '/auth/v1/authorize' && req.method === 'GET') {
        if (url.searchParams.get('provider') !== 'google') return send(res, 400, { msg: 'Unsupported provider' });
        const code = randomUUID();
        pendingCodes.set(code, { email: nextGoogle.email, challenge: url.searchParams.get('code_challenge'),
          method: url.searchParams.get('code_challenge_method'), meta: { full_name: nextGoogle.name }, provider: 'google' });
        const link = new URL(url.searchParams.get('redirect_to') || siteUrl);
        link.searchParams.set('code', code);
        res.writeHead(302, { Location: link.toString() }).end();
        return;
      }
      if (path === '/auth/v1/token' && req.method === 'POST') {
        const { json } = await readJson(req);
        const grant = url.searchParams.get('grant_type');
        if (grant === 'pkce') {
          const p = pendingCodes.get(json?.auth_code);
          if (!p) return send(res, 400, { error: 'invalid_grant', error_description: 'Kod tidak sah atau telah digunakan' });
          const verifier = String(json.code_verifier || '');
          const computed = (p.method || '').toLowerCase() === 's256'
            ? createHash('sha256').update(verifier).digest('base64url') : verifier;
          if (!p.challenge || computed !== p.challenge) {
            return send(res, 400, { error: 'invalid_grant', error_description: 'code challenge does not match previously saved code verifier' });
          }
          pendingCodes.delete(json.auth_code);
          return send(res, 200, session(ensureUser(p.email, p.meta)));
        }
        if (grant === 'refresh_token') {
          const uid = refreshTokens.get(json?.refresh_token);
          if (!uid) return send(res, 400, { error: 'invalid_grant', error_description: 'Invalid Refresh Token' });
          refreshTokens.delete(json.refresh_token);
          return send(res, 200, session(uid));
        }
        // Log masuk kata laluan TIDAK disokong (keperluan projek).
        return send(res, 400, { error: 'unsupported_grant_type' });
      }
      if (path === '/auth/v1/user' && req.method === 'GET') {
        const p = userFromReq(req);
        const u = p && userById(p.sub);
        return u ? send(res, 200, u) : send(res, 401, { msg: 'invalid JWT' });
      }
      if (path === '/auth/v1/logout') return send(res, 204);

      // ---------- Storage tiruan ----------
      const objMatch = /^\/storage\/v1\/object\/(sign\/)?([a-z0-9-]+)\/(.+)$/.exec(path);
      if (objMatch) {
        const p = userFromReq(req);
        if (!p) return send(res, 401, { message: 'Unauthorized' });
        const [, sign, bucket, name] = objMatch;
        const key = `${bucket}/${decodeURIComponent(name)}`;
        const safeName = decodeURIComponent(name).replace(/'/g, "''");
        if (!sign && req.method === 'POST') {
          const { raw } = await readJson(req);
          try {
            asUserSql(p.sub, `insert into storage.objects (bucket_id, name, owner) values ('${bucket}', '${safeName}', '${p.sub}')`);
          } catch {
            return send(res, 403, { statusCode: '403', error: 'Unauthorized', message: 'new row violates row-level security policy' });
          }
          files.set(key, raw);
          return send(res, 200, { Key: key, Id: randomUUID() });
        }
        if (sign && req.method === 'POST') {
          const rows = asUserSql(p.sub, `select count(*) from storage.objects where bucket_id = '${bucket}' and name = '${safeName}'`);
          if (!files.has(key) || rows.some((r) => r[0] === '0')) return send(res, 400, { message: 'Object not found' });
          return send(res, 200, { signedURL: `/object/public-test/${key}` });
        }
      }
      if (path.startsWith('/storage/v1/object/public-test/')) {
        const f = files.get(decodeURIComponent(path.slice('/storage/v1/object/public-test/'.length)));
        if (!f) return send(res, 404, {});
        res.writeHead(200, { 'Content-Type': 'application/octet-stream' }).end(f);
        return;
      }

      // ---------- API BCL tiruan ----------
      const bclMatch = /^\/__bcl\/v1\/transactions\/([^/]+)$/.exec(path);
      if (bclMatch) {
        if (req.headers.authorization !== 'Bearer token-ujian-bcl') return send(res, 401, { message: 'Unauthenticated.' });
        const t = bclTxns.get(decodeURIComponent(bclMatch[1]));
        return t ? send(res, 200, t) : send(res, 404, { message: 'Transaction not found.' });
      }

      // ---------- Kawalan ujian ----------
      if (path === '/__test/magic-link') {
        const link = magicLinks.get((url.searchParams.get('email') || '').toLowerCase());
        return link ? send(res, 200, { link }) : send(res, 404, {});
      }
      return send(res, 404, { message: 'Not found' });
    } catch (e) {
      return send(res, 500, { message: String(e?.message || e) });
    }
  });
  await new Promise((r) => gateway.listen(gatewayPort, '127.0.0.1', r));

  // 5) Laman statik (config.js ditukar ke tumpukan setempat)
  const site = createDevServer({
    configJs: `export const SUPABASE_URL = '${gatewayUrl}';\nexport const SUPABASE_PUBLISHABLE_KEY = '${anonKey}';\n`,
  });
  await new Promise((r) => site.listen(sitePort, '127.0.0.1', r));

  return {
    db, gatewayUrl, siteUrl, anonKey, serviceKey, webhookToken, sql, fnLogs,
    setNextGoogleUser(email, name) { nextGoogle = { email, name }; },
    magicLink(email) { return magicLinks.get(email.toLowerCase()) ?? null; },
    /** Daftar transaksi dalam API BCL tiruan. */
    addBclTransaction(order, mainData, formId = 26005) {
      bclTxns.set(order, { data: { record_id: order, formable_id: formId, main_data: { order_number: order, ...mainData } } });
    },
    async sendWebhook(order, event = 'payment-success', token = webhookToken) {
      const r = await fetch(`${gatewayUrl}/functions/v1/bcl-webhook?token=${token}`, {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ event, data: { record_id: order, main_data: { order_number: order, amount: '1.00', is_paid: true } } }),
      });
      return { status: r.status, body: await r.json() };
    },
    async stop() {
      await new Promise((r) => site.close(r));
      gateway.closeAllConnections?.();
      await new Promise((r) => gateway.close(r));
      for (const p of procs) p.kill('SIGTERM');
      rmSync(tmp, { recursive: true, force: true });
    },
  };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const s = await startStack();
  console.log(`✔ Tumpukan setempat sedia.\n  Laman:   ${s.siteUrl}\n  Gateway: ${s.gatewayUrl}\n  (Ctrl+C untuk berhenti)`);
  process.on('SIGINT', async () => { await s.stop(); process.exit(0); });
}
