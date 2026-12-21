// Penegasan minimum (tanpa kebergantungan luar).
export function assert(cond: unknown, msg = 'Penegasan gagal'): asserts cond {
  if (!cond) throw new Error(msg);
}
export function assertEquals(actual: unknown, expected: unknown, msg = '') {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) throw new Error(`${msg}\n  dapat:    ${a}\n  dijangka: ${e}`);
}
