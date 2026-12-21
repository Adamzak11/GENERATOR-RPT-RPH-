// Pembantu DOM yang SELAMAT: semua teks dimasukkan sebagai textContent (bukan innerHTML),
// jadi data pengguna tidak boleh menyuntik HTML/skrip (XSS).

/**
 * Cipta elemen. h('a', { href: '/x', class: 'button' }, 'Teks', anakLain)
 * - Atribut bermula "on" (cth. onclick) dipasang sebagai pendengar acara.
 * - Nilai null/undefined/false diabaikan.
 */
export function h(tag, attrs = {}, ...children) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs || {})) {
    if (v === null || v === undefined || v === false) continue;
    if (k.startsWith('on') && typeof v === 'function') {
      el.addEventListener(k.slice(2).toLowerCase(), v);
    } else if (k === 'class') {
      el.className = v;
    } else if (k === 'dataset') {
      Object.assign(el.dataset, v);
    } else if (k === 'value' && 'value' in el) {
      el.value = v;
    } else if (k === 'checked' || k === 'selected' || k === 'disabled' || k === 'required' || k === 'hidden') {
      el[k] = Boolean(v);
    } else {
      if (k === 'href' || k === 'src' || k === 'action') {
        const s = String(v).trim().toLowerCase();
        if (s.startsWith('javascript:') || s.startsWith('data:')) continue; // sekat URL berbahaya
      }
      el.setAttribute(k, v === true ? '' : String(v));
    }
  }
  append(el, children);
  return el;
}

/** Tambah anak dengan selamat (null/false diabaikan, tatasusunan diratakan, teks sebagai textContent). */
export function append(el, ...children) {
  for (const c of children.flat(Infinity)) {
    if (c === null || c === undefined || c === false) continue;
    el.append(c instanceof Node ? c : document.createTextNode(String(c)));
  }
  return el;
}

export function clear(el) {
  while (el.firstChild) el.removeChild(el.firstChild);
  return el;
}

/** Kosongkan elemen kemudian isi semula dengan selamat. */
export function fill(el, ...children) {
  return append(clear(el), ...children);
}

export function qs(sel, root = document) {
  return root.querySelector(sel);
}

/** Ambil nilai borang sebagai objek (rentetan dipangkas). */
export function formValues(form) {
  const out = {};
  for (const [k, v] of new FormData(form).entries()) out[k] = typeof v === 'string' ? v.trim() : v;
  return out;
}

export function param(name) {
  return new URLSearchParams(location.search).get(name);
}

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export function uuidParam(name) {
  const v = param(name);
  return v && UUID_RE.test(v) ? v : null;
}
