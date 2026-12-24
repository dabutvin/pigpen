# The App Store listing

Every word the store asks for, written down here so filling in App Store Connect is
transcription rather than composition. The live listing is the source of truth: when it is
changed in App Store Connect, the change is copied back here, not the other way round. Each field fits its limit as written — the limits are
noted so an edit here knows what it is editing against. Screenshots come from the **App Store
Assets** workflow ([app-store-assets.md](app-store-assets.md)); the URLs and the checklist
that goes with all of this are in the README under *Before a submission*. Once it is pasted
in, the **App Store Listing Check** workflow (Actions tab, `Tools/check_listing.py`) reads the
version back out of App Store Connect in every language and fails on anything missing or over
its limit — read-only, so it is safe to run as often as you like before submitting.

## App Information

| Field | Value | Limit |
| --- | --- | --- |
| Name | `Pigpen - Build the perfect pen` | 30 |
| Subtitle | `A cozy fence puzzle adventure` | 30 |
| Primary category | Games → Puzzle | |
| Secondary category | Games → Board | |
| Privacy Policy URL | `https://pigpen.app/privacy.html` | |
| Content rights | Does not contain third-party content | |

The name is at the limit to the character: `Pigpen` alone keeps the word a player searches
for at the front, and the rest says what the game is before the subtitle gets a word in.

## The version page

**Promotional text** — the one field that can change without a new build, so it carries the
seasonal line if there ever is one. 170 characters; this is 150. The store's web page does not
show it, so it is the one field here not checked against the live listing:

> A cozy puzzle about a pig and some fences. Twelve worlds, a boss at the end of
> each, and a new board every morning. No ads, no account — just the pig.

**Description** — 4,000 characters allowed, and nowhere near it: only the first few lines
show before the fold, so the hook does the selling. As it stands on the listing:

> Pig needs a bigger pen. You need a good puzzle.
>
> Pigpen is a daily puzzle game about building the biggest pen you can with a limited number
> of fence pieces.
>
> Each puzzle gives you a new board, a set number of fences, and one simple goal: use every
> piece and enclose as much space as possible. Tap to place fences, plan your route, and
> watch out for obstacles, bonuses, and other surprises along the way.
>
> The rules are simple. Finding the best solution is not.
>
> Play a new puzzle every day, build your streak, and see if you can earn all three stars.
> Then keep exploring new worlds, each with its own layouts, challenges, and twists.
>
> • A fresh puzzle every day
> • Quick, satisfying puzzles that are easy to learn
> • Streaks to keep you coming back
> • Three-star challenges for better solutions
> • New worlds with unique boards and mechanics
> • A small pig with very big pen ambitions
>
> How big can you build?

(Line breaks inside a paragraph above are only this file's wrapping — each paragraph is one
line in App Store Connect.)

**Keywords** — 100 characters, commas and all; this is 86. The name and subtitle are already
searched, so `pigpen`, `cozy` and `puzzle` are not spent again here. Like the promotional
text, the store never shows these, so they are as written here rather than as checked:

```
pig,puzzle,logic,cozy,daily,brain,fence,farm,grid,relax,casual,pen,animal,board,teaser
```

**What's New** — one entry per shipped version, newest first, each written to be read by a
player deciding whether to update. As the listing's version history has them:

For 1.7, in the three languages the listing has:

> Yesterday's daily puzzle is now free! Missed a day? Finish it the next day and your streak
> carries on.
>
> Daily puzzles now earn Pig new outfits: a Lucky Clover at 7, a Bell at 30 and a pair of
> Wings at 100. Puzzles you've already finished on time count too.
>
> Plus a round of improvements and fixes.

> Das Tagesrätsel von gestern ist jetzt kostenlos! Einen Tag verpasst? Löse es am nächsten
> Tag, und deine Serie geht weiter.
>
> Mit Tagesrätseln verdienst du jetzt neue Kostüme für Pig: einen Glücksklee nach 7, ein
> Glöckchen nach 30 und ein Paar Flügel nach 100. Rätsel, die du schon rechtzeitig gelöst
> hast, zählen mit.
>
> Dazu eine Runde Verbesserungen und Fehlerbehebungen.

> Вчерашняя головоломка дня теперь бесплатна! День пропущен? Пройди её на следующий, и серия
> продолжится.
>
> За головоломки дня Pig теперь получает новые наряды: счастливый клевер за 7, колокольчик
> за 30 и крылья за 100. Головоломки, уже пройденные вовремя, тоже считаются.
>
> А ещё улучшения и исправления.

For 1.6:

> Pigpen now speaks German!
>
> Sharing your daily puzzle is now one tap: hold your pen and press Share your score to send
> your stars, score and time to a friend, with no spoilers.
>
> Reminders are also easier to set up, plus a round of improvements and fixes.

For 1.4:

> Improved Pigpen notifications!
>
> Make it easier to get to the next free level unlock and other fixes and improvements
> throughout.

For 1.3:

> You can now share your daily puzzle wins with your friends!
>
> Also added a few more outfits for Pig to wear, some stats hidden in the map, and a round of
> improvements and fixes throughout.

For 1.2:

> Pigpen has sound now! If you'd rather play in quiet, the sound and haptics switches are
> right at the top of Settings.
>
> There's also a new dressing barn in the meadow with 10 accessories for Pig to wear!
>
> Elsewhere, a round of improvements and minor fixes.

For 1.1:

> All new story cut scenes and improvements to the user interface.

For 1.0.0:

> The first release: twelve worlds, a daily puzzle, and a pig.

**Support URL** `https://pigpen.app/support.html` · **Marketing URL** `https://pigpen.app`

## App Review Information

Contact: a real first and last name, `support@pigpen.app`, and a phone number that answers.
Sign-in required: **off** — there is no account in the game. Notes, as drafted for
1.7.0:

> Note: the core gameplay is unchanged in this update. What is new: yesterday's daily puzzle
> is now free alongside today's; three new cosmetic outfits for the pig are earned by
> completing 7, 30 and 100 daily puzzles on time; the purchase sheet leads with past daily
> puzzles when opened from the Archive; plus small fixes. Updated screen recording attached.
>
> 1. Screen recording — Attached. Captured on a physical device (iPhone 14 Pro, iOS 26.6),
> beginning at app launch and showing the tutorial, completing a puzzle, the daily puzzle, the
> Archive, and the notification permission prompt raised from the reminder settings. The app
> has no account registration, login or account deletion (there are no accounts), no
> user-generated content and no tracking. The only permission it ever requests is the optional
> notification permission shown in the recording.
>
> 2. Devices and operating systems tested — iPhone 14 Pro on iOS 26.6 and iPhone 15 Pro on iOS
> 26.6. In addition, automated unit tests run on an iPhone simulator, and the main screens are
> captured on iPhone and iPad simulators for review.
>
> 3. Functions and target audience — Pigpen is a casual single-player puzzle game. Each level
> gives the player a grid, a pig and a fixed budget of fence pieces; the goal is to enclose
> the pig, scoring points for the ground, apples and hazards the pen contains. It has 108
> levels across twelve themed worlds plus one new calendar-based puzzle each day. The audience
> is general/all ages (rated 4+): players who enjoy short, self-contained logic puzzles. The
> game is offline and ad-free, with no account and no data linked to a person.
>
> 4. Setup and access — None required. There is no sign-in and no sample files; every feature
> is in the build and works offline immediately after install. The first launch opens a short
> interactive tutorial; Play starts the first world; the daily puzzle is on the title screen.
>
> 5. External services — The core game uses none: all puzzles ship inside the app. The only
> integrations are (a) Apple's StoreKit for the single in-app purchase, and (b) TelemetryDeck,
> an anonymous, opt-out analytics service (Settings → Privacy; no advertising identifier,
> nothing linked to a user, matching the privacy labels). Daily reminders are local
> notifications; no push server is involved. No AI services, data providers or authentication
> services are used.
>
> 6. Regional differences — None. The app works identically in all territories, the daily
> puzzle is the same for every player, and all content ships in the binary. It is available in
> English, German and Russian.
>
> 7. Regulated industry / third-party material — Not applicable. The app operates in no
> regulated industry, and all content (art, code, puzzles, text) is original first-party work
> with no protected third-party material.
>
> 8. In-App Purchase — One non-consumable, "The Full Game" (com.pigpen.app.fullgame, $3.99): a
> one-time payment that opens every level in every world at once and every past day in the
> Archive. No subscriptions, no consumables. The free download includes the entire first world
> (nine levels, the last being its boss), today's and yesterday's daily puzzles, and one new
> level a day in the later worlds. To reach the purchase sheet on a fresh install: tap the
> daily puzzle archive on the title screen, then tap any day BEFORE YESTERDAY (today and
> yesterday open for free). The sheet shows the price and "Restore a purchase". It also
> appears when tapping a level still on its 24-hour wait, or a world not yet reached on the
> universe map, which opens after the first world's boss is beaten.

The opening note and the screen recording are per release: rewrite the one and record the other
on the build being submitted. The notes field holds 4,000 characters.

## The purchase

Created under the app's **In-App Purchases**, and — the part that is easy to miss on a first
submission — **attached to the version and submitted with the first build**. A purchase not
submitted alongside it leaves the map selling a thing the store has never heard of.

| Field | Value | Limit |
| --- | --- | --- |
| Type | Non-Consumable | |
| Reference name | `Full Game` | 64 |
| Product ID | `com.pigpen.app.fullgame` | |
| Price | $3.99 (USD tier; let the store set the others) | |
| Family Sharing | On (the listing carries the *Supports Family Sharing* badge) | |
| Display name | `The Full Game` | 30 |
| Description | `Every world and every day, yours for good.` | 45 |

The product ID and display name are the ones `Pigpen.storekit` and `AppStoreStorefront`
already agree on — App Store Connect has to say exactly the same or the sheet in the app
finds nothing to sell. The `.storekit` file's longer description is for the simulator only;
the store's 45-character limit is why the line above is shorter. The purchase's review
screenshot is the offer sheet itself — how to shoot it is in
[app-store-assets.md](app-store-assets.md).

## App Privacy

The questionnaire, agreeing with `PrivacyInfo.xcprivacy` and the policy — two data types,
nothing else, and no to tracking:

| Question | Answer |
| --- | --- |
| Do you collect data? | Yes |
| **Product Interaction** | Collected · purposes **Analytics** and **App Functionality** · **not** linked to the user · **not** used for tracking |
| **User ID** | Collected · purpose **Analytics** · **not** linked to the user · **not** used for tracking |

The user ID is the random number the counting mints on the phone; it names an install, never
a person. Purchases go through Apple and are not collected by the app, so they are not
declared.

## Age rating

Every questionnaire answer is **None** or **No** — no violence, no fear, no gambling, no
contests, no user content, no chat, no unrestricted web access, no ads. That comes out as
**4+**, and the one thing for sale changes none of it: the store badges "In-App Purchases"
on its own.

## Pricing and Availability

The app itself is **free**; the money is the purchase above. Availability: all territories —
nothing in the game is regional, and the daily is the same board everywhere by design.
