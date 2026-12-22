import Foundation

/// How long a player has kept at the daily puzzle, marked three times: at seven, thirty and a
/// hundred of them held on time, each of which hangs one more outfit in the dressing barn.
///
/// What is counted is every day held on time there has ever been — `DailyProgress.daysHeldOnTime`
/// — and not the run of them. A run is broken by one bad Tuesday, and a reward that can be taken
/// back by one is a reason to stop playing on Wednesday. So a day missed adds nothing and takes
/// nothing away.
///
/// Nothing here is written down anywhere. The count is read off the days themselves, so a player
/// who was keeping at it before there was anything to win finds it already won.
enum DailyMilestone: Int, CaseIterable, Sendable {
    case aWeek = 7
    case aMonth = 30
    case aHundred = 100

    /// How many days held on time it takes.
    var days: Int { rawValue }

    /// What it hangs in the barn.
    var outfit: PigOutfit {
        switch self {
        case .aWeek: .luckyClover
        case .aMonth: .bell
        case .aHundred: .wings
        }
    }

    /// The milestone a count of days has just gone over, and nothing for a count that has not
    /// moved, or has moved without reaching one.
    ///
    /// It asks about the step rather than the total, which is the whole of what keeps the news to
    /// once: a player who arrives already past two of them has not just gone over either, and a
    /// day played again leaves the count where it was.
    static func reached(goingFrom before: Int, to after: Int) -> DailyMilestone? {
        allCases.last { before < $0.days && $0.days <= after }
    }

    /// The line the held day's card carries on the day it happens. Two sentences rather than
    /// one, so that the counted half is counted by the catalog in every language.
    var news: String {
        [
            String(localized: "\(days) daily puzzles held."),
            String(localized: "New in the dressing barn: \(outfit.name).")
        ].joined(separator: " ")
    }
}
