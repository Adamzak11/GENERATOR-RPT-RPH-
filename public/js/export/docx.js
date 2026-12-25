// Penjana fail Word (.docx, Office Open XML) minimum. Tiada kebergantungan luar.
//
// Model dokumen:
//   { landscape: boolean, blocks: Block[] }
//   Block = { type: 'heading', text, level: 1|2 }
//         | { type: 'para', runs: Run[] | text, align?: 'center'|'left', size? }
//         | { type: 'table', header: Cell[], rows: Cell[][], widths?: number[] (peratus) }
//   Paragraph boleh ada rtl: true (tulisan Jawi, kanan ke kiri)
//   Run  = { text, bold?, italic?, color? }
//   Cell = string | Paragraph[]  (Paragraph = { runs: Run[] } | string)
import { zip, xmlEscape } from './zip.js';
import { isRtl } from '../core/data.js';

const W_NS = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

function run(r) {
  const props = [r.bold ? '<w:b/><w:bCs/>' : '', r.italic ? '<w:i/><w:iCs/>' : '', r.color ? `<w:color w:val="${r.color}"/>` : '',
    r.size ? `<w:sz w:val="${r.size}"/><w:szCs w:val="${r.size}"/>` : '', isRtl(r.text) ? '<w:rtl/>' : ''].join('');
  const lines = String(r.text ?? '').split('\n');
  const parts = lines.map((l, i) => `${i ? '<w:br/>' : ''}<w:t xml:space="preserve">${xmlEscape(l)}</w:t>`).join('');
  return `<w:r>${props ? `<w:rPr>${props}</w:rPr>` : ''}${parts}</w:r>`;
}

function para(p, { style, align } = {}) {
  const runs = typeof p === 'string' ? [{ text: p }] : (p.runs ?? [{ text: p.text ?? '' }]);
  // Susunan elemen mengikut skema OOXML: pStyle, bidi, spacing, jc.
  const ppr = [style ? `<w:pStyle w:val="${style}"/>` : '', p.rtl ? '<w:bidi/>' : '', '<w:spacing w:after="60"/>',
    align || p.align ? `<w:jc w:val="${align || p.align}"/>` : ''].join('');
  return `<w:p><w:pPr>${ppr}</w:pPr>${runs.map(run).join('')}</w:p>`;
}

function cellXml(cell, widthTwips, header) {
  const paras = Array.isArray(cell) ? cell : [cell];
  const body = paras.length ? paras.map((p) => para(header && typeof p === 'string' ? { runs: [{ text: p, bold: true }] } : p)).join('') : '<w:p/>';
  return `<w:tc><w:tcPr><w:tcW w:w="${widthTwips}" w:type="dxa"/>${header ? '<w:shd w:val="clear" w:color="auto" w:fill="E6E6E6"/>' : ''}</w:tcPr>${body}</w:tc>`;
}

function table(t, totalTwips) {
  const n = t.header.length;
  const widths = (t.widths ?? Array(n).fill(100 / n)).map((pct) => Math.round((pct / 100) * totalTwips));
  const grid = widths.map((w) => `<w:gridCol w:w="${w}"/>`).join('');
  const border = (s) => `<w:${s} w:val="single" w:sz="4" w:space="0" w:color="000000"/>`;
  const tblPr = `<w:tblPr><w:tblW w:w="${totalTwips}" w:type="dxa"/><w:tblBorders>${['top', 'left', 'bottom', 'right', 'insideH', 'insideV'].map(border).join('')}</w:tblBorders><w:tblLayout w:type="fixed"/></w:tblPr>`;
  const headerRow = `<w:tr><w:trPr><w:tblHeader/><w:cantSplit/></w:trPr>${t.header.map((c, i) => cellXml(c, widths[i], true)).join('')}</w:tr>`;
  const rows = t.rows.map((r) => `<w:tr><w:trPr><w:cantSplit/></w:trPr>${r.map((c, i) => cellXml(c, widths[i], false)).join('')}</w:tr>`).join('');
  return `<w:tbl>${tblPr}<w:tblGrid>${grid}</w:tblGrid>${headerRow}${rows}</w:tbl><w:p/>`;
}

export function documentXml(model) {
  const landscape = Boolean(model.landscape);
  // A4: 11906 x 16838 twips; jidar 720 (0.5 inci).
  const pageW = landscape ? 16838 : 11906;
  const pageH = landscape ? 11906 : 16838;
  const margin = 720;
  const usable = pageW - margin * 2;
  const body = model.blocks.map((b) => {
    if (b.type === 'heading') return para({ runs: [{ text: b.text, bold: true }] }, { style: b.level === 2 ? 'Heading2' : 'Heading1', align: b.align });
    if (b.type === 'para') return para(typeof b.runs === 'string' || b.text !== undefined ? { runs: [{ text: b.text ?? b.runs, bold: b.bold, italic: b.italic, size: b.size }], align: b.align } : b);
    if (b.type === 'table') return table(b, usable);
    return '';
  }).join('');
  const sect = `<w:sectPr><w:pgSz w:w="${pageW}" w:h="${pageH}"${landscape ? ' w:orient="landscape"' : ''}/><w:pgMar w:top="${margin}" w:right="${margin}" w:bottom="${margin}" w:left="${margin}" w:header="360" w:footer="360" w:gutter="0"/></w:sectPr>`;
  return `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<w:document xmlns:w="${W_NS}"><w:body>${body}${sect}</w:body></w:document>`;
}

const STYLES = `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="${W_NS}">
<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Arial" w:hAnsi="Arial" w:cs="Arial" w:eastAsia="Arial"/><w:sz w:val="20"/><w:szCs w:val="20"/><w:lang w:val="ms-MY"/></w:rPr></w:rPrDefault><w:pPrDefault><w:pPr><w:spacing w:after="60" w:line="240" w:lineRule="auto"/></w:pPr></w:pPrDefault></w:docDefaults>
<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style>
<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:pPr><w:keepNext/><w:spacing w:before="120" w:after="120"/><w:jc w:val="center"/><w:outlineLvl w:val="0"/></w:pPr><w:rPr><w:b/><w:sz w:val="28"/></w:rPr></w:style>
<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:basedOn w:val="Normal"/><w:pPr><w:keepNext/><w:spacing w:before="160" w:after="80"/><w:outlineLvl w:val="1"/></w:pPr><w:rPr><w:b/><w:sz w:val="22"/></w:rPr></w:style>
</w:styles>`;

export function buildDocx(model, meta = {}) {
  const now = new Date().toISOString().replace(/\.\d+Z$/, 'Z');
  return zip([
    { name: '[Content_Types].xml', data: '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/><Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/><Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/></Types>' },
    { name: '_rels/.rels', data: '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/></Relationships>' },
    { name: 'word/_rels/document.xml.rels', data: '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>' },
    { name: 'word/document.xml', data: documentXml(model) },
    { name: 'word/styles.xml', data: STYLES },
    { name: 'docProps/core.xml', data: `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:title>${xmlEscape(meta.title ?? '')}</dc:title><dc:creator>${xmlEscape(meta.author ?? '')}</dc:creator><dc:description>Dijana oleh RPT &amp; RPH Generator 2027</dc:description><dcterms:created xsi:type="dcterms:W3CDTF">${now}</dcterms:created><dcterms:modified xsi:type="dcterms:W3CDTF">${now}</dcterms:modified></cp:coreProperties>` },
  ]);
}

export const DOCX_MIME = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
