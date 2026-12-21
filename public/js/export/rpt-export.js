// Eksport RPT & RPH ke Word / Excel (dijana dalam pelayar — tiada fail disimpan di pelayan).
import { buildDocx, DOCX_MIME } from './docx.js';
import { buildXlsx, XLSX_MIME } from './xlsx.js';
import { downloadBytes, safeFilename } from './zip.js';
import { rptModel, rptSheet, rphModel } from './models.js';

export function downloadRptDocx(data, profile) {
  const model = rptModel(data, profile);
  downloadBytes(buildDocx(model, { title: model.title, author: profile?.full_name }), `${safeFilename(model.title)}.docx`, DOCX_MIME);
}

export function downloadRptXlsx(data, profile) {
  const sheet = rptSheet(data, profile);
  downloadBytes(buildXlsx([sheet], { title: sheet.title, author: profile?.full_name }), `${safeFilename(sheet.title)}.xlsx`, XLSX_MIME);
}

export function downloadRphDocx(data, profile) {
  const model = rphModel(data, profile);
  downloadBytes(buildDocx(model, { title: model.title, author: profile?.full_name }),
    `${safeFilename(`RPH_${data.doc.lesson_date}_${model.title}`)}.docx`, DOCX_MIME);
}
