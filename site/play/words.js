// What the page says about a score, in the words the game uses: `PuzzleView` for the card a
// pen comes up with, and `DailyPostcard` for what is sent to a friend.

import { verdict } from './rules.js';

/** Ground on a board with nothing lying on it, and points on one with apples or skulls. */
export function scored(level, score) {
  if (level.holdsTreats) return `${score} ${score === 1 ? 'point' : 'points'}`;
  return `${score} mud ${score === 1 ? 'tile' : 'tiles'}`;
}

export function starsSaid(stars) {
  return ['No stars', 'One star', 'Two stars', 'Three stars'][stars];
}

export function headline({ stars, isBest }) {
  if (isBest) return 'Pig has no notes';
  if (stars === 3) return 'Now this is a pen worth bragging about';
  if (stars === 2) return 'A great pen — can you make it bigger?';
  return 'Good start — can you make the pen bigger?';
}

/** The tally under the board: what the wall is holding, set against the best it has held. */
export function tally(level, holding, best) {
  if (holding === null) return best > 0 ? `Best so far: ${scored(level, best)}` : '';
  if (holding >= best) return `Your best yet: ${scored(level, holding)}`;
  return `Holding ${holding}, best ${best}`;
}

/** The wait for the next puzzle: `Next puzzle in 5h 12m`, and `Next puzzle in 12m` at the last. */
export function nextIn(minutes) {
  const hours = Math.floor(minutes / 60);
  return `Next puzzle in ${hours > 0 ? `${hours}h ` : ''}${minutes % 60}m`;
}

/**
 * What a friend is sent: the stars, the score, the ask, and the day's own address.
 *
 * Neither the wall nor whether there is anything above it. The app's postcard puts a rainbow
 * after the stars of a best pen; next to a score, that tells somebody who has not had their go
 * exactly what the most is, so it stays off here.
 *
 * The address goes last and bare, where the postcard's stands between two dots. The dots are
 * there to stop a chat drawing a second picture under the card. There is no card here, so the
 * picture a chat makes of the link is the only one there is.
 */
export function shareText(level, score) {
  const stars = '⭐'.repeat(verdict(level, score).stars);
  return `${stars} ${scored(level, score)}\nCheck out my Pigpen daily puzzle\nhttps://pigpen.app/day/${level.date}`;
}
