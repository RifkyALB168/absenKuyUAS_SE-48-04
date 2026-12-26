import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  backfillJoinCodes,
  ensureJoinCode,
  formatJoinCode,
  generateJoinCode,
  joinCodeAlphabet,
  joinCodeLength,
  normalizeJoinCode,
} from './join-code.mjs';

/** Pool tiruan yang cukup untuk `ensureJoinCode` dan batas unik kode. */
function fakeDb(groups) {
  const rows = new Map(groups.map((g) => [g.id, { ...g }]));
  return {
    rows,
    async execute(sql, params) {
      if (sql.startsWith('SELECT join_code')) {
        const row = rows.get(Number(params[0]));
        return [row ? [{ join_code: row.join_code ?? null }] : []];
      }
      if (sql.startsWith('SELECT id')) {
        return [[...rows.values()].filter((r) => !r.join_code)];
      }
      const [code, id] = params;
      if ([...rows.values()].some((r) => r.join_code === code)) {
        throw Object.assign(new Error('dup'), { code: 'ER_DUP_ENTRY' });
      }
      const row = rows.get(Number(id));
      if (row && !row.join_code) row.join_code = code;
      return [{ affectedRows: 1 }];
    },
  };
}

test('kode acak memakai panjang dan alfabet yang disepakati', () => {
  const codes = new Set();
  for (let i = 0; i < 200; i += 1) {
    const code = generateJoinCode();
    assert.equal(code.length, joinCodeLength);
    for (const char of code) assert.ok(joinCodeAlphabet.includes(char));
    codes.add(code);
  }
  assert.ok(codes.size > 195, 'kode acak tidak boleh sering berulang');
});

test('masukan pengguna dinormalisasi dan bentuk rusak ditolak', () => {
  assert.equal(normalizeJoinCode(' abcd-efgh '), 'ABCDEFGH');
  assert.equal(normalizeJoinCode('ABCD EFGH'), 'ABCDEFGH');
  for (const bad of ['ABC', 'ABCDEFGHJ', 'ABCD0FGH', 'ABCDIFGH', '', null, 42]) {
    assert.equal(normalizeJoinCode(bad), null, String(bad));
  }
  assert.equal(formatJoinCode('ABCDEFGH'), 'ABCD-EFGH');
});

test('kode yang sudah ada tidak pernah diganti', async () => {
  const db = fakeDb([{ id: 1, join_code: 'AAAABBBB' }]);
  assert.equal(await ensureJoinCode(db, 1, { generate: () => 'CCCCDDDD' }), 'AAAABBBB');
  assert.equal(db.rows.get(1).join_code, 'AAAABBBB');
});

test('tabrakan kode dicoba ulang dengan kode baru', async () => {
  const db = fakeDb([
    { id: 1, join_code: 'AAAABBBB' },
    { id: 2, join_code: null },
  ]);
  const queue = ['AAAABBBB', 'CCCCDDDD'];
  const code = await ensureJoinCode(db, 2, { generate: () => queue.shift() });
  assert.equal(code, 'CCCCDDDD');
});

test('UKM yang tidak ada mengembalikan null', async () => {
  assert.equal(await ensureJoinCode(fakeDb([]), 9), null);
});

test('backfill hanya mengisi UKM tanpa kode dan aman diulang', async () => {
  const db = fakeDb([
    { id: 1, join_code: 'AAAABBBB' },
    { id: 2, join_code: null },
    { id: 3, join_code: null },
  ]);
  assert.equal(await backfillJoinCodes(db), 2);
  const after = [...db.rows.values()].map((r) => r.join_code);
  assert.equal(after[0], 'AAAABBBB');
  assert.equal(new Set(after).size, 3);
  assert.equal(await backfillJoinCodes(db), 0);
  assert.deepEqual([...db.rows.values()].map((r) => r.join_code), after);
});
