const { test, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const { createPool, migrate } = require('../src/db');
const { createApp } = require('../src/app');
const { LiveUpdates } = require('../src/live');

// These tests need a real PostgreSQL, because row locks are what they check.
const DATABASE_URL = process.env.TEST_DATABASE_URL ?? 'postgres://bidkaro:bidkaro@localhost:5432/bidkaro_test';
if (!new URL(DATABASE_URL).pathname.endsWith('_test')) {
  throw new Error('These tests empty the database, so its name must end in _test');
}

let pool, live, server, base;

before(async () => {
  pool = createPool(DATABASE_URL);
  await migrate(pool);
  live = new LiveUpdates(pool, DATABASE_URL);
  await live.start();
  server = createApp(pool, live).listen(0);
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}`;
});
after(async () => {
  await live.stop();
  await new Promise((resolve) => server.close(resolve));
  await pool.end();
});
beforeEach(() => pool.query('TRUNCATE users, sessions, items, bids RESTART IDENTITY CASCADE'));

async function call(method, path, { token, body } = {}) {
  const res = await fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token && { Authorization: `Bearer ${token}` }) },
    body: body && JSON.stringify(body),
  });
  return { status: res.status, body: await res.json() };
}
const PASSWORD = 'test-pass-123';
async function person(name) {
  const res = await call('POST', '/api/register', { body: { name, email: `${name}@example.com`, password: PASSWORD } });
  assert.equal(res.status, 201);
  return res.body.token;
}
const ITEM = { title: 'Old camera', description: 'Works', category: 'Cameras', startPrice: 1000, minStep: 100, durationHours: 24 };
async function listing(token, changes = {}) {
  const res = await call('POST', '/api/items', { token, body: { ...ITEM, ...changes } });
  assert.equal(res.status, 201);
  return res.body.id;
}
const bid = (token, id, amount) => call('POST', `/api/items/${id}/bids`, { token, body: { amount } });

test('a person can register, log in, and is refused with a wrong password', async () => {
  await person('asha');
  const ok = await call('POST', '/api/login', { body: { email: 'ASHA@example.com', password: PASSWORD } });
  assert.equal(ok.status, 200);
  assert.equal(ok.body.user.name, 'asha');
  const wrong = await call('POST', '/api/login', { body: { email: 'asha@example.com', password: 'nope' } });
  const unknown = await call('POST', '/api/login', { body: { email: 'who@example.com', password: 'nope' } });
  assert.equal(wrong.status, 401);
  assert.deepEqual(wrong.body, unknown.body);
});

test('an email can be used once', async () => {
  await person('asha');
  const again = await call('POST', '/api/register', { body: { name: 'Other', email: 'asha@example.com', password: PASSWORD } });
  assert.equal(again.status, 409);
});

test('passwords and tokens are not stored as they are', async () => {
  const token = await person('asha');
  const user = (await pool.query('SELECT password_hash FROM users')).rows[0];
  const session = (await pool.query('SELECT token_hash FROM sessions')).rows[0];
  assert.ok(!user.password_hash.includes(PASSWORD));
  assert.notEqual(session.token_hash, token);
});

test('listing and bidding need a login, and an expired login stops working', async () => {
  const token = await person('asha');
  assert.equal((await call('POST', '/api/items', { body: ITEM })).status, 401);
  assert.equal((await bid('0'.repeat(64), 1, 1000)).status, 401);
  await pool.query(`UPDATE sessions SET expires_at = now() - interval '1 second'`);
  assert.equal((await call('GET', '/api/me/bids', { token })).status, 401);
});

test('bad input is refused', async () => {
  const token = await person('asha');
  const bad = [{ title: 'x' }, { startPrice: 10.5 }, { startPrice: -5 }, { startPrice: '1000' }, { category: 'Cars' }, { durationHours: 0 }];
  for (const change of bad) {
    const res = await call('POST', '/api/items', { token, body: { ...ITEM, ...change } });
    assert.equal(res.status, 400, JSON.stringify(change));
  }
  const notJson = await fetch(`${base}/api/login`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{' });
  assert.equal(notJson.status, 400);
  for (const id of ['999', 'abc', '99999999999999']) {
    assert.equal((await call('GET', `/api/items/${id}`)).status, 404);
  }
});

test('the first bid can equal the start price, later bids must add the step', async () => {
  const [asha, ravi, meera] = [await person('asha'), await person('ravi'), await person('meera')];
  const id = await listing(asha);
  assert.equal((await bid(ravi, id, 999)).body.error, 'BID_TOO_LOW');
  assert.equal((await bid(ravi, id, 1000)).status, 201);
  const low = await bid(meera, id, 1099);
  assert.equal(low.status, 409);
  assert.equal(low.body.nextBid, 1100);
  const ok = await bid(meera, id, 1100);
  assert.equal(ok.body.currentPrice, 1100);
  assert.equal(ok.body.highestBidderName, 'meera');
  assert.deepEqual(ok.body.bids.map((b) => b.amount), [1100, 1000]);
});

test('sellers cannot bid on their own item, and the leader cannot outbid themselves', async () => {
  const [asha, ravi] = [await person('asha'), await person('ravi')];
  const id = await listing(asha);
  assert.equal((await bid(asha, id, 1000)).body.error, 'OWN_ITEM');
  await bid(ravi, id, 1000);
  assert.equal((await bid(ravi, id, 2000)).body.error, 'ALREADY_HIGHEST');
});

test('50 people bid the same amount at the same moment: exactly 1 gets it', async () => {
  const id = await listing(await person('asha'));
  const people = await Promise.all(Array.from({ length: 50 }, (_, i) => person(`p${i}`)));
  const results = await Promise.all(people.map((token) => bid(token, id, 1000)));
  assert.equal(results.filter((r) => r.status === 201).length, 1);
  assert.equal(results.filter((r) => r.body.error === 'BID_TOO_LOW').length, 49);
  const { body } = await call('GET', `/api/items/${id}`);
  assert.equal(body.bidCount, 1);
  assert.equal(body.currentPrice, 1000);
});

test('50 different bids at the same moment: the highest always wins and the price never drops', async () => {
  const id = await listing(await person('asha'));
  const people = await Promise.all(Array.from({ length: 50 }, (_, i) => person(`p${i}`)));
  const results = await Promise.all(people.map((token, i) => bid(token, id, 1000 + i * 100)));
  const saved = (await pool.query('SELECT amount FROM bids WHERE item_id = $1 ORDER BY id', [id])).rows.map((r) => r.amount);
  assert.equal(saved.length, results.filter((r) => r.status === 201).length);
  assert.deepEqual(saved, [...saved].sort((a, b) => a - b));
  const { body } = await call('GET', `/api/items/${id}`);
  assert.equal(body.currentPrice, 5900);
  assert.equal(body.bidCount, saved.length);
});

test('a bid after the end is refused', async () => {
  const [asha, ravi] = [await person('asha'), await person('ravi')];
  const id = await listing(asha);
  await pool.query(`UPDATE items SET ends_at = now() - interval '1 second'`);
  assert.equal((await bid(ravi, id, 1000)).body.error, 'AUCTION_ENDED');
});

test('a bid that was sent in time but waited past the end is refused', async () => {
  const [asha, ravi] = [await person('asha'), await person('ravi')];
  const id = await listing(asha);
  await pool.query(`UPDATE items SET ends_at = clock_timestamp() + interval '400 milliseconds'`);
  const other = await pool.connect();
  await other.query('BEGIN');
  await other.query('SELECT 1 FROM items WHERE id = $1 FOR UPDATE', [id]);
  const waiting = bid(ravi, id, 1000);
  await new Promise((resolve) => setTimeout(resolve, 700));
  await other.query('COMMIT');
  other.release();
  assert.equal((await waiting).body.error, 'AUCTION_ENDED');
});

test('a bid in the last two minutes extends the auction, an early one does not', async () => {
  const [asha, ravi, meera] = [await person('asha'), await person('ravi'), await person('meera')];
  const id = await listing(asha);
  const start = (await call('GET', `/api/items/${id}`)).body.endsAt;
  assert.equal((await bid(ravi, id, 1000)).body.endsAt, start);
  await pool.query(`UPDATE items SET ends_at = clock_timestamp() + interval '10 seconds'`);
  const late = await bid(meera, id, 1100);
  const left = new Date(late.body.endsAt) - Date.now();
  assert.ok(left > 110_000 && left <= 121_000, `${left} ms left`);
});

test('my bids shows leading, outbid, won and lost', async () => {
  const [asha, ravi, meera] = [await person('asha'), await person('ravi'), await person('meera')];
  const id = await listing(asha);
  await bid(ravi, id, 1000);
  await bid(meera, id, 1200);
  const standing = async (token) => (await call('GET', '/api/me/bids', { token })).body.map((b) => [b.standing, b.myBid]);
  assert.deepEqual(await standing(ravi), [['outbid', 1000]]);
  assert.deepEqual(await standing(meera), [['leading', 1200]]);
  await pool.query(`UPDATE items SET ends_at = now() - interval '1 second'`);
  assert.deepEqual(await standing(ravi), [['lost', 1000]]);
  assert.deepEqual(await standing(meera), [['won', 1200]]);
});

test('search and category filter the list, and finished auctions come last', async () => {
  const asha = await person('asha');
  const done = await listing(asha, { title: 'Finished lens' });
  await pool.query(`UPDATE items SET ends_at = now() - interval '1 second' WHERE id = $1`, [done]);
  await listing(asha, { title: 'Long one', durationHours: 48 });
  await listing(asha, { title: 'Soon 100%', category: 'Gaming', durationHours: 1 });
  const titles = async (query) => (await call('GET', `/api/items${query}`)).body.map((i) => i.title);
  assert.deepEqual(await titles(''), ['Soon 100%', 'Long one', 'Finished lens']);
  assert.deepEqual(await titles('?category=Gaming'), ['Soon 100%']);
  assert.deepEqual(await titles('?search=LENS'), ['Finished lens']);
  assert.deepEqual(await titles('?search=%25'), ['Soon 100%']);
});

test('people watching an item get the new price without asking', async () => {
  const [asha, ravi] = [await person('asha'), await person('ravi')];
  const id = await listing(asha);
  const stop = new AbortController();
  const res = await fetch(`${base}/api/items/${id}/live`, { signal: stop.signal });
  const reader = res.body.pipeThrough(new TextDecoderStream()).getReader();
  assert.match((await reader.read()).value, /connected/);
  await bid(ravi, id, 1000);
  const { value } = await reader.read();
  assert.equal(JSON.parse(value.replace('data: ', '')).currentPrice, 1000);
  stop.abort();
});
