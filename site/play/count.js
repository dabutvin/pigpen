// What the page counts, and how it leaves: the web's own short version of `Analytics` and
// `TelemetryDeckSink`. Posted to TelemetryDeck by hand rather than by somebody's script, so
// nothing on this site is anybody else's code.
//
// It counts visits and not people. The number that ties a visit's signals together is minted
// when the page opens and held in memory, so it goes when the page does. Nothing is written
// down, so nobody can be known again tomorrow.

/**
 * The website's own app in TelemetryDeck, kept apart from the game's so that visitors here are
 * never added to the players there. Not a secret: anybody can read it here. Empty, nothing is
 * sent.
 */
export const APP_ID = '1766C7E1-5886-4CFF-AE1A-8AE31280E6A8';

/** The plain ingest address, the same one the game posts to. */
export const ENDPOINT = 'https://nom.telemetrydeck.com/v2/';

/**
 * Whether this visit may be counted. A browser that asks not to be tracked is taken at its
 * word, though this would not track it, and a browser being driven by a script is not a player.
 */
export function mayCount({ globalPrivacyControl, doNotTrack, webdriver }) {
  return !globalPrivacyControl && doNotTrack !== '1' && !webdriver;
}

/** The source a link was marked with, `reddit` for `?from=reddit`, and `none` for no plain one. */
export function sourceOf(search) {
  const from = new URLSearchParams(search).get('from') ?? '';
  return /^[A-Za-z0-9-]{1,20}$/.test(from) ? from : 'none';
}

/** The site a visitor came from, by name only: never the page on it, nor what they looked for. */
export function siteOf(referrer, ours) {
  try {
    const { hostname } = new URL(referrer);
    return hostname && hostname !== ours ? hostname.replace(/^www\./, '') : 'none';
  } catch {
    return 'none';
  }
}

/** One signal as the ingest API wants it. Every value in the payload goes as text. */
export function signal(type, about, { appID, visit, isTest, now, value }) {
  const row = {
    receivedAt: now.toISOString().replace(/\.\d+Z$/, '+0000'),
    appID,
    clientUser: visit,
    sessionID: visit,
    type,
    payload: Object.fromEntries(Object.entries(about).map(([name, said]) => [name, String(said)])),
    isTestMode: String(isTest),
  };
  if (value !== undefined) row.floatValue = value;
  return row;
}

/** How long to wait before each new go at a post that failed. After the last, that wait repeats. */
const WAITS = [2_000, 8_000, 30_000];

/** The most held on to at once, so a long evening offline does not end in one enormous post. */
const MOST = 50;

/**
 * Something to call with what happened. `always` goes with every signal. A page that is not on
 * pigpen.app, such as a preview or a checkout, marks everything as a test.
 *
 * Signals wait in memory until they are known to have arrived, one post at a time, and a post
 * that fails is sent again with whatever has happened since. They go when the page goes: nothing
 * unsent is written down.
 */
export function counter(always, {
  appID = APP_ID,
  browser = navigator,
  host = location.hostname,
  post = fetch,
  page = globalThis.document,
  later = setTimeout,
} = {}) {
  if (!appID || !mayCount(browser)) return () => {};
  const visit = [...crypto.getRandomValues(new Uint8Array(16))]
    .map((byte) => byte.toString(16).padStart(2, '0')).join('');

  let waiting = [];
  let sending = false;
  let resting = false;
  let failures = 0;

  /** Posts these, and says whether they are done with: taken, or refused for good. */
  async function deliver(rows, leaving) {
    try {
      const answer = await post(ENDPOINT, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(rows),
        // Only for a page on its way out, where it lets the post outlive the page.
        keepalive: leaving,
        credentials: 'omit',
        referrerPolicy: 'no-referrer',
      });
      // A refusal would be a refusal the second time. A server in trouble may not be.
      return answer.ok || (answer.status < 500 && answer.status !== 429);
    } catch {
      return false;
    }
  }

  async function send() {
    if (sending || resting || !waiting.length) return;
    sending = true;
    const rows = waiting;
    waiting = [];
    // The App Store button may take the page with it, so its post has to manage without one.
    const done = await deliver(rows, rows.some((row) => row.type === 'Web.storeOpened'));
    sending = false;

    if (done) {
      failures = 0;
      send();
      return;
    }
    waiting = [...rows, ...waiting].slice(0, MOST);
    resting = true;
    later(() => {
      resting = false;
      send();
    }, WAITS[Math.min(failures, WAITS.length - 1)]);
    failures += 1;
  }

  // The last chance for anything still waiting: a phone put away, or a press on the App Store
  // button. What is already on its way is left to arrive, rather than sent and counted twice.
  page?.addEventListener('visibilitychange', async () => {
    if (!page.hidden || !waiting.length) return;
    const rows = waiting;
    waiting = [];
    if (await deliver(rows, true)) return;
    waiting = [...rows, ...waiting].slice(0, MOST);
    send();
  });

  return (type, about = {}, value = undefined) => {
    // The puzzle is never held up by the counting of it.
    if (waiting.length >= MOST) return;
    waiting.push(signal(type, { ...always, ...about }, {
      appID, visit, value, isTest: host !== 'pigpen.app', now: new Date(),
    }));
    send();
  };
}
