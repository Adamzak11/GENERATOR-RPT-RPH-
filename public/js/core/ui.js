// Komponen UI kecil: notifikasi, dialog pengesahan, keadaan memuat.
import { h, fill, append } from './dom.js';
import { friendlyError } from './errors.js';

let toastBox = null;

export function toast(message, type = 'ok') {
  if (!toastBox) {
    toastBox = h('div', { class: 'toasts', role: 'status', 'aria-live': 'polite' });
    document.body.append(toastBox);
  }
  const t = h('div', { class: `toast toast-${type}` }, message);
  append(toastBox, t);
  setTimeout(() => t.remove(), type === 'error' ? 8000 : 4000);
}

export function toastError(err) {
  toast(friendlyError(err), 'error');
}

/** Dialog pengesahan. Pulangkan Promise<boolean>. */
export function confirmDialog({ title, message, confirmText = 'Ya', cancelText = 'Batal', danger = false }) {
  return new Promise((resolve) => {
    const dlg = h('dialog', { class: 'dialog', 'aria-labelledby': 'dlg-title' },
      h('h2', { id: 'dlg-title' }, title),
      h('p', {}, message),
      h('div', { class: 'actions' },
        h('button', { type: 'button', class: 'button button-secondary', onclick: () => close(false) }, cancelText),
        h('button', { type: 'button', class: danger ? 'button button-danger' : 'button', onclick: () => close(true) }, confirmText),
      ));
    function close(v) {
      dlg.close();
      dlg.remove();
      resolve(v);
    }
    dlg.addEventListener('cancel', (e) => { e.preventDefault(); close(false); });
    document.body.append(dlg);
    dlg.showModal();
  });
}

/** Dialog dengan borang. fields: [{ name, label, type, value, required, options, help }]. Pulangkan nilai atau null. */
export function formDialog({ title, intro, fields, submitText = 'Simpan' }) {
  return new Promise((resolve) => {
    const form = h('form', { method: 'dialog', class: 'form' },
      intro ? h('p', { class: 'muted' }, intro) : null,
      fields.map((f) => field(f)),
      h('div', { class: 'actions' },
        h('button', { type: 'button', class: 'button button-secondary', onclick: () => close(null) }, 'Batal'),
        h('button', { type: 'submit', class: 'button' }, submitText)));
    const dlg = h('dialog', { class: 'dialog', 'aria-label': title }, h('h2', {}, title), form);
    form.addEventListener('submit', (e) => {
      e.preventDefault();
      if (!form.reportValidity()) return;
      const out = {};
      for (const f of fields) {
        const el = form.elements[f.name];
        out[f.name] = f.type === 'checkbox' ? el.checked : String(el.value).trim();
      }
      close(out);
    });
    function close(v) {
      dlg.close();
      dlg.remove();
      resolve(v);
    }
    dlg.addEventListener('cancel', (e) => { e.preventDefault(); close(null); });
    document.body.append(dlg);
    dlg.showModal();
  });
}

/** Medan borang berlabel. */
export function field({ name, label, type = 'text', value = '', required = false, options = null, help = '',
  maxlength, min, max, rows, placeholder, pattern, disabled }) {
  const id = `f-${name}-${Math.random().toString(36).slice(2, 8)}`;
  let input;
  if (options) {
    input = h('select', { id, name, required, disabled },
      options.map((o) => h('option', { value: o.value, selected: String(o.value) === String(value) }, o.label)));
  } else if (type === 'textarea') {
    input = h('textarea', { id, name, required, maxlength, rows: rows || 4, placeholder, disabled });
    input.value = value ?? '';
  } else if (type === 'checkbox') {
    input = h('input', { id, name, type: 'checkbox', checked: Boolean(value), disabled });
    return h('div', { class: 'field field-check' }, input, h('label', { for: id }, label));
  } else {
    input = h('input', { id, name, type, value: value ?? '', required, maxlength, min, max, placeholder, pattern, disabled });
  }
  return h('div', { class: 'field' },
    h('label', { for: id }, label, required ? h('span', { class: 'req', 'aria-hidden': 'true' }, ' *') : null),
    input,
    help ? h('small', { class: 'help' }, help) : null);
}

export function loading(el, text = 'Memuatkan…') {
  fill(el, h('p', { class: 'loading', role: 'status' }, text));
}

export function emptyState(text, action = null) {
  return h('div', { class: 'empty' }, h('p', {}, text), action);
}

export function badge(text, kind = 'neutral') {
  return h('span', { class: `badge badge-${kind}` }, text);
}

/** Jalankan tindakan async dengan butang dilumpuhkan sementara. */
export async function busy(button, fn) {
  const old = button.textContent;
  button.disabled = true;
  button.textContent = 'Sila tunggu…';
  try {
    return await fn();
  } finally {
    button.disabled = false;
    button.textContent = old;
  }
}

export function table(headers, rows, { caption } = {}) {
  return h('div', { class: 'table-wrap' },
    h('table', { class: 'table' },
      caption ? h('caption', {}, caption) : null,
      h('thead', {}, h('tr', {}, headers.map((x) => h('th', { scope: 'col' }, x)))),
      h('tbody', {}, rows)));
}
