// Which day an address is asking for, and whether the web may open it.
//
// A day is the text the almanac files it under, `2026-04-22`, which sorts as a date as well as
// it reads as one. As in `DailyDate`, it is a square on a wall calendar rather than an instant,
// so the only time zone anywhere in here is the one that decides which square is today.

const MONTHS = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];
const WEEKDAYS = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

const HOUR = 60 * 60 * 1000;

function written(year, month, day) {
  return [String(year).padStart(4, '0'), String(month).padStart(2, '0'), String(day).padStart(2, '0')].join('-');
}

/** The day read as midnight UTC, which is somewhere to do arithmetic on it and nothing more. */
function asUTC(day) {
  return new Date(`${day}T00:00:00Z`);
}

/**
 * A day back out of the way somebody wrote it, or null if it is not one. `2026-4-22` is let
 * through as 22 April, as it is by the game.
 */
export function readDay(text) {
  const parts = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(text);
  if (!parts) return null;
  const [year, month, day] = parts.slice(1).map(Number);
  const date = asUTC(written(year, month, day));
  // The thirtieth of February is either no date at all or the second of March, depending on
  // the browser. It is not a day either way.
  if (Number.isNaN(date.getTime()) || date.getUTCMonth() + 1 !== month) return null;
  return written(year, month, day);
}

/** The day the visitor is standing on, by their own clock. */
export function today(now) {
  return written(now.getFullYear(), now.getMonth() + 1, now.getDate());
}

/**
 * The furthest day that has begun anywhere, which is the one on Kiritimati, fourteen hours
 * ahead of UTC. A friend in Sydney sends this morning's board while it is still last night in
 * New York, and the link has to work when it lands.
 */
export function furthestDay(now) {
  return new Date(now.getTime() + 14 * HOUR).toISOString().slice(0, 10);
}

export function dayBefore(day) {
  return new Date(asUTC(day).getTime() - 24 * HOUR).toISOString().slice(0, 10);
}

export function dayAfter(day) {
  return new Date(asUTC(day).getTime() + 24 * HOUR).toISOString().slice(0, 10);
}

/**
 * How many minutes a visitor who has finished `day` has to wait for the next puzzle, or null if
 * there is no wait because today's is not the one they have played. That is an older board, and
 * also one a friend further east sent early: midnight would only bring the same one round again.
 *
 * Midnight is asked of the visitor's own clock rather than counted as 24 hours from the last,
 * so the nights the clocks change come out right. A minute begun counts as a minute to go.
 */
export function minutesToNext(day, now) {
  if (day !== today(now)) return null;
  const midnight = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1);
  return Math.ceil((midnight - now) / (60 * 1000));
}

/**
 * What an address is asking for, as `{ day, standing }`:
 *
 *   open     today, yesterday, or a day that has begun somewhere
 *   archive  before yesterday, which is what the full game sells
 *   ahead    not begun anywhere yet
 *   unknown  no day in the address, or something in it that is not a day
 *
 * Whether the almanac has a board for the day is a separate question, asked by the page.
 */
export function dayAsked(path, now) {
  if (/^\/(daily(\.html)?|today)\/?$/.test(path)) return { day: today(now), standing: 'open' };

  const asked = /^\/day\/([^/]+)\/?$/.exec(path);
  const day = asked && readDay(asked[1]);
  if (!day) return { day: null, standing: 'unknown' };
  if (day < dayBefore(today(now))) return { day, standing: 'archive' };
  if (day > today(now) && day > furthestDay(now)) return { day, standing: 'ahead' };
  return { day, standing: 'open' };
}

/** The day as a puzzle's name, the way the game says it: `Wednesday 22 April`. */
export function titleOf(day) {
  const date = asUTC(day);
  return `${WEEKDAYS[date.getUTCDay()]} ${date.getUTCDate()} ${MONTHS[date.getUTCMonth()]}`;
}
