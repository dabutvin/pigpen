import Foundation
import Observation

/// Where what a player did with each daily puzzle is kept: the stars, the quickest they
/// have ever finished it, whether they found the best pen the day had in it, the wall of
/// fencing that was standing when they submitted — so a day brought back up from the
/// archive can offer that wall back — and the board as it stood when a day was put away
/// mid-puzzle.
///
/// A protocol rather than `UserDefaults` outright, for the same reason the world's progress
/// is one: the archive in a preview or a screenshot run wants a month with something in it,
/// and nothing on the device to show for it afterwards.
protocol DailyRecordStore {
    /// Best stars by day, keyed the way `DailyDate.id` writes a day down.
    func loadStars() -> [String: Int]
    func save(stars: [String: Int])
    /// The quickest run on each day, in whole seconds. A slower one later does not replace
    /// it, the same way a worse pen does not take a star back off a signpost.
    func loadTimes() -> [String: Int]
    func save(times: [String: Int])
    /// The days that have given up the best pen they had in them.
    func loadBestPens() -> Set<String>
    func save(bestPens: Set<String>)
    /// The fencing that was down when the best pen of each day was submitted, keyed the
    /// same way, each wall written as `"row,column"` tiles. Kept so *Put it back* has
    /// something to offer on a day opened again after the board was put away.
    func loadSubmittedPens() -> [String: [String]]
    func save(submittedPens: [String: [String]])
    /// Boards put away mid-puzzle, keyed the same way: fencing, the session's best pen,
    /// and where the clock stood, so hitting back without releasing the animals still
    /// keeps the day as it was.
    func loadDrafts() -> [String: DailyDraft]
    func save(drafts: [String: DailyDraft])
    /// The days that were first held late — more than a day after they were the day's board,
    /// out of the archive — keyed the same way. They are complete, and gold on the calendar,
    /// but they are not part of a run of days: see `DailyProgress.streak(upTo:)`.
    ///
    /// Kept as the late ones rather than the ones held on time so that every day held before
    /// this was kept reads as on time, which is what the run always counted them as.
    func loadLateDays() -> Set<String>
    func save(lateDays: Set<String>)
    func erase()
}

/// What was on a day's board when it was put away without the animals being released —
/// or after they were, if the player went back out to widen the pen and left again.
///
/// Kept as coordinates rather than a live `PuzzleGame`, so a draft survives the screen
/// that built it and can be laid back down on a fresh board.
struct DailyDraft: Equatable, Codable, Sendable {
    /// Every tile that had fencing on it.
    var fences: [GridPoint]
    /// The fencing of the best pen closed this go, when there was one.
    var bestPen: [GridPoint]?
    /// How long the board had cost when it was put away, and nothing for a day that has
    /// never been timed.
    ///
    /// A span rather than the instant the clock started: a board is charged for the time
    /// spent on it, and a day left on Wednesday morning and opened again on Wednesday
    /// night has not been played for fourteen hours.
    var clockElapsed: TimeInterval?
    /// Whether that clock had stopped for good: it was stopped when the board was put
    /// away, on a day that had already given up the best pen it has in it. There is
    /// nothing left on the day to be timed for, so it comes back stopped rather than
    /// counting on. Optional, so a draft written before this was kept reads as running.
    var clockSettled: Bool?

    var fenceTiles: Set<GridPoint> { Set(fences) }
    var bestPenTiles: Set<GridPoint>? { bestPen.map(Set.init) }

    /// Whether there is anything on this draft worth opening the board back onto —
    /// fencing still in the ground, or a best pen of the go waiting to be put back.
    /// A clock alone is not progress; it travels with the fencing when there is some.
    var hasAnythingOnIt: Bool {
        !fences.isEmpty || bestPen != nil
    }
}

/// The real thing: what you did on Tuesday survives Wednesday.
struct StoredDailyRecords: DailyRecordStore {
    private static let starsKey = "pigpen.daily-stars"
    private static let timesKey = "pigpen.daily-times"
    private static let bestPensKey = "pigpen.daily-best-pens"
    private static let submittedPensKey = "pigpen.daily-submitted-pens"
    private static let draftsKey = "pigpen.daily-drafts"
    private static let lateDaysKey = "pigpen.daily-late-days"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadStars() -> [String: Int] {
        defaults.dictionary(forKey: Self.starsKey) as? [String: Int] ?? [:]
    }

    func save(stars: [String: Int]) {
        defaults.set(stars, forKey: Self.starsKey)
    }

    func loadTimes() -> [String: Int] {
        defaults.dictionary(forKey: Self.timesKey) as? [String: Int] ?? [:]
    }

    func save(times: [String: Int]) {
        defaults.set(times, forKey: Self.timesKey)
    }

    func loadBestPens() -> Set<String> {
        Set(defaults.stringArray(forKey: Self.bestPensKey) ?? [])
    }

    func save(bestPens: Set<String>) {
        defaults.set(Array(bestPens), forKey: Self.bestPensKey)
    }

    func loadSubmittedPens() -> [String: [String]] {
        defaults.dictionary(forKey: Self.submittedPensKey) as? [String: [String]] ?? [:]
    }

    func save(submittedPens: [String: [String]]) {
        defaults.set(submittedPens, forKey: Self.submittedPensKey)
    }

    func loadDrafts() -> [String: DailyDraft] {
        guard let data = defaults.data(forKey: Self.draftsKey) else { return [:] }
        return (try? JSONDecoder().decode([String: DailyDraft].self, from: data)) ?? [:]
    }

    func save(drafts: [String: DailyDraft]) {
        guard let data = try? JSONEncoder().encode(drafts) else { return }
        defaults.set(data, forKey: Self.draftsKey)
    }

    func loadLateDays() -> Set<String> {
        Set(defaults.stringArray(forKey: Self.lateDaysKey) ?? [])
    }

    func save(lateDays: Set<String>) {
        defaults.set(Array(lateDays), forKey: Self.lateDaysKey)
    }

    func erase() {
        defaults.removeObject(forKey: Self.lateDaysKey)
        defaults.removeObject(forKey: Self.starsKey)
        defaults.removeObject(forKey: Self.timesKey)
        defaults.removeObject(forKey: Self.bestPensKey)
        defaults.removeObject(forKey: Self.submittedPensKey)
        defaults.removeObject(forKey: Self.draftsKey)
    }
}

/// A book of days that forgets everything the moment it is put down.
final class RememberedDailyRecords: DailyRecordStore {
    private var stars: [String: Int]
    private var times: [String: Int]
    private var bestPens: Set<String>
    private var submittedPens: [String: [String]]
    private var drafts: [String: DailyDraft]
    private var lateDays: Set<String>

    init(
        stars: [String: Int] = [:],
        times: [String: Int] = [:],
        bestPens: Set<String> = [],
        submittedPens: [String: [String]] = [:],
        drafts: [String: DailyDraft] = [:],
        lateDays: Set<String> = []
    ) {
        self.stars = stars
        self.times = times
        self.bestPens = bestPens
        self.submittedPens = submittedPens
        self.drafts = drafts
        self.lateDays = lateDays
    }

    func loadStars() -> [String: Int] { stars }
    func save(stars: [String: Int]) { self.stars = stars }
    func loadTimes() -> [String: Int] { times }
    func save(times: [String: Int]) { self.times = times }
    func loadBestPens() -> Set<String> { bestPens }
    func save(bestPens: Set<String>) { self.bestPens = bestPens }
    func loadSubmittedPens() -> [String: [String]] { submittedPens }
    func save(submittedPens: [String: [String]]) { self.submittedPens = submittedPens }
    func loadDrafts() -> [String: DailyDraft] { drafts }
    func save(drafts: [String: DailyDraft]) { self.drafts = drafts }
    func loadLateDays() -> Set<String> { lateDays }
    func save(lateDays: Set<String>) { self.lateDays = lateDays }

    func erase() {
        lateDays = []
        stars = [:]
        times = [:]
        bestPens = []
        submittedPens = [:]
        drafts = [:]
    }
}

/// What the player has made of the daily puzzles: which days are complete, how well, how
/// quickly, and how many days in a row.
///
/// Nothing here unlocks a puzzle. A daily is opened by the calendar rather than by the day
/// before it, so a week missed is a week missed rather than a wall — the only thing a run
/// of completed days buys is the run itself. What the days held on time add up to is another
/// matter: run or no run, they hang outfits in the dressing barn. See `DailyMilestone`.
@MainActor
@Observable
final class DailyProgress {
    private(set) var starsByDay: [String: Int]
    private(set) var timesByDay: [String: Int]
    private(set) var bestPens: Set<String>
    /// The fencing submitted with the best pen of each day, keyed the way `DailyDate.id`
    /// writes a day down.
    private(set) var submittedPensByDay: [String: [String]]
    private(set) var draftsByDay: [String: DailyDraft]
    /// The days first held more than a day late, which a run of days does not count.
    private(set) var lateDays: Set<String>
    /// The milestone the last pen filed took the player over, and nothing when it took them
    /// over none — so a day played again, which adds no day, clears it. It is what the held
    /// day's card reads its news off, and it is not kept: news is only news once.
    @ObservationIgnored private(set) var milestoneJustReached: DailyMilestone?
    @ObservationIgnored private let store: any DailyRecordStore

    init(store: any DailyRecordStore = StoredDailyRecords()) {
        self.store = store
        self.starsByDay = store.loadStars()
        self.timesByDay = store.loadTimes()
        self.bestPens = store.loadBestPens()
        self.submittedPensByDay = store.loadSubmittedPens()
        self.draftsByDay = store.loadDrafts()
        self.lateDays = store.loadLateDays()
    }

    /// The best stars a day has ever given up, and 0 for one nobody has finished.
    func stars(on date: DailyDate) -> Int { starsByDay[date.id] ?? 0 }

    func isComplete(_ date: DailyDate) -> Bool { stars(on: date) > 0 }

    /// The quickest that day has ever been finished, in seconds.
    func bestTime(on date: DailyDate) -> Int? { timesByDay[date.id] }

    /// Whether the best pen that day had in it has been found, which is what turns its
    /// stars rainbow in the archive — the same thing it means on a signpost.
    func hasTheBestPen(on date: DailyDate) -> Bool { bestPens.contains(date.id) }

    /// The fencing that was down when the best pen of a day was submitted, and nothing
    /// for a day that has never been held. A day brought back up from the archive offers
    /// this wall through *Put it back*, the same way a rearrangement mid-session does.
    func submittedFences(on date: DailyDate) -> Set<GridPoint>? {
        guard let tiles = submittedPensByDay[date.id], !tiles.isEmpty else { return nil }
        let fences = Set(tiles.compactMap(GridPoint.init(stored:)))
        return fences.isEmpty ? nil : fences
    }

    /// Whether a day was put away with fencing, a remembered pen, or a clock already
    /// running on it — enough that opening it again should not start from bare mud.
    func hasDraft(on date: DailyDate) -> Bool {
        draftsByDay[date.id]?.hasAnythingOnIt == true
    }

    /// True when any day still has a board mid-puzzle on it.
    var hasDrafts: Bool { draftsByDay.values.contains(where: \.hasAnythingOnIt) }

    var completedCount: Int { starsByDay.values.filter { $0 > 0 }.count }

    func completedCount(in month: DailyMonth) -> Int {
        month.days.filter { isComplete($0) }.count
    }

    /// Whether a day is part of a run: held, and held while it was still the day's board or
    /// the morning after — not dug out of the archive a week later.
    func countsTowardTheRun(_ date: DailyDate) -> Bool {
        countsTowardTheRun(dayFiledAs: date.id)
    }

    private func countsTowardTheRun(dayFiledAs id: String) -> Bool {
        (starsByDay[id] ?? 0) > 0 && !lateDays.contains(id)
    }

    /// Every day that counts toward a run, whether or not there is a run it is part of: what
    /// the milestones are counted in. A day missed leaves it standing where it was, and one dug
    /// out of the archive late never joins it.
    var daysHeldOnTime: Int {
        starsByDay.keys.filter { countsTowardTheRun(dayFiledAs: $0) }.count
    }

    /// How many days in a row are complete, counting back from today. A day still to be
    /// played does not break the run — the run simply has not been added to yet — so a
    /// player who has not had their go this morning still sees yesterday's streak.
    ///
    /// Only days held on time count. A run of days is the promise of coming back each
    /// morning, and the archive used to let a player keep it without doing so: one player
    /// went from a run of one to a run of five in a single afternoon by filling in the four
    /// days behind today. A day held the morning after still counts, since a reminder read
    /// after midnight opens the board it was posted about.
    func streak(upTo today: DailyDate) -> Int {
        var day = countsTowardTheRun(today) ? today : today.dayBefore
        var run = 0
        // A run cannot be longer than the book it is counted out of.
        while countsTowardTheRun(day), run <= starsByDay.count {
            run += 1
            day = day.dayBefore
        }
        return run
    }

    /// Files what a day gave up. Stars, time and the rainbow are each kept at their best,
    /// so a slower or worse second attempt costs nothing — the same bargain the meadow's
    /// signposts offer. The fencing of the best pen is kept with them, so the wall can be
    /// put back when the day is opened again.
    ///
    /// - Parameter heldOn: The day the phone is standing on as the pen holds, which is what
    ///   says whether the day was held on time: see `streak(upTo:)`. Only a day's first hold
    ///   is judged, so going back to better a day held on time never takes it off the run.
    func record(
        _ verdict: PenVerdict,
        seconds: TimeInterval,
        fences: Set<GridPoint>,
        on date: DailyDate,
        heldOn: DailyDate = .today()
    ) {
        milestoneJustReached = nil
        guard verdict.stars > 0 else { return }

        let heldBefore = daysHeldOnTime
        defer {
            milestoneJustReached = DailyMilestone.reached(
                goingFrom: heldBefore,
                to: daysHeldOnTime
            )
        }

        if !isComplete(date), date.dayAfter < heldOn {
            lateDays.insert(date.id)
            store.save(lateDays: lateDays)
        }

        if verdict.stars > stars(on: date) {
            starsByDay[date.id] = verdict.stars
            store.save(stars: starsByDay)
        }

        let taken = max(0, Int(seconds.rounded()))
        if taken < (timesByDay[date.id] ?? Int.max) {
            timesByDay[date.id] = taken
            store.save(times: timesByDay)
        }

        if verdict.isAsGoodAsItGets, !bestPens.contains(date.id) {
            bestPens.insert(date.id)
            store.save(bestPens: bestPens)
        }

        if isWorthKeeping(fences, on: date) {
            submittedPensByDay[date.id] = fences.map(\.stored).sorted()
            store.save(submittedPens: submittedPensByDay)
        }
    }

    /// Whether a newly submitted wall beats the one on file: a better score, or the same
    /// score held with pieces to spare — matching what `PuzzleGame` keeps as its best.
    /// An empty wall is never kept; the first wall that arrives is kept outright.
    private func isWorthKeeping(_ fences: Set<GridPoint>, on date: DailyDate) -> Bool {
        guard !fences.isEmpty else { return false }
        guard let kept = submittedFences(on: date) else { return true }
        guard let level = DailyAlmanac.level(on: date),
              case .penned(let pen) = level.release(fences: fences),
              case .penned(let held) = level.release(fences: kept)
        else {
            // A wall that will not parse against today's map still replaces one that uses
            // more pieces, so a second attempt is never refused for want of a map.
            return fences.count < kept.count
        }

        let tally = level.tally(for: pen)
        let previous = level.tally(for: held)
        return tally.score == previous.score
            ? fences.count < kept.count
            : tally.score > previous.score
    }

    /// Puts a day's board away as it stands — fencing, the best pen of the go, and the
    /// clock — so hitting back without releasing the animals does not throw the work out.
    /// An empty field with a clock that never started is forgotten rather than kept.
    func saveDraft(from game: PuzzleGame, clock: Stopwatch?, on date: DailyDate) {
        // A clock stopped on a day that has given up its best pen has had its last word.
        // One stopped on a lesser pen is only waiting for *Go bigger*, so it picks back up.
        let isSettled = clock?.hasStarted == true && clock?.isRunning == false
            && hasTheBestPen(on: date)
        let draft = DailyDraft(
            fences: game.fences.sorted { ($0.row, $0.column) < ($1.row, $1.column) },
            bestPen: game.bestPen.map {
                $0.fences.sorted { ($0.row, $0.column) < ($1.row, $1.column) }
            },
            // Banked as a span on the way out. A running clock left as the instant it
            // started would go on counting in the player's pocket, and a stopped one would
            // come back with no way of ever starting again — which is only wanted once
            // the day has nothing left in it, and `clockSettled` says when that is.
            clockElapsed: clock?.hasStarted == true ? clock?.elapsed() : nil,
            clockSettled: isSettled ? true : nil
        )

        guard draft.hasAnythingOnIt else {
            clearDraft(on: date)
            return
        }

        draftsByDay[date.id] = draft
        store.save(drafts: draftsByDay)
    }

    /// The board a day should open on: the draft left behind, or a fresh field when there
    /// was nothing to pick back up.
    func game(for level: PuzzleLevel, on date: DailyDate) -> PuzzleGame {
        guard let draft = draftsByDay[date.id], draft.hasAnythingOnIt else {
            return PuzzleGame(level: level)
        }

        let best: PuzzleGame.Pen?
        if let tiles = draft.bestPenTiles,
           case .penned(let pen) = level.release(fences: tiles) {
            best = PuzzleGame.Pen(fences: tiles, tally: level.tally(for: pen))
        } else {
            best = nil
        }

        return PuzzleGame(level: level, fences: draft.fenceTiles, bestPen: best)
    }

    /// The clock a day should open with: one carrying the time the board had already cost
    /// when it was put away and running on from there, or a fresh clock when the day has
    /// never been timed. Picking a board back up is the same bargain *Go bigger* offers —
    /// the time already spent stands, and what happens next is charged.
    ///
    /// A day that has already given up its best pen, put away with its clock stopped,
    /// comes back on that stopped clock: there is nothing bigger to go after, so there is
    /// nothing left to charge for. *Start over* is what puts a fresh clock on it.
    func clock(on date: DailyDate) -> Stopwatch {
        guard let draft = draftsByDay[date.id], let spent = draft.clockElapsed else {
            return Stopwatch()
        }
        return draft.clockSettled == true ? .showing(spent) : .resuming(spent)
    }

    /// Forgets a day's unfinished board, leaving the stars and times alone.
    func clearDraft(on date: DailyDate) {
        guard draftsByDay.removeValue(forKey: date.id) != nil else { return }
        store.save(drafts: draftsByDay)
    }

    /// Reads the book again, for a screen that has been sitting behind a board while a day
    /// was being played.
    func reload() {
        starsByDay = store.loadStars()
        timesByDay = store.loadTimes()
        bestPens = store.loadBestPens()
        submittedPensByDay = store.loadSubmittedPens()
        draftsByDay = store.loadDrafts()
        lateDays = store.loadLateDays()
    }

    /// Forgets every day ever finished. Goes with the meadow's stars rather than on its own:
    /// a player asking for the game back as they found it means all of it.
    func eraseEverything() {
        starsByDay = [:]
        timesByDay = [:]
        bestPens = []
        submittedPensByDay = [:]
        draftsByDay = [:]
        lateDays = []
        milestoneJustReached = nil
        store.erase()
    }
}

extension DailyProgress {
    /// A fortnight's worth of days behind the player, so previews and the screenshots CI
    /// takes open on an archive with something on it: a run of finished days up to yesterday,
    /// one of them with the best pen the day had in it, and today still to be played.
    ///
    /// - Parameter includingToday: Hands the player today as well, with the best pen it had
    ///   in it. The archive wants today still open, so that the square everybody is going
    ///   to press is shown waiting; the card on the title screen wants the opposite, since
    ///   what there is to see there is the stars and the clock a finished day leaves behind.
    static func partWayThroughTheMonth(
        today: DailyDate,
        includingToday: Bool = false
    ) -> DailyProgress {
        var stars: [String: Int] = [:]
        var times: [String: Int] = [:]
        var bestPens: Set<String> = [today.dayBefore.id]

        var day = today.dayBefore
        for step in 0..<12 {
            stars[day.id] = [3, 2, 3, 1, 2, 3][step % 6]
            times[day.id] = 96 + step * 37
            day = day.dayBefore
        }

        if includingToday {
            stars[today.id] = 3
            times[today.id] = 187
            bestPens.insert(today.id)
        }

        return DailyProgress(
            store: RememberedDailyRecords(stars: stars, times: times, bestPens: bestPens)
        )
    }
}
