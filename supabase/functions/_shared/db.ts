// Akses pangkalan data melalui REST Supabase dengan kunci pelayan (service role).
// Kunci ini HANYA wujud dalam persekitaran Edge Function — tidak pernah dihantar ke pelayar.

export type FetchFn = typeof fetch;

export interface AuthUser {
  id: string;
  email: string;
}

export class Db {
  constructor(private url: string, private key: string, private fetchFn: FetchFn = fetch) {
    if (!url || !key) throw new Error('SUPABASE_URL / kunci pelayan tidak ditetapkan.');
  }

  private headers(extra: Record<string, string> = {}): Record<string, string> {
    const h: Record<string, string> = { apikey: this.key, 'Content-Type': 'application/json', ...extra };
    // Kunci JWT lama perlu dihantar juga sebagai Bearer; kunci sb_secret_ hanya dalam "apikey".
    if (this.key.split('.').length === 3) h.Authorization = `Bearer ${this.key}`;
    return h;
  }

  private async call(path: string, init: RequestInit & { headers?: Record<string, string> }): Promise<unknown> {
    const res = await this.fetchFn(`${this.url}${path}`, { ...init, headers: this.headers(init.headers) });
    const text = await res.text();
    const body = text ? JSON.parse(text) : null;
    if (!res.ok) {
      const msg = (body && typeof body === 'object' && 'message' in body) ? String((body as { message: unknown }).message) : text;
      throw new DbError(res.status, msg || `HTTP ${res.status}`);
    }
    return body;
  }

  select<T = Record<string, unknown>>(table: string, query: string): Promise<T[]> {
    return this.call(`/rest/v1/${table}?${query}`, { method: 'GET' }) as Promise<T[]>;
  }

  insert<T = Record<string, unknown>>(table: string, row: Record<string, unknown>,
    opts: { onConflict?: string; ignoreDuplicates?: boolean } = {}): Promise<T[]> {
    const q = opts.onConflict ? `?on_conflict=${encodeURIComponent(opts.onConflict)}` : '';
    const prefer = ['return=representation'];
    if (opts.ignoreDuplicates) prefer.push('resolution=ignore-duplicates');
    return this.call(`/rest/v1/${table}${q}`, {
      method: 'POST', body: JSON.stringify(row), headers: { Prefer: prefer.join(',') },
    }) as Promise<T[]>;
  }

  update(table: string, filter: string, patch: Record<string, unknown>): Promise<unknown> {
    return this.call(`/rest/v1/${table}?${filter}`, {
      method: 'PATCH', body: JSON.stringify(patch), headers: { Prefer: 'return=minimal' },
    });
  }

  rpc<T = unknown>(fn: string, args: Record<string, unknown>): Promise<T> {
    return this.call(`/rest/v1/rpc/${fn}`, { method: 'POST', body: JSON.stringify(args) }) as Promise<T>;
  }

  /** Sahkan token log masuk pengguna dengan pelayan Auth Supabase (sumber kebenaran). */
  async getUser(jwt: string): Promise<AuthUser | null> {
    const res = await this.fetchFn(`${this.url}/auth/v1/user`, {
      headers: { apikey: this.key, Authorization: `Bearer ${jwt}` },
    });
    if (!res.ok) return null;
    const u = await res.json() as { id?: string; email?: string };
    if (!u?.id || !u?.email) return null;
    return { id: u.id, email: u.email };
  }

  async setting<T = unknown>(key: string): Promise<T | null> {
    const rows = await this.select<{ value: T }>('system_settings', `select=value&key=eq.${encodeURIComponent(key)}`);
    return rows.length ? rows[0].value : null;
  }

  async allowedOrigins(): Promise<string[]> {
    const site = await this.setting<string>('site_url');
    const extra = await this.setting<string[]>('extra_allowed_origins');
    return [site, ...(Array.isArray(extra) ? extra : [])].filter((o): o is string => typeof o === 'string' && o.length > 0);
  }
}

export class DbError extends Error {
  constructor(public status: number, message: string) {
    super(message);
  }
}

export function dbFromEnv(env: { get(k: string): string | undefined }, fetchFn: FetchFn = fetch): Db {
  const key = env.get('SUPABASE_SERVICE_ROLE_KEY') ?? env.get('SUPABASE_SECRET_KEY') ?? '';
  return new Db(env.get('SUPABASE_URL') ?? '', key, fetchFn);
}
