// The counting: who is left out of it, what goes with a signal, and that nothing goes wrong
// for a player when it does.

import assert from 'node:assert/strict';
import { test } from 'node:test';

import { counter, ENDPOINT, mayCount, signal, siteOf, sourceOf } from '../site/play/count.js';

const appID = '00000000-0000-0000-0000-000000000000';

/** Lets every promise that can settle do so. */
const settle = () => new Promise((done) => setImmediate(done));

/**
 * A counter with its post, its clock and its page in the test's hands. `answers` says what comes
 * of each post in turn, and a post past the end of it is taken.
 */
function watched({ answers = [], ...options } = {}) {
  const posts = [];
  const timers = [];
  const page = { hidden: false, addEventListener: (_, heard) => { page.changed = heard; } };
  const count = counter({ source: 'reddit' }, {
    appID,
    browser: {},
    host: 'pigpen.app',
    page,
    later: (go, wait) => timers.push({ go, wait }),
    post: (url, request) => {
      const rows = JSON.parse(request.body);
      posts.push({ url, request, rows, row: rows[0], types: rows.map((row) => row.type) });
      const answer = answers.shift() ?? 200;
      if (answer === 'hang') return new Promise((done) => { page.answer = () => done({ ok: true, status: 200 }); });
      if (answer === 'offline') return Promise.reject(new TypeError('offline'));
      return Promise.resolve({ ok: answer < 300, status: answer });
    },
    ...options,
  });
  return { count, posts, timers, page };
}

test('a browser that asks not to be tracked, or is driven by a script, is not counted', () => {
  assert.equal(mayCount({}), true);
  assert.equal(mayCount({ doNotTrack: null, webdriver: false }), true);
  for (const browser of [{ globalPrivacyControl: true }, { doNotTrack: '1' }, { webdriver: true }]) {
    assert.equal(mayCount(browser), false);
    const { count, posts } = watched({ browser });
    count('Web.opened');
    assert.equal(posts.length, 0);
  }
});

test('with no app to count for, nothing is sent', () => {
  const { count, posts } = watched({ appID: '' });
  count('Web.opened');
  assert.equal(posts.length, 0);
});

test('a source is a plain short name or it is none', () => {
  assert.equal(sourceOf('?from=thinky'), 'thinky');
  for (const search of ['', '?from=', '?from=two+words', '?from=a%40b.com', `?from=${'a'.repeat(21)}`]) {
    assert.equal(sourceOf(search), 'none', search);
  }
});

test('a referrer is the name of a site and nothing after it', () => {
  assert.equal(siteOf('https://www.google.com/search?q=private', 'pigpen.app'), 'google.com');
  assert.equal(siteOf('https://pigpen.app/', 'pigpen.app'), 'none');
  assert.equal(siteOf('', 'pigpen.app'), 'none');
  assert.equal(siteOf('nonsense', 'pigpen.app'), 'none');
});

test('a signal is in the shape the game sends', () => {
  const now = new Date('2026-12-28T18:30:05.123Z');
  assert.deepEqual(signal('Web.held', { stars: 2, best: false }, { appID, visit: 'v', isTest: false, now, value: 14 }), {
    receivedAt: '2026-12-28T18:30:05+0000',
    appID,
    clientUser: 'v',
    sessionID: 'v',
    type: 'Web.held',
    payload: { stars: '2', best: 'false' },
    isTestMode: 'false',
    floatValue: 14,
  });
});

test('one visit is one number, and the next visit is another', async () => {
  const first = watched();
  first.count('Web.opened');
  await settle();
  first.count('Web.held', { stars: 1 }, 8);
  const second = watched();
  second.count('Web.opened');

  const [opened, held] = first.posts;
  assert.equal(opened.url, ENDPOINT);
  assert.match(opened.row.clientUser, /^[0-9a-f]{32}$/);
  assert.equal(held.row.clientUser, opened.row.clientUser);
  assert.notEqual(second.posts[0].row.clientUser, opened.row.clientUser);
  assert.deepEqual(held.row.payload, { source: 'reddit', stars: '1' });
  assert.equal('floatValue' in opened.row, false);
  assert.equal(opened.request.credentials, 'omit');
});

test('anywhere but pigpen.app is a test', () => {
  for (const [host, isTest] of [['pigpen.app', 'false'], ['localhost', 'true'], ['deploy-preview-9--pigpenapp.netlify.app', 'true']]) {
    const { count, posts } = watched({ host });
    count('Web.opened');
    assert.equal(posts[0].row.isTestMode, isTest, host);
  }
});

test('what happens while a post is out goes in the next one', async () => {
  const { count, posts, page } = watched({ answers: ['hang'] });
  count('Web.opened');
  count('Web.begun');
  count('Web.held');
  await settle();
  assert.deepEqual(posts.map((post) => post.types), [['Web.opened']]);
  page.answer();
  await settle();
  assert.deepEqual(posts.map((post) => post.types), [['Web.opened'], ['Web.begun', 'Web.held']]);
});

test('a post that fails goes again, first, with what has happened since', async () => {
  for (const failure of ['offline', 503, 429]) {
    const { count, posts, timers } = watched({ answers: [failure] });
    count('Web.opened');
    await settle();
    count('Web.begun');
    await settle();
    assert.equal(posts.length, 1, 'it waits before it tries again');
    timers[0].go();
    await settle();
    assert.deepEqual(posts[1].types, ['Web.opened', 'Web.begun']);
    assert.deepEqual(posts[1].row, posts[0].row, 'as it was, with the time it happened');
    assert.equal(posts.length, 2);
  }
});

test('it waits longer each time, and starts over once one is through', async () => {
  const { count, timers } = watched({ answers: ['offline', 'offline', 'offline', 'offline', 200, 'offline'] });
  count('Web.opened');
  await settle();
  for (let go = 0; go < 4; go += 1) {
    timers[go].go();
    await settle();
  }
  assert.deepEqual(timers.map((timer) => timer.wait), [2000, 8000, 30000, 30000]);
  count('Web.begun');
  await settle();
  assert.equal(timers.at(-1).wait, 2000);
});

test('a post that is refused is let go', async () => {
  const { count, posts, timers } = watched({ answers: [400] });
  count('Web.opened');
  await settle();
  assert.equal(timers.length, 0);
  count('Web.begun');
  await settle();
  assert.deepEqual(posts[1].types, ['Web.begun']);
});

test('a page being left sends what is waiting, and not what is already on its way', async () => {
  const { count, posts, page } = watched({ answers: ['hang'] });
  count('Web.opened');
  count('Web.storeOpened');
  page.hidden = true;
  page.changed();
  await settle();
  assert.deepEqual(posts.map((post) => post.types), [['Web.opened'], ['Web.storeOpened']]);
  assert.deepEqual(posts.map((post) => post.request.keepalive), [false, true]);
  page.answer();
  await settle();
  assert.equal(posts.length, 2);
});

test('the press on the App Store button can outlive the page', async () => {
  const { count, posts } = watched();
  count('Web.opened');
  await settle();
  count('Web.storeOpened');
  assert.deepEqual(posts.map((post) => post.request.keepalive), [false, true]);
});

test('a long time offline does not pile up without end', async () => {
  const { count, posts, timers } = watched({ answers: ['offline'] });
  for (let go = 0; go < 200; go += 1) count('Web.escaped', { goes: go });
  await settle();
  timers[0].go();
  await settle();
  assert.equal(posts[1].rows.length, 50);
});
