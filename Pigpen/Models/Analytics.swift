import CryptoKit
import Foundation
import Observation

/// One thing worth knowing about, on its way off the phone.
///
/// A name, a handful of words about it, and at most one number — which is as much as any
/// question about how the game is played needs answering. Nothing here is about a person:
/// the fields are level ids, star counts and seconds on a clock, and there is no room in
/// the shape for anything else.
struct AnalyticsSignal: Equatable, Sendable {
    /// What happened, in the dotted form the dashboards group by: `Level.held`, `Daily.opened`.
    let name: String
    /// The circumstances, as plain strings. Small on purpose — a signal carrying half the
    /// board is a signal nobody can ask a question of.
    let parameters: [String: String]
    /// The one number the signal is about, if it is about a number: the score a pen was
    /// worth, the seconds a daily took. Charted directly, so it is worth choosing.
    let value: Double?

    init(_ name: String, _ parameters: [String: String] = [:], value: Double? = nil) {
        self.name = name
        self.parameters = parameters
        self.value = value
    }
}

/// Who a batch of signals is from — which is to say, not who at all.
///
/// The install is a random number minted on the device the first time the game is opened
/// and hashed before it ever leaves; the session is minted fresh every launch. Together
/// they say *these signals came from one phone, in one sitting*, and nothing else. No
/// advertising identifier, no vendor identifier, no account, nothing Apple asks a
/// tracking permission for.
struct AnalyticsIdentity: Equatable, Sendable {
    /// The hashed install. Hashed again and salted at the far end.
    let install: String
    /// This launch. Gone when the app is.
    let session: String
}

/// Where signals go once the game has finished with them.
///
/// A protocol rather than the uploader outright, for the same reason the buzzing goes
/// through one: the tests can watch what the game asks to send without anything leaving
/// the machine they run on.
@MainActor
protocol AnalyticsSink {
    /// Takes a batch and is done with it. Nothing waits on this — a game is not held up
    /// by a dashboard, and a batch that never arrives is a batch nobody misses.
    func send(_ signals: [AnalyticsSignal], from identity: AnalyticsIdentity)
}

/// A sink that sends nothing. What the game runs on when no dashboard is configured, and
/// on the runs that take the screenshots — a photograph of the board is not a player.
struct SilentAnalytics: AnalyticsSink {
    func send(_ signals: [AnalyticsSignal], from identity: AnalyticsIdentity) {}
}

/// A sink that sends nothing and keeps a list of what it was handed.
@MainActor
final class RecordedAnalytics: AnalyticsSink {
    private(set) var batches: [[AnalyticsSignal]] = []
    private(set) var identities: [AnalyticsIdentity] = []

    /// Every signal handed over, in order, with the batching flattened out — which is
    /// what most questions about what the game sent are actually asking.
    var sent: [AnalyticsSignal] { batches.flatMap { $0 } }

    func send(_ signals: [AnalyticsSignal], from identity: AnalyticsIdentity) {
        batches.append(signals)
        identities.append(identity)
    }
}

/// Where the player's answer to *may we count this* is kept, along with the random number
/// that stands in for the install.
protocol AnalyticsStore {
    func loadIsOn() -> Bool
    func save(isOn: Bool)
    /// The install's own number, or nothing at all on a phone that has never minted one.
    func loadInstall() -> String?
    func save(install: String)
    /// Throws the install's number away, so the player is somebody nobody has counted
    /// before. Wired to the same button that throws the stars away, since a player asking
    /// for the game back as they found it means all of it.
    ///
    /// The switch is deliberately left alone. It is a setting, not game data — the same
    /// way the buzzing is — and a clear-everything that quietly turned counting back on
    /// for somebody who had turned it off would be the worst thing in this file.
    func eraseInstall()
}

/// The real thing: the switch and the number survive the app being closed.
struct StoredAnalytics: AnalyticsStore {
    private static let key = "pigpen.analytics-on"
    private static let installKey = "pigpen.analytics-install"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadIsOn() -> Bool {
        // Nothing written means on, the same way the buzzing is on as the game comes.
        // What is counted is anonymous and the switch is one screen away, so the game
        // ships counting rather than shipping deaf and asking.
        defaults.object(forKey: Self.key) as? Bool ?? true
    }

    func save(isOn: Bool) {
        defaults.set(isOn, forKey: Self.key)
    }

    func loadInstall() -> String? {
        defaults.string(forKey: Self.installKey)
    }

    func save(install: String) {
        defaults.set(install, forKey: Self.installKey)
    }

    func eraseInstall() {
        defaults.removeObject(forKey: Self.installKey)
    }
}

/// A switch and a number that forget the moment they are put down.
final class RememberedAnalytics: AnalyticsStore {
    private var isOn: Bool
    private var install: String?

    init(isOn: Bool = true, install: String? = nil) {
        self.isOn = isOn
        self.install = install
    }

    func loadIsOn() -> Bool { isOn }

    func save(isOn: Bool) { self.isOn = isOn }

    func loadInstall() -> String? { install }

    func save(install: String) { self.install = install }

    func eraseInstall() { install = nil }
}

/// Everything the game counts, and the one switch that stops it.
///
/// The whole game goes through `Analytics.record` rather than reaching for an uploader
/// where it stands, so that the switch in settings is the only place the question is ever
/// asked — and with it off, nothing is recorded, nothing is held and nothing is sent. Not
/// queued for later, not written down quietly: the signal is dropped at the door.
///
/// Signals are gathered into batches rather than going one at a time, because a puzzle
/// game is played in bursts on a phone that is often on a train. A batch goes when it
/// fills up or when the player puts the game down, whichever comes first, and whatever is
/// still in hand when the app is killed outright is simply lost. That is the trade the
/// low overhead buys: no background task, no disk queue, no retry ladder — a dropped
/// batch costs a few rows on a chart and nothing at all to the player.
@MainActor
@Observable
final class Analytics {
    /// The one the game counts through, and the one the settings toggle holds.
    static let shared = Analytics()

    /// How many signals gather before a batch goes on its own. Small enough that a player
    /// who plays one level and leaves is counted, large enough that a busy screen is one
    /// request rather than twenty.
    static let batchSize = 20

    /// Whether the game is allowed to count. Written the moment it changes, since a player
    /// who turns it off and puts the game down means it.
    ///
    /// Turning it off says so on the way out — that one last signal is sent before the
    /// gate shuts, because a dashboard that cannot tell *switched off* from *stopped
    /// playing* will read every opt-out as a player lost.
    var isOn: Bool {
        didSet {
            guard isOn != oldValue else { return }
            store.save(isOn: isOn)
            if isOn {
                record(.analyticsSwitched(on: true))
            } else {
                pending.append(.analyticsSwitched(on: false))
                flush()
            }
        }
    }

    /// Whether this launch is the first the game has ever been counted on. What tells a run
    /// of sessions apart from a run of installs, and the denominator under every funnel
    /// below it.
    @ObservationIgnored private(set) var isFirstRun: Bool

    @ObservationIgnored private let store: any AnalyticsStore
    @ObservationIgnored private let sink: any AnalyticsSink
    /// This launch. A sitting rather than a person: minted here and never written down.
    @ObservationIgnored private let session = UUID().uuidString
    /// Signals gathered since the last batch went.
    @ObservationIgnored private(set) var pending: [AnalyticsSignal] = []
    /// The hashed install, worked out once and kept, since hashing it on every signal is
    /// work for nothing.
    @ObservationIgnored private var install: String?

    /// What this build counts through: the uploader when there is a dashboard to send to,
    /// and silence when there is not.
    static func defaultSink() -> any AnalyticsSink {
        if let sink = TelemetryDeckSink.configured() { return sink }
        return SilentAnalytics()
    }

    init(
        store: any AnalyticsStore = StoredAnalytics(),
        sink: any AnalyticsSink = Analytics.defaultSink()
    ) {
        self.store = store
        self.sink = sink
        self.isFirstRun = store.loadInstall() == nil
        self.isOn = store.loadIsOn()
        // Minted at launch rather than at the first batch, so that a session killed before
        // it could send anything is still not counted as a fresh install the next morning.
        if isOn { _ = installID() }
    }

    /// Counts one thing, if counting is allowed. Everything the game counts comes through
    /// here, and with the switch off nothing beyond it is even built.
    func record(_ signal: AnalyticsSignal) {
        guard isOn else { return }
        pending.append(signal)
        if pending.count >= Self.batchSize {
            flush()
        }
    }

    /// Hands whatever has gathered to the sink. Called when a batch fills up and when the
    /// player puts the game down, and safe to call on an empty hand.
    func flush() {
        guard !pending.isEmpty else { return }
        let batch = pending
        pending = []
        sink.send(batch, from: AnalyticsIdentity(install: installID(), session: session))
    }

    /// Throws the install's number away, for the player who wants the game back as they
    /// found it. Anything still in hand goes with it rather than being sent under a number
    /// that no longer exists.
    ///
    /// The switch survives, on purpose: a player who turned counting off and then cleared
    /// their stars has not asked to be counted again.
    func eraseEverything() {
        pending = []
        install = nil
        store.eraseInstall()
        isFirstRun = true
    }

    /// The number that stands in for this install, minted on first use and hashed before
    /// it goes anywhere. Random rather than anything the phone already knows about itself,
    /// so there is nothing on the far end to join it up to.
    private func installID() -> String {
        if let install { return install }
        let raw = store.loadInstall() ?? {
            let minted = UUID().uuidString
            store.save(install: minted)
            return minted
        }()
        let hashed = Self.hashed(raw)
        install = hashed
        return hashed
    }

    static func hashed(_ raw: String) -> String {
        let digest = SHA256.hash(data: Data((raw + "pigpen").utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    static func record(_ signal: AnalyticsSignal) { shared.record(signal) }

    static func flush() { shared.flush() }
}

// MARK: - What the game counts

/// Every signal the game sends, written out in one place.
///
/// One file rather than a name typed out wherever it is sent from, so that the list of
/// what this game knows about its players can be read end to end — by whoever is reading
/// the dashboards, and by whoever is filling in the App Store's privacy questionnaire.
///
/// The rule every one of these keeps: nothing that identifies a player, nothing they typed,
/// nothing about the phone beyond what the platform attaches anyway. Level ids, star
/// counts, seconds on a clock.
extension AnalyticsSignal {
    // MARK: Opening the game

    /// A launch. The count of these against the count of installs is the first thing worth
    /// knowing: whether anybody comes back.
    static func sessionStarted(isFirstRun: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Session.started", ["firstRun": String(isFirstRun)])
    }

    // MARK: The walkthrough

    static let tutorialOpened = AnalyticsSignal("Tutorial.opened")

    /// The walkthrough seen through to the end.
    static let tutorialFinished = AnalyticsSignal("Tutorial.finished")

    /// Backed out of part-way. `lesson` is how far they got, which is where the
    /// walkthrough is losing people.
    static func tutorialLeftEarly(lesson: Int, of total: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "Tutorial.leftEarly",
            ["lesson": String(lesson), "of": String(total)],
            value: Double(lesson)
        )
    }

    // MARK: A level, start to finish

    /// A board opened. Against `Level.held` below, this is the drop-off: which puzzle is
    /// the one players open and never beat.
    static func levelOpened(_ level: PuzzleLevel, world: String, stop: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "Level.opened",
            ["level": level.id, "world": world, "stop": String(stop)],
            value: Double(stop)
        )
    }

    /// A level past the meadow handed to a player who has not paid, by the free game's ration
    /// of one a day. Counted on the tap that takes it, so the run of these for one player is
    /// how many days the free game held them — and against `Store.offerShown` from the trail,
    /// how many of those days ended at the wall rather than at a board.
    static func levelReleased(_ level: PuzzleLevel, world: String, stop: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "Level.released",
            ["level": level.id, "world": world, "stop": String(stop)],
            value: Double(stop)
        )
    }

    /// A pen that held. The score is the number worth charting: how close players get to
    /// the best pen a map has in it says more about a level than its star count does.
    static func levelHeld(
        _ level: PuzzleLevel,
        verdict: PenVerdict,
        score: Int,
        pieces: Int,
        attempts: Int,
        seconds: TimeInterval?
    ) -> AnalyticsSignal {
        var parameters = [
            "level": level.id,
            "stars": String(verdict.stars),
            "score": String(score),
            "maximumScore": String(level.maximumScore),
            "bestPen": String(verdict.isAsGoodAsItGets),
            "pieces": String(pieces),
            "budget": String(level.fenceBudget),
            "attempts": String(attempts)
        ]
        if let seconds {
            parameters["seconds"] = String(Int(seconds.rounded()))
        }
        return AnalyticsSignal("Level.held", parameters, value: Double(score))
    }

    /// The gate opened on a pen with a gap in it. How many of these a level takes before
    /// it gives is the closest thing the game has to a difficulty reading.
    static func levelEscaped(_ level: PuzzleLevel, attempt: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "Level.escaped",
            ["level": level.id, "attempt": String(attempt)],
            value: Double(attempt)
        )
    }

    /// Nothing got out and the board still said no — a boss rule broken. Which rule is the
    /// point: a briefing nobody understands shows up here as one refusal over and over.
    static func levelRefused(
        _ level: PuzzleLevel,
        refusal: Refusal,
        attempt: Int
    ) -> AnalyticsSignal {
        AnalyticsSignal(
            "Level.refused",
            ["level": level.id, "refusal": refusal.reason, "attempt": String(attempt)],
            value: Double(attempt)
        )
    }

    /// Walked away from a board without ever holding it, and how many goes they had first.
    /// A high count here is a player who tried; a zero is a level whose look put them off.
    static func levelLeftUnheld(_ level: PuzzleLevel, attempts: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "Level.leftUnheld",
            ["level": level.id, "attempts": String(attempts)],
            value: Double(attempts)
        )
    }

    /// A player stopped at the top of a world by a toll they cannot pay: every pen below the
    /// boss held, and not the stars to open it. The other end of the same funnel `World.held`
    /// closes — how many players get all the way up a trail and are turned back at the gate,
    /// and by how much — which is the one number that says whether a toll is set right.
    static func tollShort(_ world: String, stars: Int, of toll: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "World.tollShort",
            ["world": world, "stars": String(stars), "of": String(toll)],
            value: Double(max(toll - stars, 0))
        )
    }

    /// Every pen in a world held. The end of the funnel, and the rarest signal the game has.
    static func worldHeld(_ world: String, stars: Int, of total: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "World.held",
            ["world": world, "stars": String(stars), "of": String(total)],
            value: Double(stars)
        )
    }

    /// The landmark at the foot of a trail tapped open — the barn, the cairn, the clocktower.
    /// Nothing signposts it and nothing in the game asks for it, so counted against
    /// `Level.opened` this is the one question worth asking about it: whether anybody ever
    /// finds out it is a button at all.
    static func recordOpened(_ world: String, solved: Int, of total: Int) -> AnalyticsSignal {
        AnalyticsSignal(
            "Record.opened",
            ["world": world, "solved": String(solved), "of": String(total)],
            value: Double(solved)
        )
    }

    // MARK: The book of days

    /// A day's board opened. Whether it was today or one out of the archive is the
    /// difference between a habit and a browse — and which day it was, so a chart can tell
    /// this morning's board from last Tuesday's without trusting the flag alone.
    static func dailyOpened(_ date: DailyDate, isToday: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Daily.opened", ["today": String(isToday), "date": date.id])
    }

    /// A day held, and the run of days behind it. The streak is what says whether the
    /// dailies are bringing anybody back. The day held and whether it was today's go with it,
    /// since a board out of the archive held at lunch is a different thing from the morning's.
    static func dailyHeld(
        _ date: DailyDate,
        isToday: Bool,
        stars: Int,
        score: Int,
        seconds: TimeInterval,
        streak: Int
    ) -> AnalyticsSignal {
        AnalyticsSignal(
            "Daily.held",
            [
                "date": date.id,
                "today": String(isToday),
                "stars": String(stars),
                "score": String(score),
                "seconds": String(Int(seconds.rounded())),
                "streak": String(streak)
            ],
            value: Double(streak)
        )
    }

    /// Where a player went from a held day's card, on one of the ways onward it offers: on to
    /// the trail, or back to yesterday's board. Whether a daily turns into a longer sitting is
    /// the question those buttons were put there to answer.
    static func dailyOnward(to destination: String) -> AnalyticsSignal {
        AnalyticsSignal("Daily.onward", ["to": destination])
    }

    static let dailyArchiveOpened = AnalyticsSignal("Daily.archiveOpened")

    /// A held day's postcard held up — the card with the board on it in emoji that a day is
    /// shared from. The top of the sharing funnel: how many players so much as look.
    static let dailyPostcardOpened = AnalyticsSignal("Daily.postcardOpened")

    /// The postcard handed to the phone's share sheet, and whether the fencing went on it.
    /// Where it went from there is the sheet's business and nothing comes back to say; what
    /// does come back is whether players pass the day on or hand over the answer to it.
    static func dailyShared(fencing: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Daily.shared", ["fencing": String(fencing)])
    }

    /// A day's own address followed into the game, and its board opened. The other end of
    /// `Daily.shared`: whether the postcards bring anybody in, which is the one number that
    /// says whether sharing is worth the button.
    static let dayLinkFollowed = AnalyticsSignal("Daily.linkFollowed")

    // MARK: The morning reminder

    /// The game's own offer of a reminder, put up once to somebody with something to be
    /// reminded about: a run of days to lose, or a free level a day off. The denominator
    /// under everything below it — and which of the two it was made over, since the same
    /// sheet is put up to two kinds of player and the charts want to know which of them says
    /// yes.
    static func reminderOffered(about offer: ReminderOffer) -> AnalyticsSignal {
        AnalyticsSignal("Reminder.offered", ["about": offer.counted])
    }

    /// What the offer got back, and which offer it was.
    ///
    /// `allowed` is the phone's answer rather than the player's, and it is the whole reason
    /// this is one signal with two fields instead of two signals. A game gets one go at the
    /// system prompt, and the question worth answering is not *how many said yes* but *how
    /// many said yes and were let through* — the two coming apart is the failure this sheet
    /// exists to prevent, and nothing else on the phone will report it.
    ///
    /// A *Not now* says so in `answer` rather than leaving `allowed` out, which a chart could
    /// not tell apart from a signal that lost a field; the phone is never asked on a *Not now*,
    /// so `allowed` reads `notAsked`.
    static func reminderAnswered(
        about kind: ReminderKind,
        taken: Bool,
        allowed: Bool? = nil
    ) -> AnalyticsSignal {
        AnalyticsSignal(
            "Reminder.answered",
            [
                "about": kind.rawValue,
                "answer": taken ? "yes" : "notNow",
                "taken": String(taken),
                "allowed": allowed.map { String($0) } ?? "notAsked"
            ],
            value: taken ? 1 : 0
        )
    }

    /// The switch behind the gear, moved after the fact — which is a different question from
    /// the offer, and the one that says whether a reminder somebody accepted is one they
    /// went on wanting.
    static func reminderSwitched(on: Bool, allowed: Bool? = nil) -> AnalyticsSignal {
        var parameters = ["on": String(on)]
        if let allowed {
            parameters["allowed"] = String(allowed)
        }
        return AnalyticsSignal("Reminder.switched", parameters, value: on ? 1 : 0)
    }

    /// A reminder tapped, what it was about, and the board or trail it opened. Everything
    /// above counts who agreed to be reminded; this is the only signal that counts who came
    /// back because they were, which is the only question an interruption has to answer for
    /// itself.
    static func reminderFollowed(about kind: ReminderKind) -> AnalyticsSignal {
        AnalyticsSignal("Reminder.followed", ["about": kind.rawValue])
    }

    /// The reminder that the next free level is ready, tapped, and the trail it opened. Kept
    /// beside `Reminder.followed` with `about` set to `level`, which counts the same tap, so the
    /// charts drawn off this name before that one carried it do not stop short.
    static let levelReminderFollowed = AnalyticsSignal("Reminder.levelFollowed")

    /// The hour moved off the one the game picked. Charted as the hour alone, since what is
    /// worth knowing is whether nine in the morning was the right guess — and the hour a
    /// stranger wants their puzzle at says nothing about who they are.
    static func reminderHourChanged(to time: ReminderTime) -> AnalyticsSignal {
        AnalyticsSignal(
            "Reminder.hourChanged",
            ["hour": String(time.hour)],
            value: Double(time.hour)
        )
    }

    // MARK: The films

    /// A cut scene, watched through or tapped past. Which of the two is the whole question:
    /// a film everybody skips is a film that should be shorter.
    static func filmPlayed(_ name: String, watched: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Film.played", ["film": name, "watched": String(watched)])
    }

    /// The projection room opened from behind the gear: every film in the game, end to end.
    /// Counted on the way in and nowhere else — what a player does once they are in there is
    /// leafing rather than watching, and would say nothing about whether a film is worth its
    /// length.
    static let reelOpened = AnalyticsSignal("Film.reelOpened")

    // MARK: Settings

    static let settingsOpened = AnalyticsSignal("Settings.opened")

    /// The button that hands everything back. Rare, and worth knowing when it is not.
    static let dataCleared = AnalyticsSignal("Settings.dataCleared")

    static func hapticsSwitched(on: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Settings.hapticsSwitched", ["on": String(on)])
    }

    /// The other switch on the same card. Counted apart from the buzzing because it is
    /// asked for apart from it: how many players turn the noise off says whether the
    /// noises are worth having, and the phone's own silent switch is not counted at all.
    static func soundsSwitched(on: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Settings.soundsSwitched", ["on": String(on)])
    }

    /// The tune's switch, counted apart from the noises for the same reason: a waltz most
    /// players turn off is a waltz worth replacing.
    static func musicSwitched(on: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Settings.musicSwitched", ["on": String(on)])
    }

    static func analyticsSwitched(on: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Settings.analyticsSwitched", ["on": String(on)])
    }

    /// A player leaving the game for one of the two pages every app has to keep: the support
    /// page, or the privacy policy. Which of the two is the whole of it — a support page
    /// opened often is a game asking a question it should be answering itself.
    static func pageOpened(_ page: String) -> AnalyticsSignal {
        AnalyticsSignal("Settings.pageOpened", ["page": page])
    }

    // MARK: The dressing barn

    /// The barn at the end of the meadow's lane opened, and which door it was opened through:
    /// the lane itself giving way, or the card in settings. The two say different things — one
    /// is how many players ever find the lane at all, the other is whether anybody goes back.
    static func dressingBarnOpened(from door: String) -> AnalyticsSignal {
        AnalyticsSignal("Dressing.opened", ["from": door])
    }

    /// A peg taken off the wall. The name of an outfit and nothing else — which hat is worth
    /// having is the only question this corner of the game has.
    static func outfitWorn(_ outfit: String) -> AnalyticsSignal {
        AnalyticsSignal("Dressing.outfitWorn", ["outfit": outfit])
    }

    // MARK: The woodland barn

    /// The barn beside the thicket's fairy ring opened, and through which door — the lane off
    /// the trail, or the card in settings. Counted apart from the dressing barn's, since the
    /// question it answers is a different one: whether the second door on the second world is
    /// found at all, by the players who get that far.
    static func woodlandBarnOpened(from door: String) -> AnalyticsSignal {
        AnalyticsSignal("Woodland.opened", ["from": door])
    }

    /// A companion taken off its perch to ride along, by name — or `nobody`, for a pig sent
    /// back out on her own. Which creature is worth the company is the only question this
    /// corner of the game has.
    static func companionKept(_ companion: String) -> AnalyticsSignal {
        AnalyticsSignal("Woodland.companionKept", ["companion": companion])
    }

    // MARK: The full game

    /// The offer of the full game put in front of somebody. `from` is where it was raised —
    /// the map, a trail, the archive, or the settings sheet — which is the whole point of
    /// counting it: which wall a player actually hits is what says where the free game runs
    /// out for them.
    static func offerShown(from source: String) -> AnalyticsSignal {
        AnalyticsSignal("Store.offerShown", ["from": source])
    }

    /// How a purchase went, and where the offer it was bought from was raised. `outcome` is
    /// one of the endings `PurchaseOutcome` names — bought, backed out of, waiting on an
    /// approval, or gone wrong — and the funnel from `offerShown` to a purchase that unlocked
    /// is the one number that says whether the wall is priced right. `from` is the same word
    /// `offerShown` carries, so each unlock is tied to the wall that sold it.
    static func purchaseFinished(outcome: String, from source: String) -> AnalyticsSignal {
        AnalyticsSignal(
            "Store.purchase",
            ["outcome": outcome, "from": source],
            value: outcome == "unlocked" ? 1 : 0
        )
    }

    /// A restore, and whether it found anything. A restore that finds nothing is a player who
    /// pressed it expecting to have bought the game and had not — worth telling apart from one
    /// who came back to a new phone and got their purchase back.
    static func restoreFinished(restored: Bool) -> AnalyticsSignal {
        AnalyticsSignal("Store.restore", ["restored": String(restored)], value: restored ? 1 : 0)
    }

    // MARK: Being rated

    /// Apple's own rating prompt asked for, and the high point it was asked for on. Whether
    /// the player saw anything is Apple's to decide and nothing on the phone will say — so
    /// this counts the asking, which is the only half the game knows.
    ///
    /// The moment is the whole point of counting it. The game may ask three times a year at
    /// the outside, so which of the three high points is doing the asking says where players
    /// actually arrive at one — and a moment that never appears here is a bar set too high.
    static func ratingAsked(at moment: RatingMoment) -> AnalyticsSignal {
        AnalyticsSignal("Rating.asked", ["moment": moment.rawValue])
    }

    /// The listing opened from behind the gear. A different question from the prompt above:
    /// that one is the game asking, and this is a player who went looking for the box to type
    /// in — which is the only door that always opens, however spent the prompt's allowance is.
    static let ratingPageOpened = AnalyticsSignal("Rating.pageOpened")
}

extension Refusal {
    /// The name a refusal goes under on a chart. The animal it is about is left off: which
    /// rule was broken is the useful half, and the animal is a property of the level, which
    /// travels beside it anyway.
    var reason: String {
        switch self {
        case .together: "together"
        case .apart: "apart"
        case .uneven: "uneven"
        case .split: "split"
        case .shutIn: "shutIn"
        case .beside: "beside"
        case .tooClose: "tooClose"
        case .landlocked: "landlocked"
        case .parched: "parched"
        case .spotted: "spotted"
        }
    }
}
