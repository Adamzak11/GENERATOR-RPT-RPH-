#!/usr/bin/env node
// Pangkalan data PostgreSQL setempat untuk MENGUJI migrasi dan polisi RLS.
// Tidak menyentuh projek Supabase sebenar.
//
//   node scripts/db-local.mjs test     → reset + jalankan semua ujian SQL
//   node scripts/db-local.mjs reset    → reset pangkalan data ujian sahaja
//   node scripts/db-local.mjs stop     → hentikan pelayan setempat

import { spawnSync } from 'node:child_process';
import { existsSync, readdirSync, mkdirSync, chmodSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const BASE = join(tmpdir(), 'rpt-rph-pgtest');
const DATA = join(BASE, 'data');
const SOCK = BASE;
const PORT = '54329';
export const DB = 'rpt_test';
export const SOCKET_DIR = BASE;
export const PG_PORT = PORT;

function findBin(name) {
  const candidates = ['/usr/lib/postgresql/17/bin', '/usr/lib/postgresql/16/bin', '/usr/lib/postgresql/15/bin', '/usr/local/bin', '/usr/bin'];
  for (const d of candidates) if (existsSync(join(d, name))) return join(d, name);
  return null;
}

export function postgresAvailable() {
  return Boolean(findBin('initdb') && findBin('pg_ctl') && findBin('psql'));
}

const isRoot = process.getuid && process.getuid() === 0;

function run(cmd, args, { asPg = false, input, allowFail = false } = {}) {
  const full = asPg && isRoot ? ['runuser', ['-u', 'postgres', '--', cmd, ...args]] : [cmd, args];
  const r = spawnSync(full[0], full[1], { encoding: 'utf8', input });
  if (r.status !== 0 && !allowFail) {
    const err = new Error(`${cmd} gagal:\n${r.stdout}\n${r.stderr}`);
    err.stdout = r.stdout;
    err.stderr = r.stderr;
    throw err;
  }
  return r;
}

function ensureServer() {
  if (!existsSync(BASE)) mkdirSync(BASE, { recursive: true });
  if (isRoot) {
    chmodSync(BASE, 0o777);
    run('chown', ['postgres', BASE]);
  }
  if (!existsSync(join(DATA, 'PG_VERSION'))) {
    run(findBin('initdb'), ['-D', DATA, '-U', 'postgres', '--auth=trust', '-E', 'UTF8', '--locale=C'], { asPg: true });
  }
  const status = run(findBin('pg_ctl'), ['-D', DATA, 'status'], { asPg: true, allowFail: true });
  if (status.status !== 0) {
    run(findBin('pg_ctl'), ['-D', DATA, '-l', join(BASE, 'server.log'), '-w', '-o', `-p ${PORT} -k ${SOCK} -c listen_addresses=''`, 'start'], { asPg: true });
  }
}

export function psql(db, args, opts = {}) {
  return run(findBin('psql'), ['-h', SOCK, '-p', PORT, '-U', 'postgres', '-d', db, '-v', 'ON_ERROR_STOP=1', '-q', '-X', ...args], opts);
}

export function migrationFiles() {
  const dir = join(ROOT, 'supabase', 'migrations');
  return readdirSync(dir).filter((f) => f.endsWith('.sql')).sort().map((f) => join(dir, f));
}

export function resetDb(db = DB) {
  ensureServer();
  psql('postgres', ['-c', `drop database if exists ${db} with (force)`]);
  psql('postgres', ['-c', `create database ${db}`]);
  psql(db, ['-f', join(ROOT, 'supabase', 'tests', 'supabase-stub.sql')]);
  for (const f of migrationFiles()) psql(db, ['-f', f]);
  psql(db, ['-f', join(ROOT, 'supabase', 'tests', 'helpers.sql')]);
}

/** Jalankan SQL dan pulangkan baris sebagai teks (lajur dipisahkan oleh tab). */
export function sqlRows(db, query) {
  const r = psql(db, ['-At', '-F', '\t', '-c', query]);
  return r.stdout.split('\n').filter((l) => l.length).map((l) => l.split('\t'));
}

export function testFiles() {
  const dir = join(ROOT, 'supabase', 'tests');
  return readdirSync(dir).filter((f) => f.endsWith('.test.sql')).sort().map((f) => join(dir, f));
}

export function runSqlTest(file, db = DB) {
  return psql(db, ['-f', file], { allowFail: true });
}

export function stop() {
  if (existsSync(join(DATA, 'PG_VERSION'))) run(findBin('pg_ctl'), ['-D', DATA, '-m', 'fast', 'stop'], { asPg: true, allowFail: true });
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const cmd = process.argv[2] || 'test';
  if (!postgresAvailable()) {
    console.error('PostgreSQL tidak dipasang. Ujian pangkalan data setempat tidak boleh dijalankan.');
    process.exit(1);
  }
  if (cmd === 'stop') { stop(); process.exit(0); }
  resetDb();
  console.log('✔ Migrasi berjaya dijalankan pada pangkalan data setempat.');
  if (cmd === 'test') {
    let failed = 0;
    for (const f of testFiles()) {
      resetDb();
      const r = runSqlTest(f);
      const name = f.split('/').pop();
      if (r.status === 0) console.log(`✔ ${name}`);
      else { failed++; console.error(`✖ ${name}\n${r.stderr}`); }
    }
    process.exit(failed ? 1 : 0);
  }
}
