// What the browser remembers of a day: the fencing left standing, and the best score a pen on
// it has been worth. It never leaves the browser.
//
// A browser may refuse storage outright — private windows, a full disk, a visitor who has
// turned it off — and some refuse by throwing at the mention of it. A page that could not
// remember is still a page that plays, so every refusal is taken quietly.

const KEY = 'pigpen.day.';

/** What was kept for a day, as `{ fences, best }`. Anything unreadable is nothing kept. */
export function recall(day) {
  try {
    const kept = JSON.parse(window.localStorage.getItem(KEY + day)) ?? {};
    return {
      fences: Array.isArray(kept.fences) ? kept.fences : [],
      best: Number.isInteger(kept.best) && kept.best > 0 ? kept.best : 0,
    };
  } catch {
    return { fences: [], best: 0 };
  }
}

export function keep(day, fences, best) {
  try {
    window.localStorage.setItem(KEY + day, JSON.stringify({ fences: [...fences], best }));
  } catch {
    // Nothing to do about it, and nothing the player needs telling.
  }
}
