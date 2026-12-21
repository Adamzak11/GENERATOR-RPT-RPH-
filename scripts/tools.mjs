// Muat turun alat ujian (Deno & PostgREST) ke folder .tools/ dengan semakan SHA-256.
// Hanya untuk ujian hujung-ke-hujung pada Linux x64. Tidak diperlukan untuk menggunakan aplikasi.
import { existsSync, mkdirSync, readFileSync, chmodSync, rmSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
export const TOOLS_DIR = join(ROOT, '.tools');

const TOOLS = {
  postgrest: {
    url: 'https://github.com/PostgREST/postgrest/releases/download/v12.2.3/postgrest-v12.2.3-linux-static-x64.tar.xz',
    sha256: '9f71269e61ac3a940281e93ff415760f5957e430e475ba4c3889f3ede7d5527c',
    archive: 'postgrest.tar.xz',
    extract: (dir, file) => execFileSync('tar', ['xJf', file, '-C', dir]),
    bin: 'postgrest',
  },
  deno: {
    url: 'https://registry.npmjs.org/@deno/linux-x64-glibc/-/linux-x64-glibc-2.9.9.tgz',
    sha256: 'daa591a2d98774954d623198bbd0372da46403e91fe223461e8ab0ac649817c6',
    archive: 'deno.tgz',
    extract: (dir, file) => execFileSync('tar', ['xzf', file, '-C', dir, '--strip-components=1', 'package/deno']),
    bin: 'deno',
  },
};

export function toolPath(name) {
  return join(TOOLS_DIR, TOOLS[name].bin);
}

export function toolsSupported() {
  return process.platform === 'linux' && process.arch === 'x64';
}

export function ensureTool(name) {
  const t = TOOLS[name];
  const bin = toolPath(name);
  if (existsSync(bin)) return bin;
  if (!toolsSupported()) throw new Error('Alat ujian hanya disokong pada Linux x64.');
  mkdirSync(TOOLS_DIR, { recursive: true });
  const file = join(TOOLS_DIR, t.archive);
  execFileSync('curl', ['-fsSL', '--retry', '3', '-o', file, t.url], { stdio: 'inherit' });
  const sum = createHash('sha256').update(readFileSync(file)).digest('hex');
  if (sum !== t.sha256) {
    rmSync(file, { force: true });
    throw new Error(`Checksum ${name} tidak sepadan (${sum}). Fail dibuang.`);
  }
  t.extract(TOOLS_DIR, file);
  rmSync(file, { force: true });
  chmodSync(bin, 0o755);
  return bin;
}

export function ensureTools() {
  return { postgrest: ensureTool('postgrest'), deno: ensureTool('deno') };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const t = ensureTools();
  console.log('✔ Alat sedia:', t);
}
