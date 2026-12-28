// The rules of the game, and nothing else: no page, no clock, no storage.
//
// This is `PuzzleLevel` and `PenOutcome` over again for the one kind of board the web plays, a
// daily, which has a pig on it and nobody else. Where the two ever disagree the Swift is right:
// `WebTests` replays the best pen of every day in the book through these functions, the way
// `DailyAlmanacTests` does through those.
//
// A tile is a number, counted along the rows from the top left corner. A field of fencing and
// a pen are both a Set of them.

/** What shutting one in adds to the ground it lies on. */
export const WORTH = { a: 5, x: -5 };

/** The four ways a pig can walk, in the order the game tries them. Never diagonally. */
const STEPS = [[-1, 0], [1, 0], [0, -1], [0, 1]];

/** Builds a board from the almanac's line for a day, or null for a line that is not one. */
export function readLevel(line) {
  const fields = line.trim().split(' ');
  if (fields.length !== 6) return null;

  const [date, budget, twoStar, threeStar, maximum, map] = fields;
  const lines = map.split('/');
  const columns = lines[0].length;
  const tiles = lines.join('');
  if (!lines.every((row) => row.length === columns)) return null;
  if (!/^[.~axP]+$/.test(tiles) || tiles.split('P').length !== 2) return null;

  return {
    date,
    budget: Number(budget),
    twoStar: Number(twoStar),
    threeStar: Number(threeStar),
    maximum: Number(maximum),
    rows: lines.length,
    columns,
    tiles,
    pig: tiles.indexOf('P'),
    holdsTreats: /[ax]/.test(tiles),
  };
}

/** The tile one step off another, or null for a step that leaves the map. */
function stepped(level, tile, [down, across]) {
  const row = Math.floor(tile / level.columns) + down;
  const column = (tile % level.columns) + across;
  const inside = row >= 0 && row < level.rows && column >= 0 && column < level.columns;
  return inside ? row * level.columns + column : null;
}

/** A fence goes on open mud: never in the water, on an apple or a skull, or on the pig. */
export function canFence(level, tile) {
  return level.tiles[tile] === '.';
}

/**
 * Whatever of a remembered field this board will take, in reading order and no more than the
 * budget. What comes out of storage is not to be trusted to be what went in.
 */
export function allowedFences(level, tiles) {
  const kept = [...new Set(tiles)].filter((tile) => canFence(level, tile)).sort((a, b) => a - b);
  return new Set(kept.slice(0, level.budget));
}

/**
 * Lets the pig go. She walks outwards breadth first, so the first way out she finds is also
 * the shortest.
 *
 * `{ escaped: true, route, exit }` is her walk from her own tile to the last one on the map,
 * and the [down, across] step that takes her off it. `{ escaped: false, pen }` is every tile
 * she can still reach.
 */
export function release(level, fences) {
  const cameFrom = new Map([[level.pig, null]]);
  const queue = [level.pig];

  // The queue grows while it is being walked, which is what makes this the whole search.
  for (const tile of queue) {
    for (const step of STEPS) {
      const next = stepped(level, tile, step);
      if (next === null) {
        const route = [];
        for (let back = tile; back !== null; back = cameFrom.get(back)) route.unshift(back);
        return { escaped: true, route, exit: step };
      }
      if (level.tiles[next] === '~' || fences.has(next) || cameFrom.has(next)) continue;
      cameFrom.set(next, tile);
      queue.push(next);
    }
  }
  return { escaped: false, pen: new Set(queue) };
}

/** A point a tile, five more an apple and five fewer a skull, and never less than one. */
export function scoreOf(level, pen) {
  let score = pen.size;
  for (const tile of pen) score += WORTH[level.tiles[tile]] ?? 0;
  return Math.max(1, score);
}

/** The stars for a pen that held, and whether the map has nothing better in it. */
export function verdict(level, score) {
  const stars = score >= level.threeStar ? 3 : score >= level.twoStar ? 2 : 1;
  return { stars, isBest: score >= level.maximum };
}

/**
 * The lap a held pig runs: round a square of four tiles with her on one corner of it, out and
 * back where the pen is too narrow for that, and on the spot where it is too tight for either.
 */
export function victoryLap(level, pen) {
  const at = (down, across) => {
    const tile = stepped(level, level.pig, [down, across]);
    return tile !== null && pen.has(tile) ? tile : null;
  };

  for (const [down, across] of [[1, 1], [1, -1], [-1, -1], [-1, 1]]) {
    const ring = [at(0, across), at(down, across), at(down, 0)];
    if (!ring.includes(null)) return [level.pig, ...ring, level.pig];
  }
  const beside = STEPS.map(([down, across]) => at(down, across)).find((tile) => tile !== null);
  return beside === undefined ? [level.pig] : [level.pig, beside, level.pig];
}
