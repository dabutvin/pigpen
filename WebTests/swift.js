// Reads the generated Swift, so that what the web plays is checked against the book the app
// ships rather than against a copy of it.

import { readFileSync } from 'node:fs';

const root = new URL('../', import.meta.url);

export function source(path) {
  return readFileSync(new URL(path, root), 'utf8');
}

/** Every line of a Swift file that opens with a date, with the indentation off it. */
export function datedLines(path) {
  return source(path).split('\n').map((line) => line.trim()).filter((line) => /^\d{4}-/.test(line));
}
