// The way to the App Store: the link itself, and who there is any use offering it to.
//
// The link is a campaign link, so App Store Connect can say how many downloads the web puzzle
// brings and which post or postcard they came by. Apple does the counting, once somebody
// follows it. Nothing here writes the source down or sends it anywhere of its own accord.

const APP = 'https://apps.apple.com/app/id6798006772';

/**
 * The provider token, the `pt` out of a campaign link App Store Connect has made. It is digits,
 * and it is not a secret: it is in every campaign link there is. Without it Apple files a
 * campaign under nobody, so while this is empty the link goes out plain.
 */
export const PROVIDER = '';

/**
 * The campaign a visit counts towards: `web-reddit` for an address ending `?from=reddit`, and
 * `web-daily` for one that does not say, or says something that is not a plain short name.
 */
export function campaign(search) {
  const from = new URLSearchParams(search).get('from') ?? '';
  return /^[A-Za-z0-9-]{1,20}$/.test(from) ? `web-${from}` : 'web-daily';
}

export function appStoreLink(search, provider = PROVIDER) {
  return provider ? `${APP}?pt=${provider}&ct=${campaign(search)}&mt=8` : APP;
}

/**
 * What the page is being read on, as far as the App Store is concerned: `apple` for a phone or
 * tablet that can install the game, `android` for one that cannot, `desktop` for the rest.
 *
 * An iPad gives itself out as a Mac. No Mac has a screen that takes more than one finger.
 */
export function deviceOf({ userAgent, maxTouchPoints = 0 }) {
  if (/Android/i.test(userAgent)) return 'android';
  if (/iPhone|iPad|iPod/.test(userAgent)) return 'apple';
  return /Macintosh/.test(userAgent) && maxTouchPoints > 1 ? 'apple' : 'desktop';
}
