// The rules the page plays by, on boards small enough to work out by eye. The same ground is
// covered for the app by `PuzzleLevelTests` and `PenOutcomeTests`.

import assert from 'node:assert/strict';
import { test } from 'node:test';

import {
  allowedFences, canFence, readLevel, release, scoreOf, verdict, victoryLap,
} from '../site/play/rules.js';
import { scored, shareText } from '../site/play/words.js';

const board = (map, budget = 8) => readLevel(`2026-04-22 ${budget} 10 20 25 ${map}`);

/** The tiles a plan marks with a `#`. */
const wall = (plan) =>
  new Set([...plan.replaceAll('/', '')].flatMap((mark, tile) => (mark === '#' ? [tile] : [])));

test('a pig with nothing round her takes the shortest way out', () => {
  const outcome = release(board('...../...../.P.../...../.....'), new Set());
  assert.deepEqual(outcome, { escaped: true, route: [11, 10], exit: [0, -1] });
});

test('the way out bends round fencing and water', () => {
  // Shut above and to the left; the way down runs into the lake and has to turn.
  const level = board('...../.P.../.~~../.....');
  const outcome = release(level, wall('.#.../#..../...../.....'));
  assert.equal(outcome.escaped, true);
  assert.deepEqual(outcome.route, [6, 7, 2]);
  assert.deepEqual(outcome.exit, [-1, 0]);
});

test('a pig on the rim is one step from gone', () => {
  assert.deepEqual(release(board('P../.../...'), new Set()), { escaped: true, route: [0], exit: [-1, 0] });
});

test('one gap anywhere in the wall is enough to lose', () => {
  const level = board('...../...../..P../...../.....');
  const closed = wall('..#../.#.#./#...#/.#.#./..#..');
  assert.equal(release(level, closed).escaped, false);
  for (const piece of closed) {
    const gapped = new Set(closed);
    gapped.delete(piece);
    assert.equal(release(level, gapped).escaped, true, `without tile ${piece}`);
  }
});

test('she never cuts a corner', () => {
  // Four pieces, touching only at their corners, and she is held on her own tile.
  const outcome = release(board('.../.P./...'), wall('.#./#.#/.#.'));
  assert.deepEqual(outcome, { escaped: false, pen: new Set([4]) });
});

test('water on the rim is a wall like any other', () => {
  const outcome = release(board('~~~/~P~/~~~'), new Set());
  assert.deepEqual(outcome, { escaped: false, pen: new Set([4]) });
});

test('fencing goes on plain mud and nothing else, the edge included', () => {
  const level = board('.~a/xP./...');
  assert.deepEqual(
    [...level.tiles].map((_, tile) => canFence(level, tile)),
    [true, false, false, false, false, true, true, true, true],
  );
  assert.equal(canFence(level, -1), false);
  assert.equal(canFence(level, 9), false);
});

test('a field out of storage is cut down to what the board will take', () => {
  const level = board('.~a/xP./...', 2);
  assert.deepEqual(allowedFences(level, [8, 1, 2, 3, 4, 8, 99, -1, 'nonsense', null, 0, 5]), new Set([0, 5]));
});

test('an apple is five more and a skull five fewer', () => {
  assert.equal(scoreOf(board('~~~~/~Pa~/~..~/~~~~'), new Set([5, 6, 9, 10])), 9);
  assert.equal(scoreOf(board('~~~~~~~/~P.x.a~/~~~~~~~'), new Set([8, 9, 10, 11, 12])), 5);
});

test('a pen is never worth less than a point, however sour the ground', () => {
  const level = board('~~~~/~Px~/~xx~/~~~~');
  const outcome = release(level, new Set());
  assert.equal(outcome.pen.size, 4);
  assert.equal(scoreOf(level, outcome.pen), 1);
});

test('the stars turn over exactly on their scores', () => {
  const level = board('P');
  const cases = [
    [1, 1, false], [9, 1, false], [10, 2, false], [19, 2, false],
    [20, 3, false], [24, 3, false], [25, 3, true],
  ];
  for (const [score, stars, isBest] of cases) {
    assert.deepEqual(verdict(level, score), { stars, isBest }, `${score} points`);
  }
});

test('a line that is not a board is no board', () => {
  for (const map of ['..P/..', '.../...', 'P.P', '.D.P']) assert.equal(board(map), null, map);
  assert.equal(readLevel('2026-04-22 8 10 20 P..'), null);
});

test('the lap is a square, or there and back, or on the spot', () => {
  const level = board('.../.P./...');
  assert.deepEqual(victoryLap(level, new Set([4, 5, 7, 8])), [4, 5, 8, 7, 4]);
  assert.deepEqual(victoryLap(level, new Set([4, 3])), [4, 3, 4]);
  assert.deepEqual(victoryLap(level, new Set([4])), [4]);
});

test('a score is counted in tiles on bare ground and in points on anything else', () => {
  assert.equal(scored(board('P..'), 12), '12 mud tiles');
  assert.equal(scored(board('P.a'), 12), '12 points');
  assert.equal(scored(board('P.a'), 1), '1 point');
});

test('what a friend is sent is the stars, the score, the ask and the address', () => {
  const level = board('P.a');
  assert.equal(
    shareText(level, 12),
    '⭐⭐ 12 points\nCheck out my Pigpen daily puzzle\nhttps://pigpen.app/day/2026-04-22',
  );
  // A best pen is sent as any other three-star pen is, with nothing to say it was the best.
  assert.equal(shareText(level, 25), shareText(level, 24).replace('24', '25'));
});
