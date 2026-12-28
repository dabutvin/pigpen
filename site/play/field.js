// Paints the board: the meadow's field out of `FieldView` and `FieldSkin`, drawn again on a
// canvas, so a day on the web is the same ground, the same water and the same fencing as the
// day in the app. The board keeps its daylight in dark mode, as it does there: it is the thing
// being read rather than the thing being looked at.
//
// It knows how a field looks and nothing about how one is played.

import { WORTH } from './rules.js';

const GROUND = ['rgb(245 235 212)', 'rgb(237 224 196)', 'rgb(219 204 173)'];
const GRIT = 'rgb(184 161 128 / 0.35)';
const WATER = 'rgb(158 204 235)';
const DEEP = '128 181 224';
const LIGHT = '247 252 255';
const SHORE = 'rgb(232 224 204 / 0.5)';
const POST = '69 43 26';
const RAIL = 'rgb(158 107 61)';
const PICKET = 'rgb(199 153 99)';
const PEN = '250 199 84';
const CREAM = '252 242 222';
const BARN = 'rgb(179 69 56)';
const GRASS = 'rgb(120 173 97)';

const GLYPHS = { a: ['🍎', 0.58], x: ['☠️', 0.68] };

/** The app's own seeded scatter, so the stones lie where they lie on the phone. */
function scatter(seed) {
  let state = BigInt.asUintN(64, BigInt(seed) * 2862933555777941757n + 3037000493n);
  return (low = 0, high = 1) => {
    state = BigInt.asUintN(64, state * 6364136223846793005n + 1442695040888963407n);
    return low + (Number((state >> 33n) % 10000n) / 10000) * (high - low);
  };
}

/**
 * The painter for one board on one canvas. `resize` is told the width there is, `draw` is told
 * how the field stands, and nothing is kept between the two but the ground, which never
 * changes and is a few hundred stones.
 */
export function fieldPainter(canvas, level) {
  const { rows, columns } = level;
  const context = canvas.getContext('2d');
  const ground = document.createElement('canvas');
  let cell = 0;
  let density = 1;

  const each = [...level.tiles].map((kind, tile) => ({
    kind, tile, row: Math.floor(tile / columns), column: tile % columns,
  }));
  const lake = each.filter(({ kind }) => kind === '~');

  function resize(width) {
    cell = width / columns;
    density = Math.min(window.devicePixelRatio || 1, 3);
    for (const sheet of [canvas, ground]) {
      sheet.width = Math.round(width * density);
      sheet.height = Math.round(cell * rows * density);
    }
    const under = ground.getContext('2d');
    under.setTransform(density, 0, 0, density, 0, 0);
    paintGround(under);
  }

  /** The board's outline: a plot somebody staked out, with the corners taken off lightly. */
  function rim(inset = 0) {
    const path = new Path2D();
    const [x, y] = [inset, inset];
    const [width, height] = [columns * cell - 2 * inset, rows * cell - 2 * inset];
    const r = Math.max(cell * 0.3 - inset, 0);
    path.moveTo(x + r, y);
    path.arcTo(x + width, y, x + width, y + height, r);
    path.arcTo(x + width, y + height, x, y + height, r);
    path.arcTo(x, y + height, x, y, r);
    path.arcTo(x, y, x + width, y, r);
    path.closePath();
    return path;
  }

  /**
   * A run of tiles as one shape with its outside corners taken off. `shore` leaves out the
   * sides where one tile of the run meets the next, which is the path to stroke; the whole of
   * it is the path to fill. Ground off the map counts as more of the run, so a river that
   * reaches the rim is not rounded away from it.
   */
  function outline(run, radius, shore) {
    const belongs = (row, column) =>
      row < 0 || row >= rows || column < 0 || column >= columns || run.has(row * columns + column);
    const path = new Path2D();

    for (const tile of run) {
      const [row, column] = [Math.floor(tile / columns), tile % columns];
      const [left, top, right, bottom] = [column, row, column + 1, row + 1].map((n) => n * cell);
      const joined = [
        belongs(row - 1, column), belongs(row, column + 1), belongs(row + 1, column), belongs(row, column - 1),
      ];
      const corners = [[left, top], [right, top], [right, bottom], [left, bottom]];
      // The corner a side sets out from is turned only when neither side meeting at it carries on.
      const turn = corners.map((_, i) => (joined[i] || joined[(i + 3) % 4] ? 0 : radius));
      let down = false;

      for (let i = 0; i < 4; i += 1) {
        if (shore && joined[i]) {
          down = false;
          continue;
        }
        const j = (i + 1) % 4;
        const k = (i + 2) % 4;
        const [from, to] = [corners[i], corners[j]];
        const along = [Math.sign(to[0] - from[0]), Math.sign(to[1] - from[1])];
        const after = [Math.sign(corners[k][0] - to[0]), Math.sign(corners[k][1] - to[1])];
        if (!down) path.moveTo(from[0] + along[0] * turn[i], from[1] + along[1] * turn[i]);
        path.lineTo(to[0] - along[0] * turn[j], to[1] - along[1] * turn[j]);
        if (turn[j] > 0) {
          path.quadraticCurveTo(to[0], to[1], to[0] + after[0] * turn[j], to[1] + after[1] * turn[j]);
        }
        down = true;
      }
      if (!shore) path.closePath();
    }
    return path;
  }

  function paintGround(c) {
    const fall = (from, to) => {
      const gradient = c.createLinearGradient(0, 0, 0, rows * cell);
      [from, to].flat().forEach((colour, i, all) => gradient.addColorStop(i / (all.length - 1), colour));
      return gradient;
    };

    c.save();
    c.clip(rim());
    c.fillStyle = fall(GROUND, []);
    c.fillRect(0, 0, columns * cell, rows * cell);

    for (const { kind, row, column } of each) {
      if (kind === '~') continue;
      const [x, y] = [column * cell, row * cell];
      const patch = { 0: 'rgb(255 255 255 / 0.03)', 3: 'rgb(0 0 0 / 0.03)' }[(row * 7 + column * 11) % 5];
      if (patch) {
        c.fillStyle = patch;
        c.fillRect(x, y, cell, cell);
      }
      // Three stones a tile, turned up out of the mud.
      const next = scatter(row * 73 + column * 19 + 7);
      c.fillStyle = GRIT;
      for (let stone = 0; stone < 3; stone += 1) {
        const [across, down] = [next(), next()];
        c.beginPath();
        c.arc(x + cell * (0.2 + across * 0.6), y + cell * (0.2 + down * 0.6), cell * 0.04, 0, Math.PI * 2);
        c.fill();
      }
    }

    // Scratched into the mud: a light line under a dark one. They have to be clear enough to
    // count tiles along, since counting tiles is the game.
    for (const [drop, colour] of [[1, 'rgb(245 235 212 / 0.5)'], [0, 'rgb(219 204 173 / 0.65)']]) {
      c.strokeStyle = colour;
      c.lineWidth = 1;
      c.beginPath();
      for (let row = 0; row <= rows; row += 1) {
        c.moveTo(0, row * cell + drop);
        c.lineTo(columns * cell, row * cell + drop);
      }
      for (let column = 0; column <= columns; column += 1) {
        c.moveTo(column * cell, drop);
        c.lineTo(column * cell, rows * cell + drop);
      }
      c.stroke();
    }

    paintWater(c, fall(WATER, `rgb(${DEEP})`));
    c.restore();
  }

  /**
   * The water, sunk into the field rather than coloured onto it: the far bank throws a shadow
   * down across it and only the near shore catches the light, which is what says at a glance
   * that this is a wall being given away.
   */
  function paintWater(c, fill) {
    if (lake.length === 0) return;
    const wet = new Set(lake.map(({ tile }) => tile));
    const body = outline(wet, cell * 0.42, false);
    const bank = outline(wet, cell * 0.42, true);

    c.strokeStyle = SHORE;
    c.lineWidth = cell * 0.18;
    c.stroke(bank);
    c.fillStyle = fill;
    c.fill(body);

    c.save();
    c.clip(body);
    const dry = (row, column) =>
      row >= 0 && row < rows && column >= 0 && column < columns && !wet.has(row * columns + column);
    const wash = (x, y, dx, dy, reach, colour, strength) => {
      const gradient = c.createLinearGradient(x, y, x + dx * reach, y + dy * reach);
      gradient.addColorStop(0, `rgb(${colour} / ${strength})`);
      gradient.addColorStop(1, `rgb(${colour} / 0)`);
      c.fillStyle = gradient;
      c.fillRect(
        Math.min(x, x + dx * reach), Math.min(y, y + dy * reach),
        Math.abs(dx) * reach || cell, Math.abs(dy) * reach || cell,
      );
    };
    for (const { row, column } of lake) {
      const [x, y] = [column * cell, row * cell];
      if (dry(row - 1, column)) wash(x, y, 0, 1, cell * 0.34, DEEP, 0.6);
      if (dry(row, column - 1)) wash(x, y, 1, 0, cell * 0.2, DEEP, 0.32);
      if (dry(row, column + 1)) wash(x + cell, y, -1, 0, cell * 0.2, DEEP, 0.32);
      if (dry(row + 1, column)) wash(x, y + cell, 0, -1, cell * 0.22, LIGHT, 0.5);
    }

    c.strokeStyle = `rgb(${LIGHT} / 0.42)`;
    c.lineWidth = Math.max(1, cell * 0.05);
    c.lineCap = 'round';
    c.beginPath();
    for (const { row, column } of lake) {
      const next = scatter(row * 131 + column * 57 + 3);
      for (let ripple = 0; ripple < 2; ripple += 1) {
        if (next() >= 0.38) continue;
        const span = cell * next(0.32, 0.62);
        const x = column * cell + cell * 0.08 + next() * (cell * 0.84 - span);
        const y = row * cell + cell * (0.14 + next() * 0.72);
        c.moveTo(x, y);
        c.quadraticCurveTo(x + span / 2, y - cell * 0.13, x + span, y);
      }
    }
    c.stroke();
    c.restore();

    c.strokeStyle = `rgb(${DEEP} / 0.55)`;
    c.lineWidth = Math.max(1, cell * 0.035);
    c.stroke(bank);
  }

  /** Three pointed pickets with two rails across them, on ground churned dark. */
  function paintFence(tile) {
    const c = context;
    const size = cell * 0.9;
    const x = (tile % columns) * cell + cell * 0.05;
    const y = Math.floor(tile / columns) * cell + cell * 0.05;
    const slab = (drop, colour) => {
      c.fillStyle = colour;
      c.beginPath();
      const r = cell * 0.15;
      c.moveTo(x + r, y + drop);
      c.arcTo(x + size, y + drop, x + size, y + drop + size, r);
      c.arcTo(x + size, y + drop + size, x, y + drop + size, r);
      c.arcTo(x, y + drop + size, x, y + drop, r);
      c.arcTo(x, y + drop, x + size, y + drop, r);
      c.fill();
    };
    slab(cell * 0.06, 'rgb(0 0 0 / 0.22)');
    slab(0, `rgb(${POST})`);

    const width = size * 0.17;
    const [top, foot] = [y + size * 0.11, y + size * 0.93];
    for (const along of [0.2, 0.5, 0.8]) {
      const middle = x + size * along;
      const side = middle - width / 2;
      c.fillStyle = PICKET;
      c.beginPath();
      c.moveTo(side, foot);
      c.lineTo(side, top);
      c.lineTo(middle, top - size * 0.07);
      c.lineTo(side + width, top);
      c.lineTo(side + width, foot);
      c.fill();
      c.fillStyle = 'rgb(255 255 255 / 0.2)';
      c.fillRect(side, top, width * 0.36, foot - top);
    }

    c.lineCap = 'round';
    for (const [drop, thickness, colour] of [[0.06, 0.1, 'rgb(0 0 0 / 0.2)'], [0, 0.13, RAIL]]) {
      c.strokeStyle = colour;
      c.lineWidth = size * thickness;
      c.beginPath();
      for (const rail of [0.4, 0.72]) {
        c.moveTo(x + size * 0.06, y + size * (rail + drop));
        c.lineTo(x + size * 0.94, y + size * (rail + drop));
      }
      c.stroke();
    }
  }

  /** The pen's wash: gold, and the whole colour wheel for one with nothing left to beat. */
  function paintPen(pen, isBest, turns) {
    const c = context;
    const shape = outline(pen, cell * 0.3, false);
    c.save();
    c.clip(shape);
    c.fillStyle = `rgb(${PEN} / 0.45)`;
    c.fill(shape);
    c.strokeStyle = `rgb(${PEN} / 0.7)`;
    c.lineWidth = cell * 0.18;
    c.stroke(outline(pen, cell * 0.3, true));

    if (isBest) {
      const across = [...pen].map((tile) => tile % columns);
      const down = [...pen].map((tile) => Math.floor(tile / columns));
      const gradient = c.createLinearGradient(
        Math.min(...across) * cell, Math.min(...down) * cell,
        (Math.max(...across) + 1) * cell, (Math.max(...down) + 1) * cell,
      );
      for (let stop = 0; stop <= 6; stop += 1) {
        gradient.addColorStop(stop / 6, `hsl(${(turns * 360 + stop * 60) % 360} 90% 59%)`);
      }
      c.globalAlpha = 0.7;
      c.fillStyle = gradient;
      c.fill(shape);
    }
    c.restore();
  }

  /**
   * An apple or a skull lying on the mud. One the wall has closed over falls back into the
   * ground, and what it has done to the score is stamped on its tile instead.
   */
  function paintTreat({ kind, row, column }, counted) {
    const c = context;
    const [x, y] = [(column + 0.5) * cell, (row + 0.5) * cell];
    const [glyph, scale] = GLYPHS[kind];
    c.save();
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.globalAlpha = counted ? 0.3 : 1;
    c.fillStyle = 'rgb(0 0 0 / 0.16)';
    c.beginPath();
    c.ellipse(x, y + cell * 0.29, cell * 0.26, cell * 0.07, 0, 0, Math.PI * 2);
    c.fill();
    c.fillStyle = '#000';
    c.font = `${cell * scale}px sans-serif`;
    c.fillText(glyph, x, y + cell * 0.04);

    if (counted) {
      c.globalAlpha = 1;
      c.font = `800 ${cell * 0.4}px ui-rounded, "SF Pro Rounded", system-ui, sans-serif`;
      c.shadowColor = 'rgb(0 0 0 / 0.75)';
      c.shadowBlur = cell * 0.1 * density;
      c.shadowOffsetY = cell * 0.03 * density;
      c.fillStyle = `rgb(${CREAM})`;
      c.fillText(WORTH[kind] > 0 ? `+${WORTH[kind]}` : `${WORTH[kind]}`, x, y);
    }
    c.restore();
  }

  /** The way she got out: a line of steps from her tile to the rim, and an arrow over it. */
  function paintTrail({ route, exit: [down, across] }) {
    const c = context;
    const points = route.map((tile) => [
      ((tile % columns) + 0.5) * cell, (Math.floor(tile / columns) + 0.5) * cell,
    ]);
    const [x, y] = points.at(-1);
    const tip = [x + across * cell * 0.42, y + down * cell * 0.42];
    const barb = (side) => [
      tip[0] - across * cell * 0.24 + down * cell * 0.2 * side,
      tip[1] - down * cell * 0.24 + across * cell * 0.2 * side,
    ];

    c.save();
    c.lineCap = 'round';
    c.lineJoin = 'round';
    for (const [colour, width] of [[`rgb(${CREAM})`, 0.2], [BARN, 0.11]]) {
      c.strokeStyle = colour;
      c.lineWidth = cell * width;
      c.setLineDash([cell * 0.01, cell * 0.25]);
      c.beginPath();
      points.forEach(([px, py], i) => (i ? c.lineTo(px, py) : c.moveTo(px, py)));
      c.lineTo(...tip);
      c.stroke();
      c.setLineDash([]);
      c.beginPath();
      c.moveTo(...barb(1));
      c.lineTo(...tip);
      c.lineTo(...barb(-1));
      c.stroke();
    }
    c.restore();
  }

  /** A handful of scraps thrown up out of the pig's own tile, tumbling back over the pen. */
  function paintConfetti(isBest, elapsed) {
    const c = context;
    const [row, column] = [Math.floor(level.pig / columns), level.pig % columns];
    const next = scatter(row * 31 + column + 1);
    for (let scrap = 0; scrap < 32; scrap += 1) {
      const [delay, life] = [next(0, 0.22), next(1, 1.6)];
      const [heading, speed] = [next(-0.82, -0.18) * Math.PI, next(1.9, 3.5)];
      const [size, spin, tumble, hue] = [cell * next(0.1, 0.17), next(0, 6.3), next(5, 13), next()];
      const age = elapsed - delay;
      if (age <= 0 || age >= life) continue;

      const x = (column + 0.5 + Math.cos(heading) * speed * age) * cell;
      const y = (row + 0.5 + Math.sin(heading) * speed * age + 2.7 * age * age) * cell;
      const width = size * (0.2 + 0.8 * Math.abs(Math.cos(spin + tumble * age)));
      c.globalAlpha = 0.92 * Math.min(1, age * 8) * Math.min(1, (life - age) / 0.35);
      c.fillStyle = isBest
        ? `hsl(${hue * 360} 90% 59%)`
        : [`rgb(${PEN})`, `rgb(${CREAM})`, BARN, GRASS][Math.floor(hue * 4)];
      c.fillRect(x - width / 2, y - size * 0.34, width, size * 0.68);
    }
    c.globalAlpha = 1;
  }

  /**
   * The field as it stands. `turns` is how far round the wheel the rainbow has drifted, and
   * `confetti` how many seconds ago it was thrown, or null for none in the air.
   */
  function draw({ fences, pen, isBest, trail, turns = 0, confetti = null }) {
    const c = context;
    c.setTransform(1, 0, 0, 1, 0, 0);
    c.clearRect(0, 0, canvas.width, canvas.height);
    c.drawImage(ground, 0, 0);
    c.setTransform(density, 0, 0, density, 0, 0);

    c.save();
    c.clip(rim());
    for (const tile of fences) paintFence(tile);
    if (pen) paintPen(pen, isBest, turns);
    c.restore();

    const timber = Math.max(2, cell * 0.1);
    c.strokeStyle = `rgb(${POST} / 0.85)`;
    c.lineWidth = timber;
    c.stroke(rim(timber / 2));

    for (const tile of each) {
      if (GLYPHS[tile.kind]) paintTreat(tile, Boolean(pen?.has(tile.tile)));
    }
    if (trail) paintTrail(trail);
    if (confetti !== null) paintConfetti(isBest, confetti);
  }

  return { resize, draw };
}
