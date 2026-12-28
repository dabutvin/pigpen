// The page at `/daily` and `/day/<date>`: finds the day, stands its board up, and turns taps,
// drags and keys into fencing. `rules.js` decides what any of it is worth and `field.js` paints
// it; the way a go runs from the first piece to the verdict is `PuzzleGame` and `PuzzleView`.

import { almanac } from './almanac.js';
import { appStoreLink, deviceOf } from './appstore.js';
import { dayAfter, dayAsked, minutesToNext, titleOf, today } from './calendar.js';
import { counter, siteOf, sourceOf } from './count.js';
import { fieldPainter } from './field.js';
import {
  WORTH, allowedFences, canFence, readLevel, release, scoreOf, verdict, victoryLap,
} from './rules.js';
import { keep, recall } from './store.js';
import { headline, nextIn, scored, shareText, starsSaid, tally } from './words.js';

const $ = (id) => document.getElementById(id);
const wait = (milliseconds) => new Promise((done) => setTimeout(done, milliseconds));
const stillness = window.matchMedia('(prefers-reduced-motion: reduce)');

function levelOn(day) {
  const line = almanac.split('\n').find((entry) => entry.startsWith(`${day} `));
  return line ? readLevel(line) : null;
}

offerTheApp();

const asked = dayAsked(window.location.pathname, new Date());
const level = asked.standing === 'open' ? levelOn(asked.day) : null;

/** Counts a thing that happened. What goes with all of them is the day and how it was come by. */
const count = counter({
  date: asked.day ?? 'none',
  today: asked.day === today(new Date()),
  // A day's own address is what a shared score carries, so it tells a friend from a stranger.
  address: window.location.pathname.startsWith('/day/') ? 'day' : 'daily',
  source: sourceOf(window.location.search),
  referrer: siteOf(document.referrer, window.location.hostname),
  device: deviceOf(navigator),
});
count('Web.opened', { board: level ? 'open' : asked.standing === 'open' ? 'missing' : asked.standing });

if (level) play(level);
else turnAway(asked);

/** Points the App Store buttons at the store, or on Android says why there is none. */
function offerTheApp() {
  const device = deviceOf(navigator);
  for (const link of document.querySelectorAll('[data-app-store]')) {
    link.href = appStoreLink(window.location.search);
    if (device === 'desktop') link.textContent += ' for iPhone';
    if (device !== 'android') {
      link.addEventListener('click', () => count('Web.storeOpened'));
      continue;
    }

    const instead = document.createElement('p');
    // It stands in for the button, so it comes and goes by the button's name.
    instead.id = link.id;
    instead.className = 'iphone-only';
    const here = document.createElement('a');
    here.href = '/daily';
    here.textContent = 'pigpen.app/daily';
    instead.append('Pigpen’s app is iPhone only for now. Play here every day at ', here);
    link.replaceWith(instead);
  }
  // Nor is there any use telling them what the app would do for them.
  $('pitch').hidden = device === 'android';
}

/** What an address with no board behind it gets: a line saying why, and the way to today's. */
function turnAway({ day, standing }) {
  // The year goes on here, as it does in the game wherever a day may not be one of this year's.
  const name = day && `${titleOf(day)} ${day.slice(0, 4)}`;
  const [title, words] = {
    archive: [
      `${name} has gone into the archive`,
      'Today’s puzzle and yesterday’s are free to play here. The days before them are kept in the app.',
    ],
    ahead: [
      `${name} is still to come`,
      'That puzzle has not opened yet, anywhere in the world. Today’s has.',
    ],
    unknown: ['No puzzle at that address', 'There is no day by that name. There is a puzzle today, though.'],
    open: [
      `No puzzle for ${name}`,
      'The book of days on this page does not go that far.',
    ],
  }[standing];

  $('note-title').textContent = title;
  $('note-words').textContent = words;
  // Once the book has run out there is no board today either, and no use offering it.
  $('note-today').hidden = !levelOn(today(new Date()));
  $('note-app').hidden = standing !== 'archive' && !$('note-today').hidden;
  $('note').hidden = false;
  $('game').hidden = true;
}

function play(level) {
  const { rows, columns } = level;
  const board = $('board');
  const pig = $('pig');
  const painter = fieldPainter($('field'), level);
  const kept = recall(level.date);

  let fences = allowedFences(level, kept.fences);
  let best = Math.min(kept.best, level.maximum);
  /** The field as it stood before each press that changed it, oldest first. */
  const past = [];
  /** `building` until the pig is let go, `released` until she is fetched back. */
  let phase = 'building';
  /** What she would do if she were let go this instant, kept up as the fencing changes. */
  let outcome;
  let score = null;
  let thrown = null;
  let frame = null;
  let clock = null;
  /** Whether a piece has been laid this visit, which is what makes a visitor a player. */
  let begun = false;
  /** How many times the pig has been let go this visit. */
  let goes = 0;

  // MARK: The board

  $('day').textContent = titleOf(level.date);
  document.title = `${titleOf(level.date)} — Pigpen daily puzzle`;
  board.style.setProperty('--rows', rows);
  board.style.setProperty('--columns', columns);
  board.setAttribute('aria-label', `The field, ${rows} rows by ${columns} columns`);

  const tiles = [...level.tiles].map((_, tile) => {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'tile';
    button.tabIndex = tile === level.pig ? 0 : -1;
    button.dataset.tile = tile;
    return button;
  });
  $('tiles').append(...tiles);

  $('rack').append(...Array.from({ length: level.budget }, () => document.createElement('i')));

  /** What is lying on the mud, by tile, each with what it is worth ready to be stamped on it. */
  const treats = new Map();
  [...level.tiles].forEach((kind, tile) => {
    if (!WORTH[kind]) return;
    const treat = document.createElement('div');
    treat.className = `treat ${kind === 'a' ? 'apple' : 'skull'}`;
    treat.style.gridArea = `${Math.floor(tile / columns) + 1} / ${(tile % columns) + 1}`;
    const glyph = document.createElement('span');
    glyph.textContent = kind === 'a' ? '🍎' : '☠️';
    const worth = document.createElement('b');
    worth.textContent = WORTH[kind] > 0 ? `+${WORTH[kind]}` : WORTH[kind];
    treat.append(glyph, worth);
    treats.set(tile, treat);
  });
  $('treats').append(...treats.values());

  const place = (row, column) => `translate(${column * 100}%, ${row * 100}%)`;
  const home = place(Math.floor(level.pig / columns), level.pig % columns);
  pig.style.transform = home;

  new ResizeObserver(() => {
    const { width } = board.getBoundingClientRect();
    if (width === 0) return;
    painter.resize(width);
    board.style.setProperty('--cell', `${width / columns}px`);
    paint();
  }).observe(board);

  /** Draws the field, and goes on drawing it for as long as there is anything on it moving. */
  function paint() {
    cancelAnimationFrame(frame);
    const isBest = score !== null && score >= level.maximum;
    const now = performance.now() / 1000;
    const confetti = thrown === null ? null : now - thrown;
    if (confetti > 2) thrown = null;

    painter.draw({
      fences,
      pen: outcome.escaped ? null : outcome.pen,
      isBest,
      trail: phase === 'released' && outcome.escaped ? outcome : null,
      // One turn round the colour wheel every twelve seconds.
      turns: stillness.matches ? 0 : now / 12,
      confetti,
    });
    if (thrown !== null || (isBest && !stillness.matches)) frame = requestAnimationFrame(paint);
  }

  /** Lets the pig out on paper, and puts everything on the page in step with the answer. */
  function reconsider() {
    outcome = release(level, fences);
    score = outcome.escaped ? null : scoreOf(level, outcome.pen);
    // A pen counts from the moment it closes: nothing has to be let out for a score to stand.
    best = Math.max(best, score ?? 0);
    keep(level.date, fences, best);
    refresh();
  }

  function refresh() {
    const left = level.budget - fences.size;
    $('left').textContent = left;
    $('budget').textContent = `of ${level.budget}`;
    $('count').classList.toggle('spent', left === 0);
    [...$('rack').children].forEach((piece, i) => piece.classList.toggle('used', i >= left));
    $('count').setAttribute('aria-label', `${left} of ${level.budget} fence pieces left`);

    $('tally').textContent = tally(level, score, best);
    $('undo').disabled = phase !== 'building' || past.length === 0;
    $('clear').disabled = phase !== 'building' || fences.size === 0;
    $('release').disabled = phase !== 'building';

    // One the wall has closed over steps back, and says what it has done to the score instead.
    treats.forEach((treat, tile) => {
      treat.classList.toggle('counted', !outcome.escaped && outcome.pen.has(tile));
    });
    tiles.forEach((button, tile) => button.setAttribute('aria-label', called(tile)));
    paint();
  }

  /** What a tile is, for somebody who is being told rather than shown. */
  function called(tile) {
    const ground = fences.has(tile)
      ? 'fence'
      : {
        '.': 'mud', '~': 'water', P: 'Pig', a: 'apple, 5 points more', x: 'skull, 5 points fewer',
      }[level.tiles[tile]];
    const held = !outcome.escaped && outcome.pen.has(tile) ? ', in the pen' : '';
    return `Row ${Math.floor(tile / columns) + 1}, column ${(tile % columns) + 1}: ${ground}${held}`;
  }

  /** Reads a line out. A line said twice running has to differ or it is only read once. */
  function say(words) {
    $('said').textContent = $('said').textContent === words ? `${words}\u00a0` : words;
  }

  function sayField(done) {
    const left = level.budget - fences.size;
    const pen = score === null ? '' : ` The pen is closed: ${scored(level, score)}.`;
    say(`${done} ${left} ${left === 1 ? 'piece' : 'pieces'} left.${pen}`);
  }

  // MARK: Building

  /**
   * The press in progress. Which way it works is settled by the tile it starts on, so a drag
   * that begins on a fence tears a run out and one that begins on mud lays one, and a finger
   * never undoes its own work.
   */
  let press = null;

  function beginPress(tile) {
    press = { clearing: fences.has(tile), before: fences, touched: new Set(), refused: false };
    work(tile);
  }

  function work(tile) {
    if (press.touched.has(tile)) return;
    press.touched.add(tile);

    if (press.clearing) {
      if (fences.has(tile)) change((field) => field.delete(tile));
    } else if (!fences.has(tile)) {
      if (canFence(level, tile) && fences.size < level.budget) change((field) => field.add(tile));
      else refuse(tile);
    }
  }

  function change(edit) {
    // Filed away once however many tiles the press goes on to work, so one undo takes back
    // one thing the player did.
    if (fences === press.before) past.push(press.before);
    fences = new Set(fences);
    edit(fences);
    if (!begun) {
      begun = true;
      count('Web.begun');
    }
    reconsider();
  }

  function endPress() {
    if (!press) return;
    if (fences !== press.before) sayField(press.clearing ? 'Fence taken out.' : 'Fence laid.');
    press = null;
  }

  /**
   * Says no, once a press. A treat answers with what it is worth and the pig answers for
   * herself; water, and a budget that is spent, shake the rack.
   */
  function refuse(tile) {
    if (press.refused) return;
    press.refused = true;

    const kind = level.tiles[tile];
    const answer = { a: '+5 points', x: '-5 points', P: 'Oink!' }[kind];
    if (answer) {
      const callout = $('callout');
      callout.textContent = answer;
      callout.style.left = `${((tile % columns) + 0.5) * (100 / columns)}%`;
      callout.style.top = `${(Math.floor(tile / columns) + 0.2) * (100 / rows)}%`;
      restart(callout, 'rising');
      if (kind === 'P') restart($('pig-face'), 'hopping');
      say(answer);
    } else {
      restart($('count'), 'shaking');
      say(kind === '~' ? 'No fence can go in the water.' : 'No fence pieces left.');
    }
  }

  function restart(element, animation) {
    element.classList.remove(animation);
    void element.offsetWidth;
    element.classList.add(animation);
  }

  // MARK: Fingers, mice and keys

  /** The tile under a point, pulled back to the nearest for one that has strayed off the edge. */
  function tileAt({ x, y }) {
    const frame = $('tiles').getBoundingClientRect();
    const within = (value, most) => Math.min(Math.max(Math.floor(value), 0), most - 1);
    const row = within(((y - frame.top) / frame.height) * rows, rows);
    return row * columns + within(((x - frame.left) / frame.width) * columns, columns);
  }

  let finger = null;
  let lifted = -Infinity;

  board.addEventListener('pointerdown', (event) => {
    if (phase !== 'building' || finger || !event.isPrimary || event.button !== 0) return;
    finger = { id: event.pointerId, x: event.clientX, y: event.clientY };
    board.setPointerCapture(event.pointerId);
    const tile = tileAt(finger);
    stand(tile);
    beginPress(tile);
  });

  board.addEventListener('pointermove', (event) => {
    if (event.pointerId !== finger?.id) return;
    // A quick drag lands several tiles from where it was last seen, so the ones between are
    // walked rather than jumped.
    const to = { x: event.clientX, y: event.clientY };
    const cell = $('tiles').getBoundingClientRect().width / columns;
    const steps = Math.max(Math.ceil(Math.hypot(to.x - finger.x, to.y - finger.y) / (cell / 4)), 1);
    for (let step = 1; step <= steps; step += 1) {
      work(tileAt({
        x: finger.x + ((to.x - finger.x) * step) / steps,
        y: finger.y + ((to.y - finger.y) * step) / steps,
      }));
    }
    Object.assign(finger, to);
  });

  for (const ending of ['pointerup', 'pointercancel']) {
    board.addEventListener(ending, (event) => {
      if (event.pointerId !== finger?.id) return;
      finger = null;
      lifted = performance.now();
      endPress();
    });
  }

  // A click with no finger behind it is Return, Space, or a screen reader's own tap. One that
  // follows a finger has already been dealt with.
  board.addEventListener('click', (event) => {
    const button = event.target.closest('.tile');
    if (!button || phase !== 'building' || performance.now() - lifted < 700) return;
    beginPress(Number(button.dataset.tile));
    endPress();
  });

  /** Moves the one tile the Tab key stops on, so the board is one stop rather than a hundred. */
  function stand(tile) {
    for (const button of tiles) button.tabIndex = -1;
    tiles[tile].tabIndex = 0;
  }

  board.addEventListener('keydown', (event) => {
    const button = event.target.closest('.tile');
    const step = {
      ArrowUp: [-1, 0], ArrowDown: [1, 0], ArrowLeft: [0, -1], ArrowRight: [0, 1],
    }[event.key];
    if (!button || !step || event.metaKey || event.ctrlKey || event.altKey) return;
    event.preventDefault();
    const tile = Number(button.dataset.tile);
    const row = Math.floor(tile / columns) + step[0];
    const column = (tile % columns) + step[1];
    if (row < 0 || row >= rows || column < 0 || column >= columns) return;
    stand(row * columns + column);
    tiles[row * columns + column].focus();
  });

  document.addEventListener('keydown', (event) => {
    if (event.key.toLowerCase() !== 'z' || event.shiftKey || !(event.metaKey || event.ctrlKey)) return;
    event.preventDefault();
    undo();
  });

  function undo() {
    if (phase !== 'building' || press || past.length === 0) return;
    fences = past.pop();
    reconsider();
    sayField('Undone.');
  }

  /** Tears the field clear. It is a press like any other, so one undo brings it back. */
  function clear() {
    if (fences.size === 0) return;
    past.push(fences);
    fences = new Set();
    reconsider();
    sayField('Field cleared.');
  }

  $('undo').addEventListener('click', undo);
  $('clear').addEventListener('click', () => {
    if (phase === 'building') clear();
  });

  // MARK: Letting her go

  $('release').addEventListener('click', async () => {
    if (phase !== 'building' || press) return;
    phase = 'released';
    goes += 1;
    if (outcome.escaped) {
      count('Web.escaped', { goes });
    } else {
      const { stars, isBest } = verdict(level, score);
      count('Web.held', { stars, best: isBest, score, goes }, score);
    }
    refresh();
    if (outcome.escaped) await walkOut();
    else await celebrate();
    reveal();
  });

  /** Walks her out along her own route and off the edge of the map. */
  async function walkOut() {
    if (stillness.matches) return;
    const { route, exit: [down, across] } = outcome;
    const steps = route.map((tile) => [Math.floor(tile / columns), tile % columns]);
    steps.push([steps.at(-1)[0] + down, steps.at(-1)[1] + across]);

    pig.style.transition = 'transform 200ms ease-in-out, opacity 350ms ease-in';
    for (const [row, column] of steps.slice(1)) {
      pig.style.transform = place(row, column);
      await wait(220);
    }
    pig.style.opacity = 0;
    await wait(350);
  }

  /** A held pen gets two laps of the ground she is shut into and a hop, under confetti. */
  async function celebrate() {
    if (stillness.matches) return;
    thrown = performance.now() / 1000;
    paint();

    const lap = victoryLap(level, outcome.pen);
    const strides = [...lap, ...lap.slice(1)];
    pig.style.transition = 'transform 150ms linear';
    for (const tile of strides.slice(1)) {
      pig.style.transform = place(Math.floor(tile / columns), tile % columns);
      await wait(150);
    }
    restart($('pig-face'), 'hopping');
    await wait(450);
  }

  function reveal() {
    const card = $('verdict');
    const held = !outcome.escaped;
    const { stars, isBest } = held ? verdict(level, score) : { stars: 0, isBest: false };

    card.classList.toggle('escaped', !held);
    $('stars').hidden = !held;
    [...$('stars').children].forEach((star, i) => star.classList.toggle('won', i < stars));
    $('headline').textContent = held ? headline({ stars, isBest }) : 'The pig walked out';
    $('detail').textContent = held
      ? scored(level, score)
      : 'It found a gap and showed itself out. Follow the trail and close it.';
    $('fix').hidden = held;
    $('held').hidden = !held;
    $('bigger').hidden = isBest;
    $('shared').textContent = '';
    $('letter').hidden = true;
    if (held) {
      showNext();
      clock = setInterval(showNext, 1000);
    }

    $('building').hidden = true;
    card.hidden = false;
    // The headline is read by having the focus moved to it; the rest is read after it.
    say(held ? `${starsSaid(stars)}. ${scored(level, score)}.` : $('detail').textContent);
    $('headline').focus({ preventScroll: true });
    card.scrollIntoView({ block: 'nearest', behavior: stillness.matches ? 'auto' : 'smooth' });
  }

  /**
   * What there is to play after this one: the wait for it, or the way to it. It is asked again
   * every second, so a card left up over midnight turns from the one into the other.
   */
  function showNext() {
    const now = new Date();
    const minutes = minutesToNext(level.date, now);
    const waiting = minutes !== null;
    const words = waiting ? nextIn(minutes) : '';
    if ($('next-wait').textContent !== words) $('next-wait').textContent = words;
    $('next-today').hidden = waiting;
    // The book of days has a last page, and nothing is promised past it.
    $('next').hidden = !levelOn(waiting ? dayAfter(level.date) : today(now));
  }

  /** Fetches her back, with the fencing left up so a gap can be closed or a pen widened. */
  function resume() {
    phase = 'building';
    clearInterval(clock);
    thrown = null;
    pig.style.transition = 'none';
    pig.style.transform = home;
    pig.style.opacity = 1;
    $('verdict').hidden = true;
    $('building').hidden = false;
    refresh();
    tiles.find((button) => button.tabIndex === 0).focus({ preventScroll: true });
    // The verdict may have pulled the page down to be read. The board is at the top of it.
    window.scrollTo({ top: 0, behavior: stillness.matches ? 'auto' : 'smooth' });
  }

  $('fix').addEventListener('click', resume);
  $('bigger').addEventListener('click', resume);
  $('over').addEventListener('click', () => {
    resume();
    clear();
  });

  // MARK: Telling somebody

  $('share').addEventListener('click', async () => {
    const text = shareText(level, score);
    if (navigator.share) {
      try {
        await navigator.share({ text });
        count('Web.shared', { by: 'sheet' });
        return;
      } catch (error) {
        // Backing out of the share sheet is an answer. Anything else is a sheet that did not
        // come up, and the clipboard is the way round it.
        if (error.name === 'AbortError') return;
      }
    }
    try {
      await navigator.clipboard.writeText(text);
      $('shared').textContent = 'Copied. Paste it to a friend.';
      count('Web.shared', { by: 'copy' });
    } catch {
      $('shared').textContent = 'Copy this and send it to a friend:';
      $('letter').value = text;
      $('letter').hidden = false;
      $('letter').select();
    }
  });

  // `/daily` left open overnight is yesterday's board under today's address. The fencing is
  // kept, so nothing is lost by turning the page.
  if (!window.location.pathname.startsWith('/day/')) {
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden && today(new Date()) !== level.date) window.location.reload();
    });
  }

  reconsider();
}
