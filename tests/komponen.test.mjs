// Nama komponen dalam RPT/RPH: DSKP berbilang komponen mengulang kod, jadi komponennya mesti kelihatan.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { itemTag, weekItemTag, weekUnits } from '../public/js/core/data.js';

const item = (jenis, id) => ({ snapshot_type: jenis, curriculum_items: { curriculum_units: { id, official_code: '1.1', title: `Unit ${id}` } } });

test('Asas 3M: komponen pada unit dan item', () => {
  const w = { rpt_week_items: [item('Standard Pembelajaran: Bahasa Melayu', 'a'), item('Standard Pembelajaran: Matematik', 'b')] };
  assert.deepEqual(weekUnits(w), ['Bahasa Melayu: 1.1 Unit a', 'Matematik: 1.1 Unit b']);
  assert.equal(weekItemTag(w.rpt_week_items[1], w), 'Matematik');
});
test('satu komponen seminggu: tanda item tidak diulang', () => {
  const w = { rpt_week_items: [item('Standard Pembelajaran: Masakan', 'a'), item('Standard Pembelajaran: Masakan', 'a')] };
  assert.deepEqual(weekUnits(w), ['Masakan: 1.1 Unit a']);
  assert.equal(weekItemTag(w.rpt_week_items[0], w), '');
});
test('Tahun 1 tidak berubah: tanpa komponen, dan pilihan sekolah kekal ditanda', () => {
  const w = { rpt_week_items: [item('Kognitif: Akuatik Asas (pilihan sekolah)', 'a')] };
  assert.deepEqual(weekUnits(w), ['1.1 Unit a']);
  assert.equal(weekItemTag(w.rpt_week_items[0], w), 'Akuatik Asas (pilihan sekolah)');
  assert.equal(itemTag({ snapshot_type: 'Standard Pembelajaran (Afektif)' }), '');
});
