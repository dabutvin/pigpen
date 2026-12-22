import SwiftUI

/// One day's board: the puzzle the almanac keeps for that date, with a clock over it and
/// the day's record kept when the pen holds.
///
/// The only screen that knows a daily puzzle is a puzzle at all — everything below it is
/// the same board the meadow is played on, which is the point. A daily is not a different
/// game, it is the same game with a date on it.
///
/// Hitting back without releasing the animals still keeps the fencing: the board is filed
/// away as a draft on the way out, and laid back down the next time the day is opened.
@MainActor
struct DailyPuzzleView: View {
    let date: DailyDate
    let progress: DailyProgress
    /// The clock the board opens with when nothing has been timed on this day yet. A
    /// draft with a clock already under way takes its own; a screenshot hands one in
    /// already stopped, which cannot photograph something that is still moving.
    var clock = Stopwatch()
    /// Where the held day's card sends a player on to — the trail they are on — handed in by
    /// the title screen, which is the screen that knows where Play goes. Nothing from the
    /// archive, where a held day goes back to the calendar it came from.
    var onward: WayOnward? = nil
    /// The second way on from the held day's card: yesterday's board, when there is one to
    /// play.
    var yesterday: WayOnward? = nil

    var body: some View {
        if let level = DailyAlmanac.level(on: date) {
            // Done, not Continue: a day is finished when the pen holds, and there is no
            // trail behind it waiting for the next signpost — only the title screen.
            PuzzleView(
                game: game(for: level),
                clock: progress.hasDraft(on: date) ? progress.clock(on: date) : clock,
                wayOutTitle: String(localized: "Done"),
                wayOutImage: "checkmark.seal.fill",
                onward: onward,
                aside: yesterday,
                onPenned: { verdict, seconds, fences in
                    progress.record(verdict, seconds: seconds, fences: fences, on: date)
                    // Counted as a day rather than as a level: a daily's board is generated,
                    // so its id would be a different word on the charts every morning and
                    // mean nothing. What is worth knowing about a daily is the run of days
                    // behind it, which is the one number that says whether the book of days
                    // is bringing anybody back.
                    Analytics.record(
                        .dailyHeld(
                            date,
                            isToday: date == DailyDate.today(),
                            stars: verdict.stars,
                            score: score(of: fences, on: level),
                            seconds: seconds,
                            streak: progress.streak(upTo: date)
                        )
                    )
                    if let milestone = progress.milestoneJustReached {
                        Analytics.record(
                            .outfitEarned(milestone.outfit.rawValue, days: milestone.days)
                        )
                    }
                },
                onLeave: { game, clock in
                    progress.saveDraft(from: game, clock: clock, on: date)
                },
                postcard: { fences, seconds in
                    DailyPostcard(
                        date: date,
                        level: level,
                        fences: fences,
                        seconds: seconds,
                        // Written after the day is recorded, so the run counts this one.
                        // Only today's card carries it: a run counted back from a day dug
                        // out of the archive is not a run anybody is on.
                        streak: date == DailyDate.today() ? progress.streak(upTo: date) : 0
                    )
                },
                // Asked for once the day is recorded, which is what decides whether there is
                // any. The same day held again has none.
                news: { progress.milestoneJustReached?.news }
            )
        } else {
            NoPuzzleView(date: date)
        }
    }

    /// What a wall that held was worth, worked out again from the fencing because the
    /// screen below hands over the wall rather than the tally. One release of one small
    /// board, once per day held, which is a price worth paying to keep `onPenned` saying
    /// what it says.
    private func score(of fences: Set<GridPoint>, on level: PuzzleLevel) -> Int {
        guard case .penned(let pen) = level.release(fences: fences) else { return 0 }
        return level.tally(for: pen).score
    }

    /// The board the day opens on: whatever fencing was left standing when it was last put
    /// away — which on a day already held is the submitted wall itself — and behind that
    /// the wall submitted for the day's best pen, kept so *Restore* has something to offer
    /// the moment the field stands anywhere else.
    private func game(for level: PuzzleLevel) -> PuzzleGame {
        let game = progress.game(for: level, on: date)
        if let fences = progress.submittedFences(on: date) {
            game.rememberSubmittedPen(fences)
        }
        return game
    }
}

/// What a day the almanac has nothing for looks like. The book runs out at the end of the
/// last year it was written for, so a player who has kept the game that long is told where
/// they have got to rather than handed an empty field.
struct NoPuzzleView: View {
    @Environment(\.dismiss) private var dismiss

    let date: DailyDate

    var body: some View {
        ZStack {
            MeadowBackdrop()
                .ignoresSafeArea()

            VStack(spacing: 12) {
                Image(systemName: "calendar.badge.exclamationmark")
                    .font(.system(size: 34, weight: .black))
                    .foregroundStyle(GamePalette.rail)

                Text("No puzzle for \(date.fullTitle)")
                    .font(.title3.weight(.black))
                    .foregroundStyle(GamePalette.post)
                    .multilineTextAlignment(.center)

                Text(
                    """
                    The almanac this game shipped with does not go that far. \
                    The meadow is still there, and every day the book does have is in the archive.
                    """
                )
                .font(.footnote.weight(.medium))
                .foregroundStyle(GamePalette.post.opacity(0.78))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                Button { dismiss() } label: {
                    Label("Back", systemImage: "chevron.left")
                }
                .buttonStyle(.borderedProminent)
                .tint(GamePalette.rail)
                .padding(.top, 4)
            }
            .padding(18)
            .background(GamePalette.cream.opacity(0.96), in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(GamePalette.post.opacity(0.2), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.22), radius: 8, y: 5)
            .padding(28)
        }
        .navigationTitle(date.title)
        .navigationBarTitleDisplayMode(.inline)
        .fieldNavigationBar()
        .staysInDaylight()
    }
}

#Preview("No puzzle") {
    NavigationStack {
        NoPuzzleView(date: DailyDate(year: 2099, month: 1, day: 1))
    }
}
