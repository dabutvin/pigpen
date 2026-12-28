// The counting: who is left out of it, what goes with a signal, and that nothing goes wrong
// for a player when it does.

import assert from 'node:assert/strict';
import { test } from 'node:test';

import { counter, ENDPOINT, mayCount, signal, siteOf, sourceOf } from '../site/play/count.js';

const appID = '00000000-0000-0000-0000-000000000000';

function watched(options = {}) {
  const posts = [];
  const count = counter({ source: 'reddit' }, {
    appID,
    browser: {},
    host: 'pigpen.app',
    post: (url, request) => {
      posts.push({ url, request, row: JSON.parse(request.body)[0] });
      return Promise.resolve();
    },
    ...options,
  });
  return { count, posts };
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

test('one visit is one number, and the next visit is another', () => {
  const first = watched();
  first.count('Web.opened');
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
  assert.equal(opened.request.keepalive, true);
  assert.equal(opened.request.credentials, 'omit');
});

test('anywhere but pigpen.app is a test', () => {
  for (const [host, isTest] of [['pigpen.app', 'false'], ['localhost', 'true'], ['deploy-preview-9--pigpenapp.netlify.app', 'true']]) {
    const { count, posts } = watched({ host });
    count('Web.opened');
    assert.equal(posts[0].row.isTestMode, isTest, host);
  }
});

test('a count that cannot be sent is nobody’s problem', async () => {
  watched({ post: () => { throw new Error('blocked'); } }).count('Web.opened');
  watched({ post: () => Promise.reject(new Error('offline')) }).count('Web.opened');
  await new Promise((done) => setImmediate(done));
});
