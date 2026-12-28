// What the page counts, and how it leaves: the web's own short version of `Analytics` and
// `TelemetryDeckSink`. One POST to TelemetryDeck for each thing that happens, by hand rather
// than by somebody's script, so nothing on this site is anybody else's code.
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

/**
 * Something to call with what happened. `always` goes with every signal. A page that is not on
 * pigpen.app, such as a preview or a checkout, marks everything as a test.
 */
export function counter(always, { appID = APP_ID, browser = navigator, host = location.hostname, post = fetch } = {}) {
  if (!appID || !mayCount(browser)) return () => {};
  const visit = [...crypto.getRandomValues(new Uint8Array(16))]
    .map((byte) => byte.toString(16).padStart(2, '0')).join('');

  return (type, about = {}, value = undefined) => {
    try {
      const row = signal(type, { ...always, ...about }, {
        appID, visit, value, isTest: host !== 'pigpen.app', now: new Date(),
      });
      // `keepalive` lets one out that is sent as the page is being left for the App Store. No
      // second go: a count that does not arrive is a count nobody misses.
      Promise.resolve(post(ENDPOINT, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify([row]),
        keepalive: true,
        credentials: 'omit',
        referrerPolicy: 'no-referrer',
      })).catch(() => {});
    } catch {
      // The puzzle is never held up by the counting of it.
    }
  };
}
