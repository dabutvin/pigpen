// Which days the web opens, asked from several places on the globe at once. Everything here
// turns on the visitor's own clock, so each case sets the zone it is standing in first.

import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';

import {
  dayAfter, dayAsked, dayBefore, furthestDay, minutesToNext, readDay, titleOf, today,
} from '../site/play/calendar.js';
import { nextIn } from '../site/play/words.js';

const home = process.env.TZ;
afterEach(() => {
  if (home === undefined) delete process.env.TZ;
  else process.env.TZ = home;
});

const standing = (day, now) => dayAsked(`/day/${day}`, now).standing;

test('today is the day on the visitor’s own wall', () => {
  const now = new Date('2026-04-22T03:30:00Z');
  for (const [zone, day] of [
    ['America/New_York', '2026-04-21'],
    ['Europe/London', '2026-04-22'],
    ['Pacific/Kiritimati', '2026-04-22'],
    ['Pacific/Pago_Pago', '2026-04-21'],
  ]) {
    process.env.TZ = zone;
    assert.equal(today(now), day, zone);
    assert.deepEqual(dayAsked('/daily', now), { day, standing: 'open' }, zone);
    assert.deepEqual(dayAsked('/today', now), { day, standing: 'open' }, zone);
  }
});

test('today and yesterday are open, and the day before is the archive’s', () => {
  process.env.TZ = 'Europe/London';
  const now = new Date('2026-04-22T12:00:00Z');
  assert.equal(standing('2026-04-22', now), 'open');
  assert.equal(standing('2026-04-21', now), 'open');
  assert.equal(standing('2026-04-20', now), 'archive');
  assert.equal(standing('2026-01-01', now), 'archive');
});

test('a link from Australia works in New York the evening before', () => {
  process.env.TZ = 'America/New_York';
  // Eight in the evening on the 21st in New York; ten in the morning on the 22nd in Sydney.
  const now = new Date('2026-04-22T00:00:00Z');
  assert.equal(today(now), '2026-04-21');
  assert.equal(standing('2026-04-22', now), 'open');
  assert.equal(standing('2026-04-23', now), 'ahead');
  assert.equal(standing('2026-04-20', now), 'open');
});

test('a day opens everywhere the moment it begins on Kiritimati, and not before', () => {
  process.env.TZ = 'America/Los_Angeles';
  assert.equal(furthestDay(new Date('2026-04-21T09:59:59Z')), '2026-04-21');
  assert.equal(standing('2026-04-22', new Date('2026-04-21T09:59:59Z')), 'ahead');
  assert.equal(standing('2026-04-22', new Date('2026-04-21T10:00:00Z')), 'open');
});

test('yesterday goes back over the ends of months, years and Februaries', () => {
  assert.equal(dayBefore('2026-05-01'), '2026-04-30');
  assert.equal(dayBefore('2027-01-01'), '2026-12-31');
  assert.equal(dayBefore('2028-03-01'), '2028-02-29');
  assert.equal(dayBefore('2026-03-01'), '2026-02-28');
});

test('the night the clocks change does not lose a day', () => {
  process.env.TZ = 'America/New_York';
  const now = new Date('2026-03-08T07:30:00Z');
  assert.equal(today(now), '2026-03-08');
  assert.equal(standing('2026-03-07', now), 'open');
  assert.equal(standing('2026-03-06', now), 'archive');
});

test('the wait for the next puzzle runs to the visitor’s own midnight', () => {
  const now = new Date('2026-04-22T03:30:00Z');
  for (const [zone, day, words] of [
    ['America/New_York', '2026-04-21', 'Next puzzle in 30m'],
    ['Europe/London', '2026-04-22', 'Next puzzle in 19h 30m'],
    ['Asia/Kolkata', '2026-04-22', 'Next puzzle in 15h 0m'],
  ]) {
    process.env.TZ = zone;
    assert.equal(nextIn(minutesToNext(day, now)), words, zone);
  }
});

test('the wait is never nothing before midnight, and starts over after it', () => {
  process.env.TZ = 'UTC';
  assert.equal(minutesToNext('2026-04-22', new Date('2026-04-22T18:48:00Z')), 5 * 60 + 12);
  assert.equal(minutesToNext('2026-04-22', new Date('2026-04-22T23:59:59.999Z')), 1);
  assert.equal(minutesToNext('2026-04-22', new Date('2026-04-23T00:00:00Z')), null);
  assert.equal(minutesToNext('2026-04-23', new Date('2026-04-23T00:00:00Z')), 24 * 60);
});

test('the wait is an hour out on the days the clocks change, because the day is', () => {
  process.env.TZ = 'America/New_York';
  assert.equal(minutesToNext('2026-03-08', new Date('2026-03-08T05:00:00Z')), 23 * 60);
  assert.equal(minutesToNext('2026-11-01', new Date('2026-11-01T04:00:00Z')), 25 * 60);
});

test('there is no wait after any board but today’s, older or sent early from the east', () => {
  process.env.TZ = 'America/New_York';
  const now = new Date('2026-04-22T00:00:00Z');
  assert.equal(minutesToNext('2026-04-20', now), null);
  assert.equal(minutesToNext('2026-04-22', now), null);
});

test('tomorrow goes on over the ends of months, years and Februaries', () => {
  assert.equal(dayAfter('2026-04-30'), '2026-05-01');
  assert.equal(dayAfter('2026-12-31'), '2027-01-01');
  assert.equal(dayAfter('2028-02-28'), '2028-02-29');
});

// The same addresses `DayLinkTests` puts to the app.
test('a day reads back out of an address the way the app reads it', () => {
  process.env.TZ = 'UTC';
  const now = new Date('2026-04-22T12:00:00Z');
  for (const path of ['/day/2026-04-22', '/day/2026-04-22/', '/day/2026-4-22']) {
    assert.deepEqual(dayAsked(path, now), { day: '2026-04-22', standing: 'open' }, path);
  }
  for (const path of [
    '/', '/day', '/day/', '/day/tomorrow', '/day/2026-02-30', '/day/2026-13-01', '/day/2026-04-00',
    '/day/2026-04-22/more', '/days/2026-04-22', '/day/2026-04-22x', '/day/%00', '/day/20260422',
  ]) {
    assert.deepEqual(dayAsked(path, now), { day: null, standing: 'unknown' }, path);
  }
  assert.equal(readDay('2028-02-29'), '2028-02-29');
  assert.equal(readDay('2027-02-29'), null);
});

test('a day is named the way the game names it', () => {
  assert.equal(titleOf('2026-04-22'), 'Wednesday 22 April');
  assert.equal(titleOf('2026-12-06'), 'Sunday 6 December');
});
