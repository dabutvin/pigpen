// The way to the App Store: which campaign a visit is counted under, how little of an address
// is let through into the link, and who gets a button at all.

import assert from 'node:assert/strict';
import { test } from 'node:test';

import { PROVIDER, appStoreLink, campaign, deviceOf } from '../site/play/appstore.js';
import { readLevel } from '../site/play/rules.js';
import { almanac } from '../site/play/almanac.js';
import { shareText } from '../site/play/words.js';

const APP = 'https://apps.apple.com/app/id6798006772';

test('a visit counts under the source its address names', () => {
  assert.equal(campaign('?from=reddit'), 'web-reddit');
  assert.equal(campaign('?from=press-kit-2'), 'web-press-kit-2');
  assert.equal(campaign('?utm=x&from=Bio'), 'web-Bio');
  assert.equal(campaign(`?from=${'a'.repeat(20)}`), `web-${'a'.repeat(20)}`);
});

test('an address with no source, or one that is not a plain short name, is web-daily', () => {
  for (const search of [
    '', '?', '?from', '?from=', '?FROM=reddit', `?from=${'a'.repeat(21)}`, '?from=two+words',
    '?from=a_b', '?from=a%26pt%3D1', '?from=caf%C3%A9', '?from=reddit%0A', '?from=%3Cb%3E', '?from=%',
  ]) {
    assert.equal(campaign(search), 'web-daily', search);
  }
});

test('the link carries the provider, the campaign and nothing else', () => {
  assert.equal(appStoreLink('', '123456'), `${APP}?pt=123456&ct=web-daily&mt=8`);
  assert.equal(appStoreLink('?from=reddit&pt=9', '123456'), `${APP}?pt=123456&ct=web-reddit&mt=8`);
});

test('with no provider token the link is a plain one that still works', () => {
  assert.equal(appStoreLink('?from=reddit', ''), APP);
});

test('the provider token is digits, or has not been filled in', () => {
  assert.match(PROVIDER, /^\d*$/);
});

test('what is shared gives the day’s address and no source', () => {
  const level = readLevel(almanac.trim().split('\n')[0]);
  assert.equal(shareText(level, 5).split('\n').at(-1), `https://pigpen.app/day/${level.date}`);
});

test('phones that can have the app are told from phones that cannot, and from computers', () => {
  const mac = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Version/18.0 Safari/605.1.15';
  for (const [device, userAgent, maxTouchPoints] of [
    ['apple', 'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15', 5],
    ['apple', 'Mozilla/5.0 (iPad; CPU OS 12_0 like Mac OS X) AppleWebKit/605.1.15', 5],
    ['apple', mac, 5],
    ['desktop', mac, 0],
    ['desktop', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/140.0', 10],
    ['desktop', 'Mozilla/5.0 (X11; CrOS x86_64 14541.0.0) AppleWebKit/537.36 Chrome/140.0', 10],
    ['android', 'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 Chrome/140.0 Mobile', 5],
    ['android', 'Mozilla/5.0 (Android 15; Mobile; rv:140.0) Gecko/140.0 Firefox/140.0', 5],
  ]) {
    assert.equal(deviceOf({ userAgent, maxTouchPoints }), device, userAgent);
  }
});
