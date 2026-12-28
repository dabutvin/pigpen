// The web's book of days against the app's: the same boards, every one of them winnable by the
// rules the page plays, and none of the answers published along with them.

import assert from 'node:assert/strict';
import { readdirSync } from 'node:fs';
import { test } from 'node:test';

import { almanac } from '../site/play/almanac.js';
import { canFence, readLevel, release, scoreOf, verdict } from '../site/play/rules.js';
import { datedLines, source } from './swift.js';

const ALMANAC = 'Pigpen/Models/DailyAlmanacData.swift';
const FIXTURES = 'PigpenTests/DailyAlmanacFixtures.swift';

const days = almanac.trim().split('\n');
const walls = new Map(
  datedLines(FIXTURES).map((line) => {
    const fields = line.split(' ');
    return [fields[0], fields.at(-1)];
  }),
);

test('the web has the days the app has, line for line', () => {
  assert.deepEqual(
    days,
    datedLines(ALMANAC),
    'site/play/almanac.js is out of step: run Tools/generate_web_dailies.py and commit it',
  );
});

test('the best pen of every day holds, within budget, for exactly its maximum', () => {
  assert.equal(days.length, 730);
  assert.equal(walls.size, days.length);

  for (const line of days) {
    const level = readLevel(line);
    assert.ok(level, line);

    const plan = walls.get(level.date)?.replaceAll('/', '');
    assert.equal(plan?.length, level.tiles.length, `${level.date} has no wall its own size`);
    const fences = new Set([...plan].flatMap((mark, tile) => (mark === '#' ? [tile] : [])));

    assert.ok(fences.size <= level.budget, `${level.date} is over budget`);
    for (const tile of fences) assert.ok(canFence(level, tile), `${level.date} fences tile ${tile}`);

    const outcome = release(level, fences);
    assert.equal(outcome.escaped, false, `${level.date} lets the pig out`);
    const score = scoreOf(level, outcome.pen);
    assert.equal(score, level.maximum, level.date);
    assert.deepEqual(verdict(level, score), { stars: 3, isBest: true }, level.date);
  }
});

test('no answer is published with the puzzles', () => {
  for (const name of readdirSync(new URL('../site/play/', import.meta.url))) {
    const text = source(`site/play/${name}`);
    for (const [date, wall] of walls) {
      assert.ok(!text.includes(wall), `site/play/${name} has the wall for ${date} in it`);
    }
  }
});
