// Ujian unit logik BCL. Jalankan: npm run test:functions
import { assertEquals, assert } from './assert.ts';
import { amountToSen, netAmountSen, parseBclDate, normalizeTransaction, unpaidReasons, fetchTransaction } from '../_shared/bcl.ts';
import { safeEqual, corsHeaders } from '../_shared/http.ts';

Deno.test('amountToSen menukar jumlah BCL kepada sen', () => {
  assertEquals(amountToSen('15.00'), 1500);
  assertEquals(amountToSen('15'), 1500);
  assertEquals(amountToSen('15.5'), 1550);
  assertEquals(amountToSen(15), 1500);
  assertEquals(amountToSen('1,015.00'), 101500);
  assertEquals(amountToSen('abc'), null);
  assertEquals(amountToSen('-15.00'), null);
  assertEquals(amountToSen('15.001'), null);
  assertEquals(amountToSen(null), null);
});

Deno.test('parseBclDate memahami format BCL (waktu Malaysia)', () => {
  assertEquals(parseBclDate('21/12/2026 10:30:00'), '2026-12-21T02:30:00.000Z');
  assertEquals(parseBclDate('2026-12-21 10:30:00'), '2026-12-21T02:30:00.000Z');
  assertEquals(parseBclDate('2026-12-21T02:30:00Z'), '2026-12-21T02:30:00.000Z');
  assertEquals(parseBclDate('bukan tarikh'), null);
  assertEquals(parseBclDate(undefined), null);
});

const sample = {
  data: {
    record_id: 'LINK-02046',
    formable_id: 26005,
    main_data: {
      id: 98765, payer_email: 'Guru.A@Contoh.MY', order_number: 'LINK-02046', transaction_type: 'live',
      currency: 'MYR', amount: '15.00', status: 3, is_paid: true, created_at: '21/12/2026 10:30:00',
    },
  },
};

Deno.test('normalizeTransaction mengambil medan yang betul', () => {
  const t = normalizeTransaction(sample, 'LINK-02046');
  assertEquals(t, {
    orderNumber: 'LINK-02046', txnId: '98765', formId: 26005, email: 'guru.a@contoh.my', amountSen: 1500,
    currency: 'MYR', statusCode: 3, isPaid: true, isLive: true, paidAt: '2026-12-21T02:30:00.000Z',
  });
  assertEquals(unpaidReasons(t), []);
});

Deno.test('respons untuk pesanan lain dianggap tidak sah', () => {
  const t = normalizeTransaction(sample, 'LINK-99999');
  assertEquals(t.orderNumber, '');
  assert(unpaidReasons(t).length > 0);
});

Deno.test('transaksi gagal / belum dibayar dikesan', () => {
  const failed = structuredClone(sample);
  failed.data.main_data.status = 2;
  failed.data.main_data.is_paid = false;
  assertEquals(unpaidReasons(normalizeTransaction(failed, 'LINK-02046')).length, 2);
});

Deno.test('fetchTransaction menghantar token & User-Agent, dan mengendalikan ralat', async () => {
  let seen: Request | null = null;
  const ok = await fetchTransaction('LINK-02046', {
    token: 'tkn', base: 'https://api.test/v1',
    fetchFn: (input, init) => {
      seen = new Request(input as string, init);
      return Promise.resolve(new Response(JSON.stringify(sample), { status: 200 }));
    },
  });
  assert(ok.ok);
  assertEquals(seen!.url, 'https://api.test/v1/transactions/LINK-02046');
  assertEquals(seen!.headers.get('authorization'), 'Bearer tkn');
  assert((seen!.headers.get('user-agent') ?? '').startsWith('RPT-RPH-Generator'));

  const nf = await fetchTransaction('LINK-1', { token: 't', fetchFn: () => Promise.resolve(new Response('{}', { status: 404 })) });
  assertEquals(nf.ok ? 0 : nf.status, 404);
  const unauth = await fetchTransaction('LINK-1', { token: 't', fetchFn: () => Promise.resolve(new Response('{}', { status: 401 })) });
  assertEquals(unauth.ok ? 0 : unauth.status, 502);
  const noToken = await fetchTransaction('LINK-1', { token: '' });
  assertEquals(noToken.ok ? 0 : noToken.status, 503);
  const bad = await fetchTransaction('../etc', { token: 't' });
  assertEquals(bad.ok ? 0 : bad.status, 400);
});

Deno.test('safeEqual & CORS', () => {
  assert(safeEqual('abc', 'abc'));
  assert(!safeEqual('abc', 'abd'));
  assert(!safeEqual('abc', 'abcd'));
  assertEquals(corsHeaders('https://jahat.test', ['https://baik.test'])['Access-Control-Allow-Origin'], undefined);
  assertEquals(corsHeaders('https://baik.test', ['https://baik.test'])['Access-Control-Allow-Origin'], 'https://baik.test');
});

Deno.test('netAmountSen menolak caj pemprosesan tetapi bukan diskaun', () => {
  // Bentuk sebenar respons BCL (borang dengan enable_fee): 15.00 + caj 0.36 = 15.36
  assertEquals(netAmountSen({ subtotal_amount: 15, discount_amount: 0, fee_amount: 0.36, additional_fee_amount: 0, amount: 15.36 }), 1500);
  assertEquals(netAmountSen({ amount: '15.00' }), 1500);
  assertEquals(netAmountSen({ amount: 15.5, fee_amount: 0.5, additional_fee_amount: null }), 1500);
  // Kupon: 15.00 - 3.00 + 0.36 = 12.36 → bersih 12.00 (≠ 1500, maka ke semakan admin)
  assertEquals(netAmountSen({ subtotal_amount: 15, discount_amount: 3, fee_amount: 0.36, amount: 12.36 }), 1200);
  // Medan caj rosak → null (tidak diteka)
  assertEquals(netAmountSen({ amount: 15.36, fee_amount: 'abc' }), null);
  assertEquals(netAmountSen({ amount: 0.2, fee_amount: 0.36 }), null);
  const t = normalizeTransaction({ data: { formable_id: 26005, main_data: {
    id: 'x', order_number: 'LINK-1', payer_email: 'A@B.my', amount: 15.36, fee_amount: 0.36, additional_fee_amount: 0,
    currency: 'MYR', status: 3, is_paid: true, transaction_type: 'live', created_at: '2026-12-25 08:03:01' } } }, 'LINK-1');
  assertEquals(t.amountSen, 1500);
});
