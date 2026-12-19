import assert from 'node:assert/strict';
import test from 'node:test';

import {
  createCreateEventHandler,
  createGetEventHandler,
  createListEventsHandler,
  createPatchEventHandler,
  registerEventsRoutes,
} from './route.mjs';

function makeRes() {
  return {
    statusCode: 200,
    headers: {},
    body: null,
    setHeader(key, value) {
      this.headers[key] = value;
    },
    status(code) {
      this.statusCode = code;
      return this;
    },
    json(payload) {
      this.body = payload;
      return this;
    },
  };
}

function passthroughNext(error) {
  throw error;
}

const publishedRow = {
  id: 101,
  group_id: 7,
  title: 'Rapat Pleno UKM Robotika',
  description: 'Pembahasan agenda semester',
  schedule: '2026-12-01T09:00:00.000000Z',
  window_open: '2026-12-01T08:30:00.000000Z',
  window_close: '2026-12-01T09:30:00.000000Z',
  lat: -6.97321,
  lng: 107.63034,
  address: 'Gedung TULT Lt. 3',
  radius_m: 50,
  status: 'published',
  creator_id: 10,
  created_at: '2026-11-20T04:15:00.000000Z',
  updated_at: '2026-11-20T04:15:00.000000Z',
};

const cancelledRow = { ...publishedRow, id: 102, status: 'cancelled' };

const timestampColumns = new Set([
  'schedule',
  'window_open',
  'window_close',
  'created_at',
  'updated_at',
]);

// MySQL returns BIGINT/DOUBLE columns as numbers; the route passes path
// params as strings, so the fake pool must coerce the same way.
const numericColumns = new Set(['group_id', 'lat', 'lng', 'radius_m', 'creator_id']);

// Route writes MySQL DATETIME strings (space-separated, no zone); `new Date`
// would parse those as local time, so treat them as UTC explicitly.
function sqlFormToUtc(value) {
  return typeof value === 'string' && /^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$/.test(value)
    ? `${value.replace(' ', 'T')}Z`
    : value;
}

// Format value the way MySQL DATE_FORMAT(..., '%Y-%m-%dT%H:%i:%s.%fZ') would.
function asMysqlTimestamp(value) {
  const parsed = new Date(sqlFormToUtc(value));
  if (!Number.isFinite(+parsed)) return value;
  return parsed.toISOString().replace(/\.\d{3}Z$/, '.000000Z');
}

// Fake pool: MySQL subset for the exact SQL shapes route.mjs emits
// (role lookup, events access join, existence probe, INSERT, UPDATE). Same
// injected-pool shape as backend/src/history/route.test.mjs; zero infra.
function makePool({ membership, rows = [] } = {}) {
  const events = rows.map((row) => ({ ...row }));
  const state = {
    calls: [],
    events,
    membership,
    nextId: rows.length ? 201 : 101,
  };

  return {
    state,
    async execute(sql, params) {
      const text = sql.replace(/\s+/g, ' ').trim();
      state.calls.push({ sql: text, params });
      if (process.env.EVENTS_POOL_DEBUG) {
        console.error('POOL>', text, JSON.stringify(params));
      }

      const insert = /^INSERT INTO events \(([^)]+)\) VALUES \((.*)\)$/is.exec(text);
      if (insert) {
        const columns = insert[1].split(',').map((name) => name.trim());
        const valueTokens = insert[2].split(',').map((token) => token.trim());
        const inserted = { id: state.nextId++ };
        let paramIndex = 0;
        columns.forEach((column, index) => {
          const token = valueTokens[index];
          let value;
          if (token === '?') {
            value = params[paramIndex++];
          } else if (/^'[^']*'$/.test(token)) {
            value = token.slice(1, -1);
          } else {
            value = token;
          }
          inserted[column] = timestampColumns.has(column)
            ? sqlFormToUtc(value)
            : numericColumns.has(column)
              ? Number(value)
              : value;
        });
        inserted.created_at = '2026-11-20T04:15:00.000000Z';
        inserted.updated_at = '2026-11-20T04:15:00.000000Z';
        events.push(inserted);
        return [{ insertId: inserted.id }];
      }

      if (/^UPDATE events SET /i.test(text)) {
        const [setPart] = text.split(/ WHERE id = \?/i);
        const columns = [...setPart.matchAll(/([a-z_]+) = \?/g)].map((m) => m[1]);
        const target = events.find((row) => String(row.id) === String(params.at(-1)));
        columns.forEach((column, index) => {
          const value = params[index];
          target[column] = timestampColumns.has(column)
            ? asMysqlTimestamp(value)
            : value;
        });
        target.updated_at = '2026-11-20T05:00:00.000000Z';
        return [{ affectedRows: 1 }];
      }

      if (/SELECT 1 AS event_exists FROM events WHERE id = \?/i.test(text)) {
        return events.some((row) => String(row.id) === String(params[0]))
          ? [[{ event_exists: 1 }]]
          : [[]];
      }

      if (/FROM events e\b/i.test(text)) {
        // Access-join SELECT (list/detail/patch) requires membership; the
        // plain post-write fetch has no JOIN and is always served.
        const accessJoin = /JOIN user_groups g ON g.id = e\.group_id/i.test(text);
        if (accessJoin && !state.membership) return [[]];
        const rowsOut = events.filter((row) =>
          /e\.group_id = \?/i.test(text)
            ? String(row.group_id) === String(params.at(-1)) &&
              (!/AND e\.status <> 'cancelled'/i.test(text) || row.status !== 'cancelled')
            : String(row.id) === String(params.at(-1)),
        );
        return [rowsOut.map((row) => ({ ...row, role: state.membership?.role }))];
      }

      if (/FROM user_groups g\b/i.test(text)) {
        return state.membership ? [[{ role: state.membership.role }]] : [[]];
      }

      return [[]];
    },
  };
}

const validCreateBody = {
  title: 'Sosialisasi Kepengurusan',
  description: 'Perkenalan pengurus baru',
  schedule: '2026-12-05T10:00:00Z',
  window_open: '2026-12-05T09:30:00Z',
  window_close: '2026-12-05T10:30:00Z',
  lat: -6.97321,
  lng: 107.63034,
  radius_m: 30,
  address: null,
};

const groupOf = (userId, pathId) => ({ user: { id: userId }, params: { id: pathId } });

test('K1 list: member aktif pada grup tanpa event mendapat { data: [] }', async () => {
  const pool = makePool({ membership: { role: 'user' } });
  const res = makeRes();

  await createListEventsHandler({ pool })(groupOf(10, '7'), res, passthroughNext);

  assert.equal(res.statusCode, 200);
  assert.deepEqual(res.body, { data: [] });
});

test('K1 list: status cancelled dikecualikan dari daftar', async () => {
  const pool = makePool({
    membership: { role: 'user' },
    rows: [publishedRow, cancelledRow],
  });
  const res = makeRes();

  await createListEventsHandler({ pool })(groupOf(10, '7'), res, passthroughNext);

  assert.equal(res.statusCode, 200);
  assert.deepEqual(
    res.body.data.map((event) => event.id),
    [101],
  );
});

test('K1/K6 list: read lintas UKM menghasilkan 403 FORBIDDEN', async () => {
  const pool = makePool({ membership: null, rows: [publishedRow] });
  const res = makeRes();

  await createListEventsHandler({ pool })(groupOf(99, '7'), res, passthroughNext);

  assert.equal(res.statusCode, 403);
  assert.equal(res.body.code, 'FORBIDDEN');
});

test('K2 create: radius_m tepat 30 diterima, event published dengan id dan timestamps', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const res = makeRes();

  await createCreateEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '7' }, body: validCreateBody },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 201);
  assert.equal(res.body.data.id, 201);
  assert.equal(res.body.data.group_id, 7);
  assert.equal(res.body.data.radius_m, 30);
  assert.equal(res.body.data.status, 'published');
  assert.equal(res.body.data.creator_id, 10);
  assert.equal(res.body.data.address, null);
  assert.equal(res.body.data.window_open, '2026-12-05T09:30:00Z');
  assert.equal(res.body.data.window_close, '2026-12-05T10:30:00Z');
  assert.equal(res.body.data.created_at, '2026-11-20T04:15:00.000000Z');
  assert.equal(res.body.data.updated_at, '2026-11-20T04:15:00.000000Z');
});

test('K2/K6 create: radius_m 29 ditolak RADIUS_TOO_SMALL tanpa INSERT', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const res = makeRes();

  await createCreateEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '7' }, body: { ...validCreateBody, radius_m: 29 } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 400);
  assert.equal(res.body.code, 'RADIUS_TOO_SMALL');
  assert.equal(pool.state.calls.some((c) => /^INSERT/i.test(c.sql)), false);
});

test('K2/K6 create: window_close sama dengan window_open ditolak INVALID_SCHEDULE', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const res = makeRes();

  await createCreateEventHandler({ pool })(
    {
      user: { id: 10 },
      params: { id: '7' },
      body: { ...validCreateBody, window_close: '2026-12-05T09:30:00Z' },
    },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 400);
  assert.equal(res.body.code, 'INVALID_SCHEDULE');
});

test('K2/K6 create: lat di luar rentang ditolak INVALID_LOCATION', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const res = makeRes();

  await createCreateEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '7' }, body: { ...validCreateBody, lat: 95 } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 400);
  assert.equal(res.body.code, 'INVALID_LOCATION');
});

test('K2 create: address null diterima, never rejected', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const res = makeRes();

  await createCreateEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '7' }, body: { ...validCreateBody, address: null } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 201);
});

test('K2/K6 create: anggota biasa (non-Pengurus) ditolak 403 tanpa INSERT', async () => {
  const pool = makePool({ membership: { role: 'user' }, rows: [publishedRow] });
  const res = makeRes();

  await createCreateEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '7' }, body: validCreateBody },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 403);
  assert.equal(res.body.code, 'FORBIDDEN');
  assert.equal(pool.state.calls.some((c) => /^INSERT/i.test(c.sql)), false);
});

test('K2/K6 create: tulis lintas UKM ditolak 403 FORBIDDEN', async () => {
  const pool = makePool({ membership: null, rows: [publishedRow] });
  const res = makeRes();

  await createCreateEventHandler({ pool })(
    { user: { id: 99 }, params: { id: '7' }, body: validCreateBody },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 403);
  assert.equal(res.body.code, 'FORBIDDEN');
});

test('K3 detail: member aktif mendapat event lengkap dengan window timestamps', async () => {
  const pool = makePool({ membership: { role: 'user' }, rows: [publishedRow] });
  const res = makeRes();

  await createGetEventHandler({ pool })(groupOf(10, '101'), res, passthroughNext);

  assert.equal(res.statusCode, 200);
  assert.equal(res.body.data.id, 101);
  assert.equal(res.body.data.group_id, 7);
  assert.equal(res.body.data.window_open, '2026-12-01T08:30:00.000000Z');
  assert.equal(res.body.data.window_close, '2026-12-01T09:30:00.000000Z');
});

test('K3 detail: id tidak dikenal menghasilkan 404 NOT_FOUND', async () => {
  const pool = makePool({ membership: { role: 'user' }, rows: [publishedRow] });
  const res = makeRes();

  await createGetEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '999' } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 404);
  assert.equal(res.body.code, 'NOT_FOUND');
});

test('K3 detail: event cancelled tetap 200 (hanya daftar yang mengecualikan)', async () => {
  const pool = makePool({ membership: { role: 'user' }, rows: [cancelledRow] });
  const res = makeRes();

  await createGetEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '102' } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 200);
  assert.equal(res.body.data.status, 'cancelled');
});

test('K3/K6 detail: read event milik UKM lain menghasilkan 403 FORBIDDEN', async () => {
  const pool = makePool({ membership: null, rows: [publishedRow] });
  const res = makeRes();

  await createGetEventHandler({ pool })(
    { user: { id: 99 }, params: { id: '101' } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 403);
  assert.equal(res.body.code, 'FORBIDDEN');
});

test('K4 patch: respons memuat window_open/window_close yang sudah diperbarui', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const res = makeRes();

  await createPatchEventHandler({ pool })(
    {
      user: { id: 10 },
      params: { id: '101' },
      body: { window_open: '2026-12-01T10:00:00Z', window_close: '2026-12-01T11:30:00Z' },
    },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 200);
  assert.equal(res.body.data.window_open, '2026-12-01T10:00:00.000000Z');
  assert.equal(res.body.data.window_close, '2026-12-01T11:30:00.000000Z');
  assert.equal(pool.state.events[0].window_close, '2026-12-01T11:30:00.000000Z');
});

test('K4 patch: status cancelled boleh dipasang dan terekam', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const res = makeRes();

  await createPatchEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '101' }, body: { status: 'cancelled' } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 200);
  assert.equal(res.body.data.status, 'cancelled');
  assert.equal(pool.state.events[0].status, 'cancelled');
});

test('K4/K6 patch: non-Pengurus ditolak 403 tanpa UPDATE', async () => {
  const pool = makePool({ membership: { role: 'user' }, rows: [publishedRow] });
  const res = makeRes();

  await createPatchEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '101' }, body: { title: 'Judul baru' } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 403);
  assert.equal(res.body.code, 'FORBIDDEN');
  assert.equal(pool.state.calls.some((c) => /^UPDATE/i.test(c.sql)), false);
});

test('K4/K6 patch: tulis lintas UKM ditolak 403 tanpa UPDATE', async () => {
  const pool = makePool({ membership: null, rows: [publishedRow] });
  const res = makeRes();

  await createPatchEventHandler({ pool })(
    { user: { id: 99 }, params: { id: '101' }, body: { title: 'Judul baru' } },
    res,
    passthroughNext,
  );

  assert.equal(res.statusCode, 403);
  assert.equal(res.body.code, 'FORBIDDEN');
  assert.equal(pool.state.calls.some((c) => /^UPDATE/i.test(c.sql)), false);
});

test('K4 patch: dua PATCH konkuren last-write-wins, tanpa lock dan tanpa versi', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const handler = createPatchEventHandler({ pool });
  const resA = makeRes();
  const resB = makeRes();

  await Promise.all([
    handler(
      {
        user: { id: 10 },
        params: { id: '101' },
        body: { window_open: '2026-12-01T10:00:00Z', window_close: '2026-12-01T11:00:00Z' },
      },
      resA,
      passthroughNext,
    ),
    handler(
      {
        user: { id: 10 },
        params: { id: '101' },
        body: { window_open: '2026-12-01T12:00:00Z', window_close: '2026-12-01T13:00:00Z' },
      },
      resB,
      passthroughNext,
    ),
  ]);

  const updates = pool.state.calls.filter((c) => /^UPDATE/i.test(c.sql));
  assert.equal(updates.length, 2);
  assert.equal(resA.statusCode, 200);
  assert.equal(resB.statusCode, 200);
  const lastUpdate = updates.at(-1);
  const columns = [...lastUpdate.sql.matchAll(/([a-z_]+) = \?/g)].map((m) => m[1]);
  assert.equal(
    pool.state.events[0].window_close,
    asMysqlTimestamp(lastUpdate.params[columns.indexOf('window_close')]),
  );
  assert.equal(pool.state.events[0].window_close, '2026-12-01T13:00:00.000000Z');
});

test('K2/K4: INSERT dan PATCH mengirim waktu dalam format DATETIME UTC MySQL', async () => {
  const pool = makePool({ membership: { role: 'pengurus_ukm' }, rows: [publishedRow] });
  const createRes = makeRes();

  await createCreateEventHandler({ pool })(
    { user: { id: 10 }, params: { id: '7' }, body: validCreateBody },
    createRes,
    passthroughNext,
  );

  const insertCall = pool.state.calls.find((c) => /^INSERT INTO events/i.test(c.sql));
  const insertColumns = /^INSERT INTO events \(([^)]+)\)/i
    .exec(insertCall.sql)[1]
    .split(',')
    .map((name) => name.trim());
  const insertValue = (column) => insertCall.params[insertColumns.indexOf(column)];
  assert.equal(insertValue('schedule'), '2026-12-05 10:00:00');
  assert.equal(insertValue('window_open'), '2026-12-05 09:30:00');
  assert.equal(insertValue('window_close'), '2026-12-05 10:30:00');

  const patchRes = makeRes();
  await createPatchEventHandler({ pool })(
    {
      user: { id: 10 },
      params: { id: '101' },
      body: {
        schedule: '2026-12-01T09:00:00Z',
        window_open: '2026-12-01T10:00:00Z',
        window_close: '2026-12-01T11:30:00Z',
      },
    },
    patchRes,
    passthroughNext,
  );

  const updateCall = pool.state.calls.find((c) => /^UPDATE events/i.test(c.sql));
  const updateColumns = [...updateCall.sql.matchAll(/([a-z_]+) = \?/g)].map((m) => m[1]);
  const updateValue = (column) => updateCall.params[updateColumns.indexOf(column)];
  assert.equal(updateValue('schedule'), '2026-12-01 09:00:00');
  assert.equal(updateValue('window_open'), '2026-12-01 10:00:00');
  assert.equal(updateValue('window_close'), '2026-12-01 11:30:00');
});

test('K5: id path yang tidak cocok /^[1-9]\\d{0,19}$/ menghasilkan 400 INVALID_REQUEST', async () => {
  const handlers = [
    createListEventsHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
    createCreateEventHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
    createGetEventHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
    createPatchEventHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
  ];

  for (const handler of handlers) {
    for (const id of ['0', '-5', 'abc', '', '01']) {
      const res = makeRes();
      await handler(
        { user: { id: 10 }, params: { id }, body: validCreateBody },
        res,
        passthroughNext,
      );
      assert.equal(res.statusCode, 400, `id=${JSON.stringify(id)}`);
      assert.equal(res.body.code, 'INVALID_REQUEST');
    }
  }
});

test('K6: permintaan tanpa req.user menghasilkan 401 UNAUTHENTICATED', async () => {
  const handlers = [
    createListEventsHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
    createCreateEventHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
    createGetEventHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
    createPatchEventHandler({ pool: makePool({ membership: { role: 'pengurus_ukm' } }) }),
  ];

  for (const handler of handlers) {
    const res = makeRes();
    await handler({ params: { id: '101' }, body: validCreateBody }, res, passthroughNext);
    assert.equal(res.statusCode, 401);
    assert.equal(res.body.code, 'UNAUTHENTICATED');
  }
});

test('registerEventsRoutes memasang keempat endpoint pada router', () => {
  const registered = [];
  const router = {
    get: (path, ...handlers) => registered.push(['GET', path, handlers.length]),
    post: (path, ...handlers) => registered.push(['POST', path, handlers.length]),
    patch: (path, ...handlers) => registered.push(['PATCH', path, handlers.length]),
  };
  const authenticate = (req, res, next) => next();
  const pool = makePool({ membership: { role: 'pengurus_ukm' } });

  registerEventsRoutes(router, { authenticate, pool });

  assert.deepEqual(registered, [
    ['GET', '/groups/:id/events', 2],
    ['POST', '/groups/:id/events', 2],
    ['GET', '/events/:id', 2],
    ['PATCH', '/events/:id', 2],
  ]);
});
