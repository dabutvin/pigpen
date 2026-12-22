import SwiftUI
import UIKit

/// One puzzle, end to end: build a pen out of a fixed number of fence pieces, open the
/// gate, and find out whether it holds.
@MainActor
struct PuzzleView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Whether the screen is a tablet's or a phone's — which is a question of width rather
    /// than of device, since a tablet in a narrow split is a phone for the duration.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// Told what a pen was worth — its stars, whether it was the best pen the map has in
    /// it, how long it took, and the fencing that held it — every time one holds.
    ///
    /// Nothing is listening when a level is played on its own — the previews and the
    /// screenshot runs open one straight — and that is also how the screen knows whether
    /// there is somewhere behind it to offer a way back to. A daily keeps the fencing so
    /// a day opened again can offer *Put it back*.
    private let onPenned: ((PenVerdict, TimeInterval, Set<GridPoint>) -> Void)?
    /// Told the board as it stands when the screen goes away, so a daily can keep the
    /// fencing even if the animals were never released. Meadow levels leave this unset —
    /// a trail stop starts from bare mud every time.
    private let onLeave: ((PuzzleGame, Stopwatch?) -> Void)?
    /// Writes the postcard a held pen is shared from — the day's board as it opened, with
    /// the stars, the score, the clock and the run of days over it — given the wall that
    /// held and how long it took. Only a daily hands one in: a day is the same board for
    /// everybody, which is what makes it worth sending, and a trail stop is nobody else's
    /// morning.
    private let postcard: ((Set<GridPoint>, TimeInterval?) -> DailyPostcard?)?
    /// A line the held card has to say under its verdict, asked for every time a pen holds and
    /// answered with nothing nearly every time: a day that hung a new outfit in the barn. Only
    /// a daily hands one in.
    private let news: (() -> String?)?
    /// What that way back is called, and the glyph it wears. The meadow's is Continue with
    /// a signpost, because the trail is waiting; a day's is Done with a seal, because the
    /// day is finished and the title is what sits behind it.
    private let wayOutTitle: String
    private let wayOutImage: String
    /// Somewhere to carry on to from a held pen, offered as the card's main button above the
    /// way back — a held day's road on to the trail. Nothing for a board with nowhere onward
    /// to go, which leaves the way back as the main button, as it always was.
    private let onward: WayOnward?
    /// A second way on, set beside the way back rather than over it — a held day's road back
    /// to yesterday's board.
    private let aside: WayOnward?
    /// How this world dresses its windfall and hazard, handed on to the field. Meadow levels,
    /// dailies and the tutorial keep the apple and the skull; a themed world passes its own.
    private let treatSkin: TreatSkin
    /// How this world paints the board itself — its ground, its water and its fencing. The
    /// meadow's mud and blue water are the default, and a themed world passes its own, so the
    /// mountain's board is ash with a steaming tarn in it rather than mud with a mere.
    private let skin: FieldSkin
    /// The light the ground the board is cut out of is painted in. Defaults to the meadow;
    /// a themed world passes its own so the thicket sits in leaf litter rather than mowing.
    /// One light, whatever the phone is set to: the field itself has always kept one set of
    /// colours, and the ground it is cut out of now keeps its daylight to match.
    private let day: GamePalette.Pasture
    /// The paintwork this board wears: the bar across the top, the face of the button that
    /// ends a go, and the ink or chalk anything written straight onto the ground is written
    /// in. The meadow's terracotta is the default, so the tutorial and a day off the calendar
    /// — neither of which stands in a world — wear the paint the whole game used to.
    private let chrome: ChromeSkin
    /// Which world this board is a stop on, and how far up its trail — and nothing at all
    /// for a board that is not on a trail.
    ///
    /// It is what counting goes by. A trail stop is counted as a level, since the whole
    /// point of the numbers is which puzzle players get stuck on; a daily is counted as a
    /// day, by the screen above this one, because its board is generated and its id would
    /// mean nothing on a chart. A preview, a screenshot run and the practice pen pass
    /// nothing and are counted as nothing, which is what they are.
    private let trail: (world: String, stop: Int)?
    /// What the pig has on, handed to the field. The one wardrobe the game keeps, by default —
    /// there is one pig and she is dressed in one place, so a board has no opinion about her hat
    /// — and handed in by the screenshot runs, which dress her in memory to photograph a board
    /// that proves an outfit is worn out here and not only in the barn.
    private let wardrobe: PigWardrobe

    @State private var game: PuzzleGame
    /// The clock over the board, counting up from the moment it opened, and `nil` for a
    /// puzzle nobody is timing. The meadow is not timed — a level there is worth going back
    /// to and taking apart — but a daily is a day's go at one board, and how long it took
    /// is part of what it was. It stops when the pen holds, resumes on going bigger, resets
    /// on starting over, and returns to the submitted time when the best pen is put back.
    @State private var clock: Stopwatch?
    /// What the clock said when the pen held, so the verdict says the same thing however
    /// long the card is left up.
    @State private var heldIn: TimeInterval?
    /// Where each animal is standing this instant, which is its own tile until the gate
    /// is opened on a pen with a gap in it.
    @State private var marks: [AnimalMark]
    /// The lap of honour on a pen that held, from the moment the gate opens until the last
    /// of the confetti is down. Nothing while the field is being built.
    @State private var celebration: Celebration?
    /// Held back until the walking is over, so the verdict lands after the action.
    @State private var showsVerdict = false
    @State private var budgetShake: CGFloat = 0
    /// Whether the press in progress has already been turned down once.
    @State private var refusedThisPress = false
    /// What a press just got back off a tile — what a treat is worth, or the noise the animal
    /// standing there makes — rising off that tile so it is found out without reading anything.
    @State private var callout: FieldCallout?
    /// How many times the gate has been opened on this board. Counted rather than shown:
    /// how many goes a level takes before it gives is the closest thing the game has to a
    /// reading of how hard it actually is, as against how hard it was meant to be.
    @State private var attempts = 0
    /// Whether the pen has held at any point on this board, so that leaving is counted as
    /// giving up only when there was nothing to give up on.
    @State private var hasHeld = false
    /// The postcard a held day's card sends when *Share your score* is pressed: written as
    /// the pen holds, so the button can hand it straight to the share sheet with nothing in
    /// between, and torn up the moment the player goes back out to build.
    @State private var shareable: DailyPostcard?
    /// What the held card says under its verdict, when there is anything: see `news`. Gone the
    /// moment the player goes back out to build, so it is said over the pen that earned it and
    /// not over the next one.
    @State private var newsOnTheCard: String?
    /// Whether the gate opens the moment the screen is up, with the card brought straight up
    /// rather than at the end of the lap of honour. Only a screenshot run asks for it: the
    /// card a held pen comes up with is otherwise behind a celebration on a clock, and a
    /// photograph of that is a photograph of whenever the runner got round to it.
    private let opensOnTheVerdict: Bool

    /// - Parameter clock: A stopwatch for a board that is being timed, and nothing at all
    ///   for one that is not. A clock handed in already stopped — `Stopwatch.showing(_:)` —
    ///   is how the screenshot runs photograph a time rather than photographing whenever
    ///   the runner got round to it.
    /// - Parameter wayOutTitle: What the button that leaves after a held pen says. The
    ///   meadow keeps the default; a day passes "Done".
    init(
        level: PuzzleLevel,
        clock: Stopwatch? = nil,
        treatSkin: TreatSkin = WorldTheme.meadow.treats,
        skin: FieldSkin = .meadow,
        day: GamePalette.Pasture = .day,
        chrome: ChromeSkin = .meadow,
        wayOutTitle: String = String(localized: "Continue"),
        wayOutImage: String = "signpost.right.fill",
        onward: WayOnward? = nil,
        aside: WayOnward? = nil,
        trail: (world: String, stop: Int)? = nil,
        wardrobe: PigWardrobe = .shared,
        onPenned: ((PenVerdict, TimeInterval, Set<GridPoint>) -> Void)? = nil,
        onLeave: ((PuzzleGame, Stopwatch?) -> Void)? = nil,
        postcard: ((Set<GridPoint>, TimeInterval?) -> DailyPostcard?)? = nil,
        news: (() -> String?)? = nil
    ) {
        self.init(
            game: PuzzleGame(level: level),
            clock: clock,
            treatSkin: treatSkin,
            skin: skin,
            day: day,
            chrome: chrome,
            wayOutTitle: wayOutTitle,
            wayOutImage: wayOutImage,
            onward: onward,
            aside: aside,
            trail: trail,
            wardrobe: wardrobe,
            onPenned: onPenned,
            onLeave: onLeave,
            postcard: postcard,
            news: news
        )
    }

    /// Opens the screen on a puzzle already in progress, which is how the previews and the
    /// screenshot runs show a field with fencing on it.
    ///
    /// - Parameter opensOnTheVerdict: Lets the animals go as the screen comes up and brings
    ///   the verdict card straight up, which is how a screenshot run photographs it.
    init(
        game: PuzzleGame,
        clock: Stopwatch? = nil,
        treatSkin: TreatSkin = WorldTheme.meadow.treats,
        skin: FieldSkin = .meadow,
        day: GamePalette.Pasture = .day,
        chrome: ChromeSkin = .meadow,
        wayOutTitle: String = String(localized: "Continue"),
        wayOutImage: String = "signpost.right.fill",
        onward: WayOnward? = nil,
        aside: WayOnward? = nil,
        trail: (world: String, stop: Int)? = nil,
        wardrobe: PigWardrobe = .shared,
        onPenned: ((PenVerdict, TimeInterval, Set<GridPoint>) -> Void)? = nil,
        onLeave: ((PuzzleGame, Stopwatch?) -> Void)? = nil,
        postcard: ((Set<GridPoint>, TimeInterval?) -> DailyPostcard?)? = nil,
        news: (() -> String?)? = nil,
        opensOnTheVerdict: Bool = false
    ) {
        self.opensOnTheVerdict = opensOnTheVerdict
        self.onPenned = onPenned
        self.onLeave = onLeave
        self.postcard = postcard
        self.news = news
        self.treatSkin = treatSkin
        self.skin = skin
        self.day = day
        self.chrome = chrome
        self.wayOutTitle = wayOutTitle
        self.wayOutImage = wayOutImage
        self.onward = onward
        self.aside = aside
        self.trail = trail
        self.wardrobe = wardrobe
        _game = State(initialValue: game)
        _marks = State(initialValue: .standing(on: game.level))
        _clock = State(initialValue: clock)
    }

    private var level: PuzzleLevel { game.level }

    /// What the screen calls whatever it is holding: the pig on every map but the last,
    /// where a stag stands on the other shore.
    private var quarry: String {
        level.holdsAHerd ? String(localized: "the animals") : level.animals[0].kind.object
    }

    /// How deep the pen's wash goes. Fencing that closes colours the pen in straight away;
    /// opening the gate and watching nothing find a way out takes it the rest of the way.
    private var penGlow: Double {
        if game.penTiles.isEmpty {
            0
        } else if game.isBuilding {
            0.8
        } else {
            1
        }
    }

    var body: some View {
        ZStack {
            MeadowBackdrop(day: day)
                .ignoresSafeArea()

            // The screen is measured rather than asked what it is: a tablet on its side lays
            // the board beside its furniture, and everything else stacks the two the way a
            // phone always has. See `BoardLayout` for where the line falls.
            GeometryReader { proxy in
                let layout = BoardLayout.fitting(
                    proxy.size,
                    regularWidth: horizontalSizeClass == .regular
                )

                ZStack {
                    if layout == .beside {
                        beside
                    } else {
                        stacked
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .navigationTitle(level.name)
        .navigationBarTitleDisplayMode(.inline)
        .fieldNavigationBar(chrome)
        .staysInDaylight()
        .keepsSwipeFromPopping()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { clockFace }
        }
        .onAppear {
            clock?.start()
            if opensOnTheVerdict { game.openTheGate() }
            if let trail {
                Analytics.record(.levelOpened(level, world: trail.world, stop: trail.stop))
            }
        }
        .onDisappear {
            onLeave?(game, clock)
            // A board walked away from without ever holding, and the goes they had at it
            // first. The pair is the difference between a puzzle that beat somebody and
            // one they took a look at and thought better of.
            if trail != nil, !hasHeld {
                Analytics.record(.levelLeftUnheld(level, attempts: attempts))
            }
        }
        .task(id: game.phase) { await reactToPhase() }
    }

    /// The phone's screen, and a tablet held upright: the rack over the field, the
    /// corrections under it, and the button that ends the go at the foot — one column, no
    /// wider than a board wants to be however wide the glass is.
    private var stacked: some View {
        VStack(spacing: 12) {
            bossOrders
                .padding(.horizontal, 16)

            rack
                .padding(.horizontal, 16)

            Spacer(minLength: 0)

            field
                // The board is the screen, so it is given all the width there is to give.
                .padding(.horizontal, 6)

            fieldCorrections
                // Right aligned to the same margin the button below keeps, so the row of
                // glyphs and the end of the button stand on one line.
                .padding(.horizontal, 16)
                .opacity(showsVerdict ? 0 : 1)
                .allowsHitTesting(!showsVerdict)

            Spacer(minLength: 0)

            endOfGo
                .padding(.horizontal, 16)
        }
        .overlay(alignment: .bottom) {
            verdictOverlay
                // The margin the button it stands in for keeps, so the card is exactly as wide
                // as the button and hangs off the same line.
                .padding(.horizontal, 16)
        }
        // The rack is the first thing under the title bar, so it is given room to stand
        // clear of it rather than being pressed up against the bar's underside.
        .padding(.top, 22)
        .padding(.bottom, 12)
        .keptToAColumn(Tablet.board)
    }

    /// A tablet on its side: the field on the left with the whole height to itself, and
    /// everything that used to stand over and under it in a phone-wide column on the right —
    /// the boss's orders and the rack at the top, and the corrections over the button that
    /// ends the go at the foot, where a thumb resting on the edge of the glass can reach them.
    /// Stacked, a board on a tablet turned sideways was left the height the furniture did not
    /// take, which is a small board on a large screen.
    private var beside: some View {
        HStack(alignment: .center, spacing: 24) {
            field

            VStack(spacing: 12) {
                bossOrders

                rack

                Spacer(minLength: 0)

                fieldCorrections
                    .opacity(showsVerdict ? 0 : 1)
                    .allowsHitTesting(!showsVerdict)

                endOfGo
            }
            .frame(width: Tablet.aside)
            .overlay(alignment: .bottom) { verdictOverlay }
        }
        .padding(.horizontal, 24)
        .padding(.top, 22)
        .padding(.bottom, 12)
    }

    private var rack: some View {
        FenceRack(
            used: game.fences.count,
            budget: level.fenceBudget,
            shake: budgetShake
        )
    }

    private var field: some View {
        FieldView(
            level: level,
            fences: game.fences,
            penTiles: game.penTiles,
            penGlow: penGlow,
            isAsGoodAsItGets: game.isPenAsGoodAsItGets,
            animals: marks,
            celebration: celebration,
            callout: callout,
            onCalloutFinished: { id in
                if callout?.id == id { callout = nil }
            },
            treatSkin: treatSkin,
            skin: skin,
            outfit: wardrobe.outfit,
            onStroke: { build($0) },
            onStrokeEnd: { game.endStroke() }
        )
        // Standing on the meadow rather than pasted onto it.
        .shadow(color: .black.opacity(0.3), radius: 10, y: 6)
    }

    /// What ends a go: the button that opens the gate, in the room it keeps the whole game.
    ///
    /// It used to give that room up to the verdict card, and the card is three or four times
    /// its height — stars, a headline that wraps, a couple of lines saying why, and up to three
    /// things to do next. All of that height came off the one thing above it that gives, which
    /// is the board: opening the gate shrank the field by about a third each way at the exact
    /// moment the player had finished building it, the animals and the pen they had just been
    /// shut into went small with it, and closing the card grew the lot back.
    ///
    /// So the button stays where it is and keeps its room, invisible and untouchable while the
    /// verdict is up — the way the empty plaque under it already holds a line of its own — and
    /// the card is hung over the screen instead. See `verdictOverlay`.
    private var endOfGo: some View {
        buildingControls
            .opacity(showsVerdict ? 0 : 1)
            .allowsHitTesting(!showsVerdict)
            .accessibilityHidden(showsVerdict)
    }

    /// The verdict, hung over the foot of the screen rather than stood in the column.
    ///
    /// An overlay is laid out against the room the screen already has and asks for none of its
    /// own, so no verdict, however long its writing runs, takes a point of height off anything
    /// underneath it — the board included. It hangs from the bottom, where the button it stands
    /// in for is, and grows upwards from there: over the bare ground under the board first, then
    /// over the corrections that are fading out anyway, and over the foot of the field itself
    /// only on a screen with nothing else left to give. Which means the board is the same size,
    /// in the same place, before the gate opens and after.
    @ViewBuilder
    private var verdictOverlay: some View {
        if showsVerdict {
            verdict
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    /// Undo, redo and clear, tucked under the right-hand corner of the board.
    ///
    /// No plaques: three glyphs painted straight onto the grass, the way the tally beneath
    /// them is, so that the only thing on this screen wearing a button's clothes is the
    /// button that ends the turn — and each keeps a finger's worth of room around it
    /// whatever the glyph inside is doing.
    ///
    /// They fade rather than vanish when the verdict is up: the card standing over them has
    /// the last word on what they act on, and a row that came and went would move the board it
    /// is pinned to. Fading and staying put is also what leaves the card its first bit of room
    /// to grow into — it reaches over a row nobody can see before it reaches over the field.
    private var fieldCorrections: some View {
        HStack(spacing: 2) {
            Spacer(minLength: 0)

            fieldIcon("Undo", systemImage: "arrow.uturn.backward", enabled: game.canUndo) {
                game.undo()
            }
            .keyboardShortcut("z", modifiers: .command)

            fieldIcon("Redo", systemImage: "arrow.uturn.forward", enabled: game.canRedo) {
                game.redo()
            }
            .keyboardShortcut("z", modifiers: [.command, .shift])

            fieldIcon("Clear the field", systemImage: "trash", enabled: game.canClearField) {
                game.startOver()
            }
        }
    }

    /// The clock, up in the bar with the day's name rather than down on the board: it is
    /// something to glance at afterwards, not something to play against. It stops while
    /// the pen holds and the card is up, and picks up again if the player goes back out.
    @ViewBuilder
    private var clockFace: some View {
        if let clock {
            StopwatchFace(clock: clock)
        }
    }

    // MARK: - Pieces

    /// The button that ends the turn, with the whole width of the screen to itself, and what
    /// the field has already been held for underneath it.
    ///
    /// Undo, redo and clear used to stand beside it and take three quarters of the row. They
    /// are corrections rather than the move, so they have gone up under the board as plain
    /// glyphs and the one button that finishes a go is now the only thing down here that
    /// looks like a button. The best pen sits below rather than above it, since it is the
    /// last thing to appear and has something to say only once a pen has closed.
    private var buildingControls: some View {
        VStack(spacing: 10) {
            Button {
                attempts += 1
                game.openTheGate()
            } label: {
                Text("Release \(quarry)")
                    .font(.headline.weight(.heavy))
                    // Cream lettering, because the face under it is the world's own paint
                    // rather than the pen's gold — and every world's is mixed deep enough
                    // to carry white words.
                    .foregroundStyle(GamePalette.cream)
                    // Two animals make for a longer button than one; it shrinks its
                    // lettering rather than growing a second line and moving the board.
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            // The same painted button the offer buys the game with: it stands on a ledge of
            // its own shadow and sinks onto it when pressed. This is the one press on the
            // screen that ends a go, so it is the one that is worth hitting.
            .buttonStyle(ChunkyButtonStyle(tint: chrome.paint, depth: 6))
            // Return, on a tablet with a keyboard under it: the corrections answer to ⌘Z, so
            // the one move that is not a correction gets the one key that means "go".
            .keyboardShortcut(.defaultAction)
            // Live on an empty field too. Opening the gate with nothing in the ground is a
            // legal go — the pig walks straight off the map and the verdict says so — and a
            // button greyed out until some unstated amount of work is done says less about
            // the rule than watching the pig leave does.
            .disabled(!game.isBuilding)

            bestPenTally
        }
        .animation(.easeInOut(duration: 0.25), value: game.bestScore)
        .animation(.easeInOut(duration: 0.25), value: game.canRestoreBestPen)
    }

    /// The rule this world's boss adds, on a small painted board above the rack — the first
    /// thing under the title bar, and the strip of grass every other level leaves empty.
    ///
    /// A boss is the one field in a world whose rule the ground cannot show: water walls a pen
    /// and an apple says what it is worth, but nothing on the board says the deer has to be
    /// held too. The briefing says it once before the field opens; this says it for as long as
    /// the field is up, so a player who tapped past that film, or who came back a week later to
    /// better a two-star pen, is never building against a rule they have to remember. Every
    /// other level shows nothing here, because there is nothing to add.
    ///
    /// It reads top down rather than left to right: a heading naming the thing, and the rule
    /// under it. The animal used to stand at the front of it as a glyph, which said the same
    /// thing the board below was already saying in the round — so the heading says what this
    /// is instead, which is the one thing neither the board nor the film ever says.
    @ViewBuilder
    private var bossOrders: some View {
        if let orders = level.orders {
            VStack(alignment: .leading, spacing: 2) {
                Text("What to do")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(GamePalette.post.opacity(0.55))
                    .textCase(.uppercase)

                Text(orders)
                    .font(.subheadline)
                    .foregroundStyle(GamePalette.post.opacity(0.9))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                GamePalette.cream.opacity(0.95),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(GamePalette.post.opacity(0.2), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("What to do on this level. \(orders)")
        }
    }

    /// What the field is holding, set against the most it has held, and the way back to it.
    /// A pen counts from the moment it closes, so the fencing can be pulled about, seen to
    /// fall short, and put back the way it was without the pig ever leaving its tile. Undo
    /// walks back a press at a time; this goes straight to the best, however long ago it was,
    /// which is why it wears the trophy rather than an arrow.
    ///
    /// Only the score, never the stars: stars are what the gate being opened pays out, so
    /// they are kept for the verdict card and the player has to release the pig to see them.
    /// On a level gone back to, the best is the one already won there rather than one closed
    /// this go, so the board still opens with the tally up — what there is to beat, before a
    /// single piece is laid.
    @ViewBuilder
    private var bestPenTally: some View {
        // The row is always laid out and only ever fades, so the button above it is standing
        // where it will stand all game before there is anything down here to say. Building it
        // the other way — putting the row in when the first pen closes — moved the one button
        // the player is aiming at, at the exact moment they had just been rewarded for
        // aiming at it.
        //
        // Height is the whole of what has to be held, so height is the only thing held: a
        // plaque nobody can see or touch stands in the stack and gives the row the height it
        // will have when a real one is in it. Reserving the width as well would have kept an
        // empty plaque's worth of room to the right of the tally and pushed the writing off
        // centre for the whole of a first go.
        ZStack {
            restorePlaque
                .hidden()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            HStack(spacing: 10) {
                Text(tallySummary)
                    .font(.footnote.weight(.heavy))
                    // Written straight onto the ground, so it is painted rather than
                    // printed — in the world's own ink, dark where that ground is pale and
                    // pale where it is dark.
                    .foregroundStyle(chrome.groundInk)
                    .contentTransition(.numericText())
                    // Sits on one line beside the button rather than pushing it off the
                    // screen when the type is large.
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if game.canRestoreBestPen {
                    restorePlaque
                        .transition(.opacity.combined(with: .scale))
                }
            }
        }
        .opacity(game.bestScore > 0 ? 1 : 0)
        .accessibilityHidden(game.bestScore == 0)
    }

    /// The way back to the best pen this board has held, which is also the tallest thing the
    /// tally row ever carries — so it doubles as the row's own measure.
    private var restorePlaque: some View {
        Button { putBestPenBack() } label: {
            Label("Restore", systemImage: "clock.arrow.circlepath")
                .font(.footnote.weight(.heavy))
        }
        .buttonStyle(PlaqueButtonStyle(padding: 6))
        .accessibilityLabel("Restore your best pen, \(scored(game.bestScore))")
    }

    /// Reads out the best pen being kept, and what the fencing holds now when that is
    /// something other than the best.
    private var tallySummary: String {
        guard let holding = game.penTally?.score else {
            return String(localized: "Best so far: \(scored(game.bestScore))")
        }
        return holding >= game.bestScore
            ? String(localized: "Your best yet: \(scored(holding))")
            : String(localized: "Holding \(holding), best \(game.bestScore)")
    }

    /// One of the small painted glyphs that work the fencing already down. A button with
    /// nothing to do fades rather than vanishing, so the three of them never move about.
    private func fieldIcon(
        _ title: String,
        systemImage: String,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            action()
            Haptics.tap(.soft)
            Sounds.play(.press)
        } label: {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
                .font(.system(size: 17, weight: .heavy))
                // Painted straight onto the ground, the way the tally below is, and in
                // whichever of ink and chalk that ground can carry: dark on the meadow's
                // mown grass and the tundra's snow, pale on the thicket's leaf mould and
                // the caverns' flowstone.
                .foregroundStyle(chrome.groundInk)
                .opacity(enabled ? 1 : 0.35)
                // One box for all three, so a wider glyph does not make a wider button — and
                // wider than the glyph needs, so a thumb has something to land on without
                // three plaques' worth of the board being spent on it.
                .frame(width: 42, height: 38)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private var verdict: some View {
        switch game.phase {
        case .escaped(let escapes):
            verdictCard(
                headline: escapedHeadline(escapes),
                detail: escapedDetail(escapes),
                tint: GamePalette.barn
            ) {
                Button { game.resumeBuilding() } label: {
                    Label("Keep building", systemImage: "hammer")
                }
                .buttonStyle(.borderedProminent)
            }
        case .penned(let pen):
            verdictCard(
                headline: pennedHeadline(tally: level.tally(for: pen)),
                detail: newsOnTheCard,
                tint: GamePalette.clover
            ) {
                pennedActions
            }
        case .refused(_, let refusal):
            verdictCard(
                headline: refusedHeadline(refusal),
                detail: refusedDetail(refusal),
                tint: GamePalette.barn
            ) {
                Button { game.resumeBuilding() } label: {
                    Label("Keep building", systemImage: "hammer")
                }
                .buttonStyle(.borderedProminent)
            }
        case .building:
            EmptyView()
        }
    }

    /// What a field says when the fencing holds everything and the board still will not have
    /// it: the two that will not share are in one pen, or the one that had to stay out is in.
    private func refusedHeadline(_ refusal: Refusal) -> String {
        switch refusal {
        case .together(let animal):
            String(localized: "\(animal.subjectCapitalized) wants its own place")
        case .apart(let animal):
            String(localized: "\(animal.subjectCapitalized) will not live alone")
        case .uneven(let animal):
            String(localized: "\(animal.subjectCapitalized) got the smaller place")
        case .split(let animal):
            String(localized: "\(animal.subjectCapitalized) is on its own")
        case .shutIn(let animal):
            String(localized: "\(animal.subjectCapitalized) came with the place")
        case .beside:
            String(localized: "Pig is next door, not around")
        case .tooClose:
            String(localized: "Too close for comfort")
        case .landlocked(let animal):
            String(localized: "No water for \(animal.object)")
        case .parched(let animal):
            String(localized: "\(animal.subjectCapitalized) is sharing the water")
        case .spotted:
            String(localized: "Pig has no privacy")
        }
    }

    private func refusedDetail(_ refusal: Refusal) -> String {
        switch refusal {
        case .together(let animal):
            String(localized: """
                Both of them have a place, but it is the same place. \
                \(animal.subjectCapitalized) wants its own.
                """)
        case .apart(let animal):
            String(localized: """
                Both of them have a place, but one each. \(animal.subjectCapitalized) goes \
                where Pig goes.
                """)
        case .uneven(let animal):
            String(localized: """
                Both of them have a place, but one is bigger. \(animal.subjectCapitalized) \
                wants ground to match Pig's.
                """)
        case .split(let animal):
            String(localized: """
                Everything is held, but the roost is split between two places. \
                \(animal.subjectCapitalized) lives where the other bat lives.
                """)
        case .shutIn(let animal):
            String(localized: """
                Pig has a place, and \(animal.subject) is on it. Leave that one outside the \
                fence.
                """)
        case .beside(let animal):
            String(localized: """
                Both of them have a place, but side by side. Pig's ground has to go the whole \
                way round \(animal.object) — and it is ground she walks, so she needs a clear \
                path the whole way round, with nothing she cannot cross breaking it.
                """)
        case .tooClose(let animal):
            String(localized: """
                Both of them have a place, but one wall does for both — and \(animal.subject) \
                stings straight through a fence. Leave clear ground between them.
                """)
        case .landlocked(let animal):
            String(localized: """
                Both of them have a place, but \(animal.subject)'s never touches the water. He \
                keeps a breathing hole, so his ground has to lie against it.
                """)
        case .parched(let animal):
            String(localized: """
                Both of them have a place, but no channel is wholly \(animal.subject)'s. Every \
                bank of one channel has to be his own ground — half a wallow is nobody's.
                """)
        case .spotted(let animal):
            String(localized: """
                The pen is shut, but \(animal.subject) can see into it. He looks along his row \
                and his column, and only a fence blocks the view — a wall of the pen's own, or \
                one piece planted in his way.
                """)
        }
    }

    /// A pen that can still be widened sends the player back out to try; one that cannot
    /// leaves nothing to do but take the field again from scratch. A board opened from
    /// somewhere — the meadow, or today's puzzle — has one more way out of both: back to
    /// wherever opened it. What that button says is the caller's: Continue for the trail,
    /// Done for a day.
    @ViewBuilder
    private var pennedActions: some View {
        if onPenned == nil {
            if game.isPenAsGoodAsItGets {
                startOver.buttonStyle(.borderedProminent)
            } else {
                HStack(spacing: 10) {
                    startOver.buttonStyle(.bordered)
                    goBigger.buttonStyle(.borderedProminent)
                }
            }
        } else {
            VStack(spacing: 10) {
                // Everything that keeps the player on this board stands together on the
                // line above the way out: build it again, or go back out for more ground.
                // At the largest text sizes the glyphs come off before the line breaks in
                // two, since a row of words reads as things to do and a stack reads as a
                // list.
                ViewThatFits(in: .horizontal) {
                    staying
                    staying.labelStyle(.titleOnly)
                    stayingStacked
                }

                // Telling somebody, on a board somebody else is playing too: one press
                // straight to the share sheet, the width of the card and in clay so it is
                // not mistaken for the way on.
                if let shareable {
                    share(shareable)
                }

                // Somewhere to carry on to, when the board has somewhere: the card's main
                // button, the width of the card, since it is the thing most worth doing next.
                if let onward {
                    Button { onward.action() } label: {
                        Label(onward.title, systemImage: "signpost.right.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }

                // And the way out, the width of the card when it is the only way on, and
                // sharing its line with the second way on when there is one.
                if let aside {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 10) {
                            asideButton(aside)
                            wayOut
                        }
                        VStack(spacing: 10) {
                            asideButton(aside)
                            wayOut
                        }
                    }
                } else {
                    wayOut
                }
            }
        }
    }

    /// The button that leaves the board: prominent when it is the main thing the card offers,
    /// and a plain one under a way onward that has taken that place.
    @ViewBuilder
    private var wayOut: some View {
        let button = Button { dismiss() } label: {
            Label(wayOutTitle, systemImage: wayOutImage)
                .frame(maxWidth: .infinity)
        }
        if onward == nil {
            button.buttonStyle(.borderedProminent)
        } else {
            button.buttonStyle(.bordered)
        }
    }

    private func asideButton(_ aside: WayOnward) -> some View {
        Button { aside.action() } label: {
            Label(aside.title, systemImage: "calendar")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    /// The ways to stay: start the field again, and go back out for more ground. *Go
    /// bigger* is gone on a pen the map has nothing above, which leaves *Start over* alone.
    private var staying: some View {
        HStack(spacing: 10) {
            startOver.buttonStyle(.bordered)
            if !game.isPenAsGoodAsItGets {
                goBigger.buttonStyle(.bordered)
            }
        }
    }

    /// The same two where one line will not hold them even in words alone, which is the
    /// largest text sizes.
    private var stayingStacked: some View {
        VStack(spacing: 10) {
            startOver.buttonStyle(.bordered)
            if !game.isPenAsGoodAsItGets {
                goBigger.buttonStyle(.bordered)
            }
        }
    }

    private var startOver: some View {
        Button {
            // A fresh field is a fresh clock: the time of the pen just left behind is kept
            // in the day's record, not on the face.
            clock?.reset()
            heldIn = nil
            game.startOver()
        } label: {
            Label("Start over", systemImage: "arrow.counterclockwise")
        }
    }

    private var goBigger: some View {
        Button {
            // The lap of honour was not on the clock; going back out to widen the pen is.
            clock?.resume()
            game.resumeBuilding()
        } label: {
            Label("Go bigger", systemImage: "arrow.up.left.and.arrow.down.right")
        }
    }

    /// The way a held day leaves the phone: one press, and the share sheet is up with the
    /// postcard in it — the day's board as it opened, the stars, the score and the clock as
    /// it stood when the pen held, the run of days, and the link that opens the same board.
    ///
    /// The fencing stays off the card. Whoever it goes to gets the same field to try, and a
    /// wall drawn on the picture would be the answer handed over with the question; the
    /// stars and the score say how well it went without saying how.
    private func share(_ card: DailyPostcard) -> some View {
        ShareLink(
            item: PostcardPicture(postcard: card, showsFencing: false, outfit: wardrobe.outfit),
            message: Text(card.caption),
            preview: SharePreview(card.title)
        ) {
            Label("Share your score", systemImage: "square.and.arrow.up")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(GamePalette.clay)
        .simultaneousGesture(TapGesture().onEnded {
            Haptics.tap(.medium)
            Sounds.play(.press)
            Analytics.record(.dailyShared(fencing: false))
        })
    }

    /// Who got out, which on a boss map may be one of the two rather than both.
    private func escapedHeadline(_ escapes: [Escape]) -> String {
        guard escapes.count == 1 else { return String(localized: "They both walked out") }
        return String(localized: "\(escapes[0].animal.kind.subjectCapitalized) walked out")
    }

    private func escapedDetail(_ escapes: [Escape]) -> String {
        guard escapes.count == 1 else {
            return String(localized: """
                Both of them found a gap and showed themselves out. Follow the trails and \
                close them.
                """)
        }
        guard level.holdsAHerd else {
            return String(localized: """
                It found a gap and showed itself out. Follow the trail and close it.
                """)
        }
        return String(localized: """
            It found a gap and showed itself out while the other stayed put — and both of them \
            need a place. Follow the trail and close it.
            """)
    }

    /// What the field makes of a pen that holds, which is a different thing from what it
    /// holds. One star is a start and says so, and sends the player back out for ground;
    /// two allows the pen is a good one and still asks for bigger; three is a pen worth
    /// talking about; and the pen the map has nothing above wants no telling at all.
    private func pennedHeadline(tally: PenTally) -> String {
        guard !game.isPenAsGoodAsItGets else { return noNotes }
        return switch level.starRating(forScore: tally.score) {
        case 3: String(localized: "Now this is a pen worth bragging about")
        case 2: String(localized: "A great pen — can you make it bigger?")
        default: String(localized: "Good start — can you make the pen bigger?")
        }
    }

    /// The last word on the best pen there is: the one being housed has nothing to add to
    /// it. Named the way the field names what it is holding — Pig on all but the map where
    /// somebody else is being fenced in, and the herd where there is more than one of them.
    private var noNotes: String {
        guard !level.holdsAHerd else { return String(localized: "The animals have no notes") }
        let name = level.animals[0].kind.name
        let called = name.prefix(1).uppercased() + name.dropFirst()
        return String(localized: "\(called) has no notes")
    }

    /// A score reads as ground on a map with nothing lying about on it, since that is all
    /// it counts, and as points on one where an apple or a skull is worth more or less than
    /// the tile it sits on.
    private func scored(_ score: Int) -> String {
        level.holdsTreats
            ? String(localized: "\(score) points")
            : String(localized: "\(score) mud tiles")
    }

    /// The verdict, on a painted board nailed up over the field: the same cream the rack and
    /// the signposts are painted on, so the last word on a pen looks like it was written by
    /// the same hand that made the level.
    private func verdictCard<Actions: View>(
        headline: String,
        detail: String?,
        tint: Color,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        VStack(spacing: 8) {
            if let stars = game.starRating {
                HStack(spacing: 4) {
                    ForEach(1...3, id: \.self) { star in
                        verdictStar(won: star <= stars)
                    }
                }
                .font(.title3)
                .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
            }

            Text(headline)
                .font(.title3.weight(.black))
                .foregroundStyle(tint)
                .multilineTextAlignment(.center)
                // Claims the height its wrapping needs: without it, a long three-star line
                // ("Now this is a pen worth bragging about") wraps in theory and still gets
                // clipped to one truncated line when the field above the card is tall.
                .fixedSize(horizontal: false, vertical: true)

            if let detail {
                Text(detail)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(GamePalette.post.opacity(0.78))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // A card with nothing under its headline would otherwise stand the buttons
            // straight beneath the line they answer, so the room the detail used to take
            // is given back as space: enough for the headline to read as a headline and
            // not as a label on the button below it.
            actions()
                .tint(GamePalette.rail)
                .padding(.top, detail == nil ? 14 : 2)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(GamePalette.cream.opacity(0.96), in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(GamePalette.post.opacity(0.2), lineWidth: 1)
        }
        // The card stands over the foot of the board on a screen with no room to spare, so it
        // takes the whole of its own face: a finger that lands on the card, or drags across it
        // on the way to a button, must not plant fencing on the field behind it.
        .contentShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.22), radius: 7, y: 4)
    }

    /// One star on the verdict card, drawn with a line of the game's ink around it.
    ///
    /// The pen's gold and the cream the card is painted on are only a shade apart, so three
    /// filled stars on it read as one gold smudge and a player has to stop and count them.
    /// The outline is the hollow star laid over the filled one — the two symbols share an
    /// edge, so it lands exactly on the rim — in the brown the fencing and the lettering are
    /// drawn in, laid on lightly enough that it reads as a grey line round the gold rather
    /// than as ink. All a star needs is its own edge to be seen against; drawn any darker and
    /// the line is the thing on the card the eye goes to instead of the gold inside it. A star
    /// not won keeps the same faint line it always had, so filled and empty are still told
    /// apart by the gold rather than by which of them has an edge.
    private func verdictStar(won: Bool) -> some View {
        Image(systemName: won ? "star.fill" : "star")
            .foregroundStyle(won ? GamePalette.pen : GamePalette.post.opacity(0.3))
            .overlay {
                if won {
                    Image(systemName: "star")
                        .foregroundStyle(GamePalette.post.opacity(0.5))
                }
            }
    }

    // MARK: - Actions

    /// Works one tile of a press: the tile a tap landed on, or each tile a drag reaches.
    private func build(_ stroke: FenceStroke) {
        if stroke.isFirst {
            refusedThisPress = false
            // Whatever the press goes on to do to the field, it undoes in one go.
            game.beginStroke()
        }

        switch stroke.mode {
        case .building:
            // Dragging back over your own fencing is not a refusal, it is just nothing to do.
            guard !game.fences.contains(stroke.tile) else { return }
            guard game.buildFence(on: stroke.tile) else {
                // No treat takes fencing, so a tap that would have planted a post says what
                // the tile is worth instead of shaking the rack like a spent budget. On an
                // apple that is the whole lesson in one tap: the ground is not refusing the
                // player, it is telling them there are five points here to shut in.
                if let treat = level.treat(at: stroke.tile) {
                    // Said in its own voice as well as its own words: an apple dings and a
                    // skull bonks, so the sign is heard before the number is read.
                    say(treat.pointsSaid, at: stroke.tile, sounding: .tapped(treat))
                } else if let animal = level.animals.first(where: { $0.tile == stroke.tile }) {
                    // Nor does an animal, and an animal can answer for itself: it hops where
                    // it stands and calls back, rather than the rack shaking at a player who
                    // has done nothing wrong but tap the pig.
                    greet(animal.kind, at: stroke.tile)
                } else {
                    refuse()
                }
                return
            }
            Haptics.tap(.rigid)
            Sounds.play(.fenceIn)
        case .clearing:
            guard game.clearFence(on: stroke.tile) else { return }
            Haptics.tap(.light)
            Sounds.play(.fenceOut)
        }
    }

    /// Puts the fencing back the way it stood on the best pen of the session, and — when
    /// a time was submitted for a pen that held — puts the clock back to that time too,
    /// so a rearrangement that was given up does not stay charged. The soft knock is the
    /// same one the other buttons that work the fencing already down give.
    private func putBestPenBack() {
        guard game.restoreBestPen() else { return }
        if let heldIn {
            clock?.setElapsed(heldIn)
        }
        Haptics.tap(.soft)
        Sounds.play(.press)
    }

    /// Says no to a tile the map or the budget will not take, once per press: a finger
    /// dragged across the field on a spent budget should not shake the counter at every tile.
    private func refuse() {
        guard !refusedThisPress else { return }
        refusedThisPress = true
        withAnimation(.easeInOut(duration: 0.4)) { budgetShake += 1 }
        Haptics.buzz(.warning)
        Sounds.play(.refusal)
    }

    /// Floats a word off the tile a finger just landed on, once per press: a drag that
    /// crosses two treats should not stack the same five points twice, and one that crosses
    /// the pig and the deer should not have them both shouting at once.
    private func say(_ words: String, at tile: GridPoint, sounding sound: Sound = .callout) {
        guard !refusedThisPress else { return }
        refusedThisPress = true
        callout = FieldCallout(tile: tile, said: words)
        Haptics.tap(.soft)
        Sounds.play(sound)
        UIAccessibility.post(notification: .announcement, argument: words)
    }

    /// What a press on an animal gets: its own noise off its own tile, and a hop where it
    /// stands. It is the one thing on the board that can answer a finger, and answering is
    /// all it does — an animal is never moved, fenced or scored by being tapped.
    private func greet(_ kind: Animal, at tile: GridPoint) {
        let alreadyAnswered = refusedThisPress
        say(kind.call, at: tile)
        guard !alreadyAnswered, !reduceMotion else { return }
        hop(kind)
    }

    /// Takes one animal off the ground and puts it back down: up fast, and down on a looser
    /// spring, which is the shape of a hop rather than a bounce.
    private func hop(_ kind: Animal) {
        guard let index = marks.firstIndex(where: { $0.kind == kind }) else { return }
        withAnimation(.spring(response: 0.2, dampingFraction: 0.55)) { marks[index].hop = 1 }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.6).delay(0.16)) {
            marks[index].hop = 0
        }
    }

    /// Plays out whatever the game just decided: the walk to freedom, or the lap of honour
    /// on a pen that held. The verdict card waits until the animation is done.
    private func reactToPhase() async {
        switch game.phase {
        case .building:
            // The tiles snap back rather than animating, so nothing is seen trotting home
            // from the edge of the map; only the fading back in is played.
            celebration = nil
            shareable = nil
            newsOnTheCard = nil
            sendHome()
            withAnimation(.easeOut(duration: 0.25)) {
                showsVerdict = false
                showEveryone()
            }
        case .escaped(let escapes):
            if trail != nil {
                Analytics.record(.levelEscaped(level, attempt: attempts))
            }
            // Bail if the phase changed under us (clearing the field, fetching them back):
            // otherwise the walk keeps stepping after sendHome and leaves a deer painted
            // on the grass outside the board.
            guard await walk(escapes) else { return }
            guard !Task.isCancelled else { return }
            reveal()
            Haptics.buzz(.error)
            Sounds.play(.pigAway)
        case .refused(_, let refusal):
            // Which rule was broken rather than only that one was: a briefing nobody takes
            // in reads on the charts as the same refusal over and over on the same board.
            if trail != nil {
                Analytics.record(.levelRefused(level, refusal: refusal, attempt: attempts))
            }
            // Nothing walks anywhere — everything is where it was fenced. The card says what
            // the board wanted instead, and no clock is stopped and no score is told, since
            // the field is not won.
            guard !Task.isCancelled else { return }
            reveal()
            Haptics.buzz(.error)
            Sounds.play(.pigAway)
        case .penned(let pen):
            // The clock stops on the pen holding rather than on the card coming up, so the
            // lap of honour is not charged to the player.
            clock?.stop()
            let took = clock?.elapsed() ?? 0
            if clock != nil { heldIn = took }
            let verdict = game.verdict ?? PenVerdict(stars: 1, isAsGoodAsItGets: false)
            hasHeld = true
            // Counted before the celebrating for the same reason it is told to whoever is
            // keeping score before it: a player who leaves the moment the pen holds has
            // still held it.
            if trail != nil {
                Analytics.record(
                    .levelHeld(
                        level,
                        verdict: verdict,
                        score: level.tally(for: pen).score,
                        pieces: game.fences.count,
                        attempts: attempts,
                        seconds: clock == nil ? nil : took
                    )
                )
            }
            // Told to whoever is keeping score before any of the celebrating, so a player
            // who leaves the moment the pen holds still keeps the stars for it.
            onPenned?(verdict, took, game.fences)
            // Written after the day is recorded, so the run of days on the card counts
            // this one.
            shareable = postcard?(game.fences, heldIn)
            newsOnTheCard = news?()
            // Whatever a cancelled escape walk left behind, the board about to be
            // celebrated on has every animal home and in plain view: a mark left past the
            // rim would otherwise stand outside the pen, and one left faded out would run
            // its lap invisibly, since a celebration poses a mark but still draws it at
            // the mark's own opacity.
            sendHome()
            showEveryone()
            await celebrate(verdict)
        }
    }

    /// The animals' turn on a pen that holds: a lap round the ground they are shut into,
    /// a hop to finish on, and confetti over the lot of it. The verdict card waits for the
    /// hopping to stop and then comes up through the last of the confetti.
    ///
    /// A player who would rather the board kept still gets the beat of nothing the pen's
    /// wash used to have to itself, and no confetti — and so does a screenshot run that
    /// opened on the verdict, which wants the card and not the party.
    ///
    /// The verdict picks the tune: a pen that only held gets two notes, and the best pen
    /// there is gets the whole rainbow, so the ear knows before the card comes up.
    private func celebrate(_ verdict: PenVerdict) async {
        guard !reduceMotion, !opensOnTheVerdict else {
            guard await Task.pausing(for: .milliseconds(350)) else { return }
            reveal()
            Haptics.buzz(.success)
            Sounds.play(.held(verdict))
            return
        }

        let cheer = Celebration(laps: game.victoryLaps, start: .now)
        celebration = cheer

        guard await cheer.waitOut() else { return }
        reveal()
        Haptics.buzz(.success)
        Sounds.play(.held(verdict))

        await cheer.waitForTheConfetti()
        celebration = nil
    }

    /// Walks everything that got out along its own route and off the edge of the map. Two
    /// animals leave at the same pace and each one fades as it takes its last step, so a
    /// short way out is a quick exit rather than a wait for the other one to finish.
    ///
    /// Returns whether the walk ran to the end. A cancelled task — the field cleared or
    /// the animals fetched back mid-stride — must not keep stepping, or a mark is left
    /// standing one tile past the rim after sendHome has already brought it home.
    private func walk(_ escapes: [Escape]) async -> Bool {
        let longest = escapes.map(\.route.count).max() ?? 0
        guard longest > 1 else { return true }

        for step in 1..<longest {
            withAnimation(.easeInOut(duration: 0.2)) {
                for escape in escapes where step < escape.route.count {
                    move(escape.animal.kind, to: escape.route[step])
                }
            }
            guard await Task.pausing(for: .milliseconds(220)) else { return false }

            withAnimation(.easeIn(duration: 0.35)) {
                for escape in escapes where step == escape.route.count - 1 {
                    vanish(escape.animal.kind)
                }
            }
        }
        return await Task.pausing(for: .milliseconds(350))
    }

    private func move(_ kind: Animal, to tile: GridPoint) {
        guard let index = marks.firstIndex(where: { $0.kind == kind }) else { return }
        marks[index].tile = tile
    }

    /// Puts every animal back on the tile the map starts it on.
    private func sendHome() {
        for animal in level.animals {
            move(animal.kind, to: animal.tile)
        }
    }

    private func vanish(_ kind: Animal) {
        guard let index = marks.firstIndex(where: { $0.kind == kind }) else { return }
        marks[index].opacity = 0
    }

    /// Brings every animal back into view. Walking off the map is the only thing that ever
    /// fades one out, so this is what undoes it.
    private func showEveryone() {
        for index in marks.indices {
            marks[index].opacity = 1
        }
    }

    private func reveal() {
        withAnimation(.spring(duration: 0.35)) { showsVerdict = true }
    }
}

/// The clock a timed board wears in its bar: a stopwatch and a count that only exists
/// while it is running.
///
/// A clock is the one thing in this game that has to be redrawn on its own account, so it
/// is the one thing given a timeline of its own — and only while it is going. Once the pen
/// holds, the time is a fixed number and the view goes back to being a piece of text.
private struct StopwatchFace: View {
    let clock: Stopwatch

    var body: some View {
        if clock.isRunning {
            TimelineView(.periodic(from: clock.started ?? Date(), by: 1)) { timeline in
                face(clock.elapsed(at: timeline.date))
            }
        } else {
            face(clock.elapsed())
        }
    }

    private func face(_ seconds: TimeInterval) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "stopwatch")
                .font(.system(size: 12, weight: .black))
            Text(Stopwatch.face(seconds))
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(GamePalette.cream)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Time on the clock, \(Stopwatch.spoken(seconds))")
    }
}

#Preview("A fresh field") {
    NavigationStack {
        PuzzleView(level: .riverBend)
    }
}

#Preview("Part way through") {
    NavigationStack {
        PuzzleView(game: .partWayThrough())
    }
}

#Preview("A level already held") {
    NavigationStack {
        PuzzleView(game: .pickedBackUp())
    }
}

#Preview("Apples and skulls") {
    NavigationStack {
        PuzzleView(level: .sourGround)
    }
}

#Preview("The boss") {
    NavigationStack {
        PuzzleView(level: .stagMere)
    }
}

#Preview("On the clock") {
    NavigationStack {
        PuzzleView(game: .partWayThrough(), clock: Stopwatch())
    }
}

/// A pen already closed and waiting on the gate, which is the one press away from the verdict:
/// release the pig, watch the lap of honour, and the card comes up over a board that is exactly
/// the size it was while the wall was being built.
#Preview("A pen ready to be released") {
    NavigationStack {
        PuzzleView(game: .theOrchardsBestPen())
    }
}

/// A day one press from its verdict, which is the card with the most on it: a pen that holds,
/// is worth two stars, and could still be widened — so *Start over*, *Go bigger* and *Share*
/// all stand on the line above *Done*. Release the pig to bring the card up.
#Preview("A day ready to be released") {
    let day = DailyDate(year: 2026, month: 4, day: 22)
    if let level = DailyAlmanac.level(on: day) {
        NavigationStack {
            PuzzleView(
                game: .aDayHeld(level),
                clock: .showing(134),
                wayOutTitle: "Done",
                wayOutImage: "checkmark.seal.fill",
                onPenned: { _, _, _ in },
                postcard: { fences, seconds in
                    DailyPostcard(
                        date: day,
                        level: level,
                        fences: fences,
                        seconds: seconds,
                        streak: 6
                    )
                }
            )
        }
    }
}

/// Somewhere a held board's card can send the player next, and what its button says.
struct WayOnward {
    let title: String
    let action: () -> Void
}
