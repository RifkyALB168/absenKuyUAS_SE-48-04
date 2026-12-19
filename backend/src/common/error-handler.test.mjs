import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

import { jsonErrorHandler } from './error-handler.mjs';

function fakeRes() {
  const res = {
    headersSent: false,
    statusCode: null,
    body: undefined,
    status(code) {
      res.statusCode = code;
      return res;
    },
    json(payload) {
      res.body = payload;
      return res;
    },
  };
  return res;
}

test('jsonErrorHandler menjawab error tak terduga sebagai JSON 500 tanpa detail', () => {
  const res = fakeRes();
  const req = { method: 'GET', baseUrl: '', path: '/boom' };
  const error = new Error('rahasia internal database');

  jsonErrorHandler(error, req, res, () => assert.fail('next tidak boleh dipanggil'));

  assert.equal(res.statusCode, 500);
  assert.deepEqual(res.body, {
    code: 'SERVER_ERROR',
    message: 'Terjadi kesalahan pada server.',
  });
  assert.equal(JSON.stringify(res.body).includes(error.message), false);
});

test('jsonErrorHandler meneruskan error ke next saat headersSent', () => {
  const res = fakeRes();
  res.headersSent = true;
  let forwarded;
  const error = new Error('tidak bisa menulis respons');

  jsonErrorHandler(error, { method: 'GET', baseUrl: '', path: '/boom' }, res, (err) => {
    forwarded = err;
  });

  assert.equal(forwarded, error);
});

test('server.mjs mendaftarkan jsonErrorHandler setelah route terakhir', () => {
  const server = readFileSync(new URL('../../server.mjs', import.meta.url), 'utf8');

  assert.match(server, /jsonErrorHandler/);
  assert.match(server, /app\.use\(jsonErrorHandler\)/);
  assert.ok(
    server.indexOf('app.use(jsonErrorHandler)') > server.indexOf('app.use(createLeavesRouter'),
    'jsonErrorHandler harus didaftarkan setelah createLeavesRouter',
  );
});
