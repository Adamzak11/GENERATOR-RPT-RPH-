// Tulisan Jawi (kanan ke kiri) dalam eksport Word dan Excel, dan teks Rumi tidak terjejas.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { isRtl } from '../public/js/core/data.js';
import { rphModel } from '../public/js/export/models.js';
import { documentXml } from '../public/js/export/docx.js';
import { sheetXml } from '../public/js/export/xlsx.js';

const JAWI = 'ممباچ دان مڠحفظ سورة الفاتحة\ni. ممباچ سورة الفاتحة دڠن بتول دان برتجويد.';
const RUMI = 'Menyatakan sifat (ا) dan (ب).';
const model = (text) => rphModel({
  doc: { title: 'X', template_type: 'perdana', lesson_date: '2027-01-05', subjects: { name: 'Pendidikan Islam', year_level: 1 } },
  links: [{ snapshot_code: '1.2.1', snapshot_text: text, snapshot_page_ref: '23' }], activities: [], materials: [], reflection: null,
}, { full_name: 'Guru' });

test('isRtl mengikut huruf pertama', () => {
  assert.equal(isRtl(JAWI), true);
  assert.equal(isRtl('1.2.1 ' + JAWI), true);
  for (const s of [RUMI, '', null, 12, '1.1 (a)']) assert.equal(isRtl(s), false);
});

test('Word: perenggan Jawi bidi, Rumi tidak, susunan elemen ikut skema', () => {
  const jawi = documentXml(model(JAWI));
  assert.equal((jawi.match(/<w:bidi\/>/g) ?? []).length, 1);
  assert.match(jawi, /<w:rPr><w:rtl\/><\/w:rPr><w:t xml:space="preserve">ممباچ/);
  assert.match(jawi, /<w:bidi\/><w:spacing w:after="60"\/>/);
  assert.doesNotMatch(jawi, /<w:jc [^>]*\/><w:spacing/);
  assert.doesNotMatch(documentXml(model(RUMI)), /<w:bidi\/>|<w:rtl\/>/);
});

test('Excel: sel Jawi guna gaya kanan ke kiri', () => {
  const xml = sheetXml({ columns: [{ header: 'A' }, { header: 'B' }], rows: [[JAWI, RUMI]] });
  assert.match(xml, /<c r="A2" t="inlineStr" s="4">/);
  assert.match(xml, /<c r="B2" t="inlineStr" s="3">/);
});
