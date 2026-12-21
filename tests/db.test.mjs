// Ujian pangkalan data: migrasi + RLS + fungsi, pada PostgreSQL setempat.
// Dilangkau jika PostgreSQL tidak dipasang.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { postgresAvailable, resetDb, testFiles, runSqlTest } from '../scripts/db-local.mjs';

const skip = postgresAvailable() ? false : 'PostgreSQL tiada — ujian pangkalan data dilangkau';

for (const file of skip ? [] : testFiles()) {
  const name = file.split('/').pop();
  test(`pangkalan data: ${name}`, () => {
    resetDb();
    const r = runSqlTest(file);
    const passed = (r.stderr.match(/NOTICE:\s+lulus/g) || []).length;
    assert.equal(r.status, 0, r.stderr.split('\n').filter((l) => !/NOTICE:\s+lulus/.test(l)).join('\n'));
    assert.ok(passed > 0, 'tiada semakan dijalankan');
    console.log(`  ${name}: ${passed} semakan lulus`);
  });
}

test('pangkalan data tersedia', { skip }, () => {});
