// Pengesahan transaksi BCL.
// BCL TIDAK menandatangani webhook, jadi setiap bayaran DISAHKAN SEMULA terus dengan API BCL
// menggunakan token API (rahsia Edge Function BCL_API_TOKEN). Data webhook tidak dipercayai.

import type { FetchFn } from './db.ts';

export const ORDER_RE = /^[A-Za-z0-9_-]{3,60}$/;
export const BCL_API_BASE = 'https://api.bcl.my/v1';
const USER_AGENT = 'RPT-RPH-Generator-2027/1.0 (+edge-function)';

export interface BclTxn {
  orderNumber: string;
  txnId: string | null;
  formId: number | null;
  email: string;
  amountSen: number | null;
  currency: string;
  statusCode: number | null;
  isPaid: boolean;
  isLive: boolean;
  paidAt: string | null; // ISO 8601
}

/** "15.00" / 15 / "15" → 1500. Nilai tidak sah → null. */
export function amountToSen(v: unknown): number | null {
  const s = typeof v === 'number' ? v.toFixed(2) : typeof v === 'string' ? v.trim().replace(/,/g, '') : '';
  const m = /^(\d{1,7})(?:\.(\d{1,2}))?$/.exec(s);
  if (!m) return null;
  return Number(m[1]) * 100 + Number((m[2] ?? '0').padEnd(2, '0'));
}

/** "DD/MM/YYYY HH:MM:SS" (waktu Malaysia) atau ISO → ISO 8601. */
export function parseBclDate(v: unknown): string | null {
  if (typeof v !== 'string') return null;
  const s = v.trim();
  const m = /^(\d{2})\/(\d{2})\/(\d{4})[ T](\d{2}):(\d{2})(?::(\d{2}))?$/.exec(s);
  if (m) {
    const [, dd, mm, yyyy, hh, mi, ss] = m;
    const iso = `${yyyy}-${mm}-${dd}T${hh}:${mi}:${ss ?? '00'}+08:00`;
    return Number.isNaN(Date.parse(iso)) ? null : new Date(iso).toISOString();
  }
  if (/^\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}/.test(s) && !Number.isNaN(Date.parse(s))) {
    // ISO tanpa zon dianggap waktu Malaysia.
    const hasZone = /(Z|[+-]\d{2}:?\d{2})$/.test(s);
    return new Date(hasZone ? s : s.replace(' ', 'T') + '+08:00').toISOString();
  }
  return null;
}

function obj(v: unknown): Record<string, unknown> {
  return v && typeof v === 'object' && !Array.isArray(v) ? v as Record<string, unknown> : {};
}

/**
 * Harga yang dibayar TANPA caj pemprosesan (sen).
 * BCL: amount = subtotal - diskaun + fee_amount + additional_fee_amount.
 * Caj pemprosesan ditanggung pembayar dan bukan sebahagian harga pelan, jadi ia ditolak.
 * Diskaun/kupon TIDAK ditambah semula: harga bersih yang lebih rendah akan dihantar ke semakan admin.
 */
export function netAmountSen(main: Record<string, unknown>): number | null {
  const gross = amountToSen(main.amount);
  if (gross === null) return null;
  let fees = 0;
  for (const k of ['fee_amount', 'additional_fee_amount']) {
    const v = main[k];
    if (v === undefined || v === null || v === '' || v === 0 || v === '0') continue;
    const sen = amountToSen(v);
    if (sen === null) return null; // medan caj tidak sah → jangan teka
    fees += sen;
  }
  return gross - fees >= 0 ? gross - fees : null;
}

/** Tukar respons API BCL kepada bentuk yang ketat. */
export function normalizeTransaction(apiBody: unknown, requestedOrder: string): BclTxn {
  const data = obj(obj(apiBody).data);
  const main = obj(data.main_data);
  const order = String(main.order_number ?? data.record_id ?? '');
  const formId = Number(data.formable_id ?? main.formable_id);
  const statusCode = Number(main.status);
  const txnId = main.id ?? data.id;
  return {
    orderNumber: order,
    txnId: txnId === undefined || txnId === null ? null : String(txnId).slice(0, 100),
    formId: Number.isInteger(formId) ? formId : null,
    email: String(main.payer_email ?? '').trim().toLowerCase(),
    amountSen: netAmountSen(main),
    currency: String(main.currency ?? '').toUpperCase(),
    statusCode: Number.isInteger(statusCode) ? statusCode : null,
    isPaid: main.is_paid === true || main.is_paid === 1 || main.is_paid === '1' || main.is_paid === 'true',
    isLive: String(main.transaction_type ?? '').toLowerCase() === 'live',
    paidAt: parseBclDate(main.created_at) ?? parseBclDate(main.updated_at),
    // Pesanan yang dipulangkan MESTI sama dengan yang diminta.
    ...(order !== requestedOrder ? { orderNumber: '' } : {}),
  };
}

/** Sebab transaksi BELUM dibayar (kosong = dibayar). */
export function unpaidReasons(t: BclTxn): string[] {
  const r: string[] = [];
  if (!t.orderNumber) r.push('Nombor pesanan dalam respons BCL tidak sepadan.');
  if (!t.isPaid) r.push('Transaksi belum dibayar (is_paid = false).');
  if (t.statusCode !== 3) r.push(`Status transaksi BCL bukan "berjaya" (status = ${t.statusCode ?? 'tiada'}).`);
  return r;
}

export type FetchResult =
  | { ok: true; txn: BclTxn }
  | { ok: false; status: number; message: string };

export async function fetchTransaction(
  order: string,
  opts: { token: string; base?: string; fetchFn?: FetchFn },
): Promise<FetchResult> {
  if (!ORDER_RE.test(order)) return { ok: false, status: 400, message: 'Nombor pesanan tidak sah.' };
  if (!opts.token) return { ok: false, status: 503, message: 'Token API BCL (BCL_API_TOKEN) belum ditetapkan.' };
  const base = (opts.base ?? BCL_API_BASE).replace(/\/+$/, '');
  let res: Response;
  try {
    res = await (opts.fetchFn ?? fetch)(`${base}/transactions/${encodeURIComponent(order)}`, {
      headers: { Authorization: `Bearer ${opts.token}`, Accept: 'application/json', 'User-Agent': USER_AGENT },
      signal: AbortSignal.timeout(15000),
    });
  } catch (e) {
    return { ok: false, status: 502, message: `Tidak dapat menghubungi BCL: ${(e as Error).message}` };
  }
  if (res.status === 404) return { ok: false, status: 404, message: 'Nombor pesanan tidak dijumpai di BCL.' };
  if (res.status === 401 || res.status === 403) {
    return { ok: false, status: 502, message: 'Token API BCL ditolak (401/403). Semak BCL_API_TOKEN.' };
  }
  if (!res.ok) return { ok: false, status: 502, message: `BCL memulangkan ralat HTTP ${res.status}.` };
  let body: unknown;
  try {
    body = await res.json();
  } catch {
    return { ok: false, status: 502, message: 'Respons BCL bukan JSON yang sah.' };
  }
  return { ok: true, txn: normalizeTransaction(body, order) };
}

export function bclFromEnv(env: { get(k: string): string | undefined }, fetchFn?: FetchFn) {
  return (order: string) => fetchTransaction(order, {
    token: env.get('BCL_API_TOKEN') ?? '',
    base: env.get('BCL_API_BASE') ?? BCL_API_BASE,
    fetchFn,
  });
}

/** Argumen untuk public.apply_bcl_payment. */
export function applyArgs(t: BclTxn, requestedBy: string | null) {
  return {
    p_order: t.orderNumber,
    p_txn_id: t.txnId,
    p_amount_sen: t.amountSen,
    p_currency: t.currency,
    p_payer_email: t.email,
    p_paid_at: t.paidAt ?? new Date().toISOString(),
    p_form_id: t.formId,
    p_is_live: t.isLive,
    p_requested_by: requestedBy,
  };
}
