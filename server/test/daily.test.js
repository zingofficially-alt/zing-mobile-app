const test = require('node:test');
const assert = require('node:assert/strict');
const {startDailyJobs} = require('../src/daily');

const quiet = {log: () => {}, error: () => {}};
const tick = () => new Promise((r) => setImmediate(r));

test('runs the daily jobs at start and then on each interval', async () => {
  let calls = 0;
  const admin = {rpc: async (name) => { assert.equal(name, 'run_daily_jobs'); calls++; return {data: {skipped: calls > 1}, error: null}; }};
  const stop = startDailyJobs(admin, {every: 20, log: quiet});
  await tick();
  assert.equal(calls, 1);
  await new Promise((r) => setTimeout(r, 55));
  stop();
  assert.ok(calls >= 3, `expected at least 3 calls, got ${calls}`);
});

test('a database error is logged, not thrown', async () => {
  const errors = [];
  const admin = {rpc: async () => ({data: null, error: {message: 'boom'}})};
  const stop = startDailyJobs(admin, {every: 1000, log: {log: () => {}, error: (m) => errors.push(m)}});
  await tick();
  stop();
  assert.deepEqual(errors, ['daily jobs failed: boom']);
});
