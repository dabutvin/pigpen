import SwiftUI
import UIKit

/// The world map: every puzzle in the game as a stop on one trail through the meadow,
/// with the pig standing at the furthest one it has reached.
///
/// Beating a level opens the next stop, and the pig walks up the trail to it while the
/// meadow scrolls along behind — which is the only way the map ever moves on its own.
/// Everything already beaten stays open, so a level can be gone back to and played again
/// for a better rating; the stars on a signpost are the best that level has ever given up.
/// Coming back from one of those replays leaves the pig standing at it rather than marching
/// it back up the trail, since nothing new was opened to march it to.
@MainActor
struct WorldMapView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Read so the free game's clock is looked at again when the app comes back to the front:
    /// a day can pass with the trail on screen in the background, and a stop shut when the
    /// phone went in a pocket may be open by the time it comes out.
    @Environment(\.scenePhase) private var scenePhase

    @State private var progress: WorldProgress
    /// Where the pig is standing, counted in stops along the trail.
    @State private var pigStop: Double
    /// The stop whose puzzle is on screen, if any. Emptying it pops back to the map.
    @State private var playing: Int?
    /// The barn that is up, by what it hangs, while one is. There is no puzzle between the
    /// sign and the barn — tapping the one opens the other — and which barn is which door on
    /// this trail leads to.
    @State private var barnOpen: BarnRack?
    /// A stop that has only just opened, so its signpost can make something of itself.
    @State private var unveiled: Int?
    /// Held while the pig is on the move, so a second tap cannot send it two ways at once.
    @State private var walking = false
    /// How far the world had been opened when the puzzle now on screen was started, so
    /// that coming back from a level tells the map whether anything new was won.
    @State private var frontierWhenOpened = 0
    /// How many stars the world held when that puzzle was started, so that coming back
    /// tells the map whether a star was won as well as whether a stop was opened.
    @State private var starsWhenOpened = 0
    /// Whether the trail under the boss was already held when that puzzle was started, so
    /// that coming back can tell a first arrival at the gate from a later star won on an
    /// old pen — only the arrival raises the toll card on its own.
    @State private var trailBelowHeldWhenOpened = false
    /// The word owed to a player stopped at the top of the trail by a toll they cannot pay,
    /// while that card is up.
    @State private var tollNotice: TollNotice?
    /// Whether the landmark at the foot of the trail has been tapped open. Held as a flag
    /// rather than as the record itself so the panel is worked out from the progress as it
    /// stands when it opens: a player who comes back to the map having just won a star
    /// should not be shown the tally they had before they went.
    @State private var isShowingRecord = false
    /// The stop the map has been asked to bring into view, and how long it has to do it in.
    @State private var scrollOrder: ScrollOrder?
    @State private var ordersGiven = 0
    /// The level standing behind its briefing film, while that film is on screen.
    @State private var briefing: Briefing?
    /// The level to open once the briefing has come down, so the two never fight over the
    /// screen — the same way the title screen hands the opening on to the map.
    @State private var briefedStop: Int?
    /// The film that closes the world out, while it is on screen.
    @State private var farewellFilm: CutScene?
    /// Whether the map has already made its opening run up the trail. Putting a puzzle away
    /// brings the map back on screen, which is not an arrival — it is a return to a map the
    /// player left mid-trail.
    @State private var arrived = false
    /// The moment the free game's clock is read against. Held as state rather than asked of
    /// the phone on every draw, so the countdown over a shut stop moves on a beat of its own
    /// — a minute at a time, and the moment the day is up — instead of whenever the map
    /// happened to redraw for some other reason.
    @State private var now = Date()
    /// Whether the offer of the full game is up, raised by tapping a stop the free game has
    /// not handed over yet.
    @State private var isOffering = false
    /// How long that stop had left to wait when it was tapped, for the offer to say back.
    @State private var wait: LevelWait?
    /// The reminder offered beside that offer, for when the wait is up — see `LevelNudge`.
    @State private var nudge: LevelNudge?

    /// The world this trail belongs to: the look that dresses it, the film that sees it out, and
    /// the briefings it stops for. Held apart from `world` below, which is the trail itself —
    /// that map is the one the progress already carries.
    private let game: GameWorld
    /// What the pig has on, which is whatever is hanging in the dressing barn with a tick beside
    /// it. Read here as well as on the board, so the pig walking up the trail is the same pig
    /// the player dressed — and read through the shared wardrobe rather than handed in, since
    /// there is only ever one pig to dress.
    private let wardrobe: PigWardrobe = .shared
    /// Called when this world's send-off finishes, if the map was opened from the title rather
    /// than from the universe. The title uses it to reveal the universe map; when the map was
    /// itself opened from the universe, this is empty and `dismiss` is enough to go back.
    private let onWorldHeld: (() -> Void)?
    /// Whether the full game has been bought. A bought game never meets the ration below;
    /// handed in so a preview or a screenshot can stand the trail up owned or not.
    private let fullGame: FullGame
    /// The free game's ration of levels past the meadow — one a day — which is the only thing
    /// on a trail that can shut a stop the stars have opened. Handed in for the same reason.
    private let ration: LevelRation

    /// - Parameter showsTollNotice: Opens with the boss's price already up, which is how CI
    ///   photographs that card. Nothing else passes it: in a game being played the notice is
    ///   raised by a level coming back or by a tap on the boss, and this is the camera's way in.
    /// - Parameter showsRecord: Opens with the landmark's record already up, for the same
    ///   reason and by the same arrangement — a player gets there by tapping the stones.
    init(
        world game: GameWorld = .mudlarkMeadow,
        progress: WorldProgress = WorldProgress(),
        showsTollNotice: Bool = false,
        showsRecord: Bool = false,
        fullGame: FullGame = .shared,
        ration: LevelRation = .shared,
        onWorldHeld: (() -> Void)? = nil
    ) {
        self.game = game
        self.onWorldHeld = onWorldHeld
        self.fullGame = fullGame
        self.ration = ration
        _progress = State(initialValue: progress)
        _pigStop = State(initialValue: Double(progress.frontier))
        _isShowingRecord = State(initialValue: showsRecord)
        // Nothing but the camera opens with the card already up, and a world that charges
        // nothing for its last stop has no card to open with at all.
        let waiting = showsTollNotice ? progress.tolledStop : nil
        _tollNotice = State(
            initialValue: waiting.map { stop in
                TollNotice(
                    boss: progress.world[stop].level.name,
                    have: progress.totalStars,
                    need: progress.world[stop].starToll
                )
            }
        )
    }

    private var world: WorldMap { progress.world }
    private var theme: WorldTheme { game.theme }
    /// The one light this trail is ever drawn in. The map used to fall to dusk with the
    /// phone; now only the title screen does.
    private var colors: GamePalette.Pasture { theme.day }
    /// How much of the trail is the player's, which is as far as the pig has ever stood
    /// — walking back down to an old level does not shut the meadow behind you.
    private var opened: Double { max(pigStop, Double(progress.frontier)) }
    /// Whether the free game's clock runs on this trail at all: it does for a player who has
    /// not paid, on every world but the meadow, and for nobody who has.
    private var isRationed: Bool { !fullGame.isUnlocked && !game.isFree }
    /// When the next free level on this trail is due, or nothing while none is owed — because
    /// the clock has stopped, or because it never ran here.
    private var nextRelease: Date? { isRationed ? ration.nextRelease(now: now) : nil }

    var body: some View {
        GeometryReader { proxy in
            let trail = WorldTrail(map: world, width: proxy.size.width)

            ScrollViewReader { scroller in
                ScrollView(.vertical) {
                    meadow(trail: trail)
                        .frame(width: proxy.size.width, height: trail.height)
                }
                .scrollIndicators(.hidden)
                .defaultScrollAnchor(.bottom)
                .onChange(of: scrollOrder) { _, order in
                    guard let order else { return }
                    obey(order, with: scroller)
                }
                .task { await arrive() }
                .onChange(of: playing) { _, level in
                    guard level == nil else { return }
                    // Three steps rather than one, and in this order: the walk is skipped
                    // when the pig is already standing where the world has got to, which is
                    // exactly what beating the last level looks like — and that is when one
                    // of the two things after it is owed. A world finished gets its send-off;
                    // a world whose boss is still unpaid for gets told so.
                    Task {
                        await follow()
                        await raiseTheToll()
                        await sendOff()
                    }
                }
            }
        }
        .background(colors.ground)
        .staysInDaylight()
        .safeAreaInset(edge: .top, spacing: 0) { banner }
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(item: $playing) { index in
            // No clock on the meadow: a level there is worth going back to and taking
            // apart, and a clock over that would only ask the player to hurry.
            PuzzleView(
                game: board(at: index),
                treatSkin: theme.treats,
                skin: theme.field,
                day: theme.day,
                chrome: theme.chrome,
                trail: (world: world.name, stop: index)
            ) { verdict, _, fences in
                let wasHeld = progress.isTheWorldHeld
                progress.record(verdict, fences: fences, for: world[index].id)
                // The end of the funnel, and the rarest thing the game has to say about
                // anybody: every pen in a world held. Counted on the pen that does it
                // rather than on the map noticing, so it is one signal and not one per
                // visit afterwards.
                if !wasHeld, progress.isTheWorldHeld {
                    Analytics.record(
                        .worldHeld(
                            world.name,
                            stars: progress.totalStars,
                            of: world.starTotal
                        )
                    )
                }
            }
        }
        .fullScreenCover(item: $barnOpen) { rack in
            DressingBarnView(rack: rack)
                .onAppear {
                    switch rack {
                    case .outfits:
                        Analytics.record(.dressingBarnOpened(from: DressingBarn.Door.map.rawValue))
                    case .companions:
                        Analytics.record(.woodlandBarnOpened(from: DressingBarn.Door.map.rawValue))
                    }
                }
        }
        .fullScreenCover(item: $briefing, onDismiss: { openTheBriefedLevel() }) { waiting in
            CutSceneView(waiting.film) { endBriefing(waiting) }
        }
        .fullScreenCover(item: $farewellFilm, onDismiss: { leaveForTheUniverse() }) { film in
            CutSceneView(film) { endFarewell(film) }
        }
        .sheet(item: $tollNotice) { notice in
            TollNoticeView(notice: notice)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $isShowingRecord) {
            WorldRecordView(
                record: WorldRecord(
                    world: world,
                    stars: progress.bestStars,
                    bestPens: progress.bestPens
                ),
                landmark: colors.cover.landmark
            )
        }
        .sheet(isPresented: $isOffering) {
            FullGameOffer(fullGame: fullGame, source: .trail, wait: wait, nudge: nudge)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        // The clock is read afresh whenever the map comes back — from a puzzle, or from the
        // phone's pocket — and kept by a task of its own in between, so a stop shut on the
        // free game's day opens on the map the moment the day is up.
        .onAppear { now = Date() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { now = Date() }
        }
        .task(id: nextRelease) { await keepTheClock() }
    }

    /// The board a stop opens on: bare mud, with the best pen ever won there remembered
    /// behind it when there is one.
    ///
    /// A trail stop is not picked up where it was left the way a daily is — the fencing
    /// goes back in the shed every time, since taking a level apart from nothing is the
    /// whole of playing it again. What does come back is the mark to beat: the tally is up
    /// from the off with the score and the stars already won there, and *Put it back* can
    /// stand the whole wall again for a player who only wanted another look at it.
    private func board(at index: Int) -> PuzzleGame {
        let node = world[index]
        return board(for: node.level)
    }

    private func board(for level: PuzzleLevel) -> PuzzleGame {
        let game = PuzzleGame(level: level)
        if let fences = progress.submittedFences(for: level.id) {
            game.rememberSubmittedPen(fences)
        }
        return game
    }

    // MARK: - The world

    private func meadow(trail: WorldTrail) -> some View {
        ZStack(alignment: .topLeading) {
            WorldMapScene(trail: trail, colors: colors)
            landmark(trail: trail)
            ribbon(trail: trail)
            haze(trail: trail)
            signposts(trail: trail)
            pig(trail: trail)
        }
    }

    /// The trail itself: the whole of it worn faintly into the grass, and the part the
    /// player has opened up laid over the top as proper trodden path.
    private func ribbon(trail: WorldTrail) -> some View {
        ZStack {
            TrailPath(walked: Double(world.count - 1), trail: trail)
                .stroke(
                    GamePalette.mud.opacity(0.28),
                    style: StrokeStyle(lineWidth: 16, lineCap: .round)
                )

            TrailPath(walked: opened, trail: trail)
                .stroke(
                    GamePalette.mudSpeckle.opacity(0.4),
                    style: StrokeStyle(lineWidth: 26, lineCap: .round)
                )

            TrailPath(walked: opened, trail: trail)
                .stroke(GamePalette.mud, style: StrokeStyle(lineWidth: 21, lineCap: .round))

            TrailPath(walked: opened, trail: trail)
                .stroke(
                    GamePalette.cream.opacity(0.3),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [5, 11])
                )

            lanes(trail: trail)
        }
        .allowsHitTesting(false)
    }

    /// The paths to the doors off the trail, drawn narrower than it is: a way nobody has to take
    /// should not look like the way on. Each is worn faintly into the grass from the off, so a
    /// player can see there is something off to one side before they have earned it, and laid
    /// over as proper trodden path once the stop beside it has been penned.
    private func lanes(trail: WorldTrail) -> some View {
        ForEach(world.spurs) { spur in
            let lane = trail.lane(to: spur).path

            ZStack {
                lane.stroke(
                    GamePalette.mud.opacity(0.24),
                    style: StrokeStyle(lineWidth: 11, lineCap: .round)
                )

                if progress.isOpen(spur) {
                    lane.stroke(
                        GamePalette.mudSpeckle.opacity(0.4),
                        style: StrokeStyle(lineWidth: 17, lineCap: .round)
                    )
                    lane.stroke(GamePalette.mud, style: StrokeStyle(lineWidth: 13, lineCap: .round))
                    lane.stroke(
                        GamePalette.cream.opacity(0.3),
                        style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 9])
                    )
                }
            }
        }
    }

    /// Morning mist over the part of the meadow that has not been earned yet. It lifts
    /// as the pig walks, so what is coming can always be seen — just not clearly.
    private func haze(trail: WorldTrail) -> some View {
        let mist = colors.isNight ? colors.skyTop : colors.skyHorizon
        return VStack(spacing: 0) {
            LinearGradient(
                stops: [
                    Gradient.Stop(color: mist.opacity(0.46), location: 0),
                    Gradient.Stop(color: mist.opacity(0.4), location: 0.55),
                    Gradient.Stop(color: mist.opacity(0), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: max(trail.point(at: opened).y - 104, 0))

            Spacer(minLength: 0)
        }
        .allowsHitTesting(false)
    }

    private func signposts(trail: WorldTrail) -> some View {
        // The stops first and the doors after, in the same order the layout below is handed
        // their places — one list of points, one list of signs, and the two read off together.
        TrailLayout(
            stops: (0..<world.count).map { trail.point(of: $0) }
                + world.spurs.map { trail.point(of: $0) }
        ) {
            ForEach(Array(0..<world.count), id: \.self) { index in
                Button {
                    visit(index)
                } label: {
                    LevelSignpost(
                        sign: .stop(index + 1),
                        name: world[index].level.name,
                        stars: progress.stars(at: index),
                        standing: standing(at: index),
                        hasTheBestPen: progress.hasTheBestPen(at: index),
                        celebrating: unveiled == index
                    )
                }
                .buttonStyle(SignpostButtonStyle())
                // A boss shut behind a toll is tappable even where the stars have not opened
                // it — the tap is what raises the notice again. Only stops that are neither
                // open nor waiting on stars are dead to the touch.
                .disabled(!progress.isUnlocked(index) && progress.isTollPaid(index))
                .id(index)
            }

            ForEach(world.spurs) { spur in
                Button {
                    openTheBarn(spur)
                } label: {
                    LevelSignpost(
                        sign: .door(spur.mark),
                        name: spur.name,
                        stars: 0,
                        standing: progress.isOpen(spur) ? .open : .shut
                    )
                }
                .buttonStyle(SignpostButtonStyle())
                .disabled(!progress.isOpen(spur))
                .id(spur.id)
            }
        }
    }

    /// The thing standing at the foot of the trail, made tappable: the barn in the meadow,
    /// the cairn on the mountain, the clocktower in the city.
    ///
    /// The landmark is painted into `WorldMapScene`, which is one `Canvas` with no gestures
    /// in it, so what stands here is the tap and nothing else — a square of clear over the
    /// stones, in the same place `WorldTrail` tells the scene to paint them. Keeping the art
    /// where it is matters: the scenery around it is scattered by seed and already knows to
    /// leave the landmark room, and lifting the drawing out into a view would mean two things
    /// that both think they own that patch of ground.
    ///
    /// It sits under the signposts in the stack, so a stop that ever comes to stand over the
    /// landmark keeps the tap. A level is always the more important of the two.
    private func landmark(trail: WorldTrail) -> some View {
        Button {
            openTheRecord()
        } label: {
            Color.clear
                .frame(width: WorldTrail.landmark, height: WorldTrail.landmark)
                .contentShape(Rectangle())
        }
        .buttonStyle(SignpostButtonStyle())
        .position(trail.landmarkStand)
        .accessibilityLabel("\(world.name): your record")
        .accessibilityHint("How this world has gone for you, and for everybody else")
    }

    private func pig(trail: WorldTrail) -> some View {
        DressedAnimal(animal: .pig, size: 36, outfit: wardrobe.outfit, companion: wardrobe.companion)
            .shadow(color: .black.opacity(0.3), radius: 4, y: 4)
            .modifier(TrailWalk(walked: pigStop, trail: trail))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Where the free game's ration stands on a stop, before the stars are asked: free on a
    /// bought game and on the meadow, and otherwise whatever the ration says. A stop the
    /// trail has not reached is never asked about — the stars shut it first.
    private func rationStanding(at index: Int) -> LevelRation.Standing {
        guard isRationed else { return .free }
        return ration.standing(of: world[index].id, isCleared: progress.isCleared(index), now: now)
    }

    private func standing(at index: Int) -> LevelSignpost.Standing {
        if progress.isCleared(index) { return .cleared }
        if progress.isUnlocked(index) {
            // The stars have opened it; the one thing that can still shut it is the free
            // game's clock, and then the sign says how long is left on the day.
            if case .waiting(let due) = rationStanding(at: index) {
                return .rationed(wait: LevelWait(until: due, now: now))
            }
            return .open
        }
        if !progress.isTollPaid(index) {
            // Shown from the off, before the trail has even got there: a boss the player
            // can see the price of — and how close they are to it — is one worth going back
            // down the trail for.
            return .tolled(have: progress.totalStars, need: world[index].starToll)
        }
        return .shut
    }

    // MARK: - The banner across the top

    private var banner: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .black))
                    .foregroundStyle(GamePalette.post)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(GamePalette.cream))
            }
            .accessibilityLabel("Back to the title screen")

            VStack(alignment: .leading, spacing: 0) {
                Text(world.name)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                Text("\(progress.clearedCount) of \(world.count) puzzles solved")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(0.85)
            }
            // Painted lettering on the glaze, the same white the star tally beside it wears,
            // so the whole banner reads as one line of signwriting across the bar.
            .foregroundStyle(GamePalette.cream)

            Spacer(minLength: 0)

            HStack(spacing: 4) {
                Image(systemName: "star.fill")
                    .foregroundStyle(GamePalette.pen)
                Text(verbatim: "\(progress.totalStars)/\(world.starTotal)")
                    .foregroundStyle(GamePalette.cream)
                    .monospacedDigit()
            }
            .font(.system(size: 14, weight: .heavy, design: .rounded))
            .padding(.vertical, 6)
            .padding(.horizontal, 11)
            .background(Capsule().fill(.black.opacity(0.22)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(progress.totalStars) of \(world.starTotal) stars earned")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background {
            // The same glaze the boards down this trail wear across the top — this world's
            // own paint — so the map and the puzzles it opens read as rooms of one building
            // and every world's building is painted differently.
            LinearGradient(
                colors: [theme.chrome.paint, theme.chrome.paintShade],
                startPoint: .top,
                endPoint: .bottom
            )
            .overlay(alignment: .bottom) {
                Rectangle().fill(.black.opacity(0.25)).frame(height: 2)
            }
            .ignoresSafeArea(edges: .top)
        }
    }

    // MARK: - Walking the trail

    /// Opens a level. If the pig is standing somewhere else — the player has gone back
    /// down the trail for a level they have already beaten — it trots over there first,
    /// so the map never cuts to a puzzle the pig is not standing at.
    private func visit(_ index: Int) {
        guard !walking else { return }

        // A boss whose stars are not in opens the notice rather than its board — checked
        // before the progress gate, since a toll unpaid is one the player has not yet
        // earned their way past and would otherwise be turned away from. Same card the map
        // puts up on its own when the trail runs out under one; raised again here so a
        // player who dismissed it can ask for it back.
        if !progress.isUnlocked(index) {
            guard !progress.isTollPaid(index) else { return }
            Haptics.tap(.medium)
            Sounds.play(.press)
            tollNotice = TollNotice(
                boss: world[index].level.name,
                have: progress.totalStars,
                need: world[index].starToll
            )
            return
        }

        switch rationStanding(at: index) {
        case .waiting(let due):
            // A tap on a trail that meets the wall: a stop the stars have opened and
            // the free game's day has not. The offer says how long the wait is and what
            // buying the game does about it, raised on the very stop the player reached for.
            Haptics.tap(.medium)
            wait = LevelWait(until: due, now: now)
            // The wait is also the moment a reminder for the end of it is worth offering —
            // the one moment the player has a reason to want it — so the offer carries one,
            // built from this stop's own due time: the sheet never says how long the wait is
            // without offering to say when it is over.
            nudge = ration
                .levelWaiting(
                    at: world[index].id,
                    in: game,
                    isCleared: progress.isCleared(index),
                    isBought: fullGame.isUnlocked,
                    now: now
                )
                .map { LevelNudge(reminder: .shared, daily: DailyProgress(), level: $0) }
            Analytics.record(.offerShown(from: FullGameOfferSource.trail.rawValue))
            isOffering = true
            return
        case .ready:
            // Today's free level, taken on the tap that opens it. It is the player's from
            // here on — walked back down to as often as they like — and the day's clock
            // starts on the next.
            ration.release(world[index].id, now: now)
            Analytics.record(.levelReleased(world[index].level, world: world.name, stop: index))
        case .free:
            break
        }
        Haptics.tap(.medium)
        Sounds.play(.press)

        Task {
            await walk(to: Double(index), secondsPerStop: 0.3)
            frontierWhenOpened = progress.frontier
            starsWhenOpened = progress.totalStars
            // The boss's trail as it stood before this level: held already means any star
            // won here is a bettering, not the arrival that first runs the trail out.
            if let toll = progress.tolledStop {
                trailBelowHeldWhenOpened = progress.isEverythingBelowHeld(toll)
            } else {
                trailBelowHeldWhenOpened = false
            }

            // A map with something to say about itself says it before the board comes up,
            // not over the top of one.
            if let spec = progress.briefingDue(forLevelAt: index, in: game) {
                briefing = Briefing(stop: index, film: spec.raise())
            } else {
                playing = index
            }
        }
    }

    /// Opens the barn behind a door. There is nothing between the sign and the barn — no board,
    /// no walk, no waiting on the pig to get there — because a barn is not a stop on the way
    /// anywhere and a player who taps it has asked for exactly one thing. Which barn is the
    /// door's to say.
    private func openTheBarn(_ spur: WorldSpur) {
        guard progress.isOpen(spur) else { return }
        Haptics.tap(.medium)
        Sounds.play(.press)
        barnOpen = spur.rack
    }

    /// The landmark tapped. Nothing is ever shut here — a player who has held nothing yet is
    /// shown an empty record, which is a truthful thing to be shown and a better greeting than
    /// a dead patch of scenery.
    private func openTheRecord() {
        Haptics.tap(.light)
        Sounds.play(.press)
        Analytics.record(
            .recordOpened(world.name, solved: progress.clearedCount, of: world.count)
        )
        isShowingRecord = true
    }

    /// The briefing is over, watched or skipped. It has had its one showing either way.
    private func endBriefing(_ waiting: Briefing) {
        progress.markPlayed(sceneKey: waiting.film.key)
        briefedStop = waiting.stop
        briefing = nil
    }

    /// Called as the briefing comes down, which is when the board it was about opens.
    private func openTheBriefedLevel() {
        guard let stop = briefedStop else { return }
        briefedStop = nil
        playing = stop
    }

    /// The film that sees a player off a world they have finished. It waits for the puzzle
    /// screen to slide away and for the pig to settle, so it lands on a map at rest rather
    /// than cutting over the top of one still moving.
    private func sendOff() async {
        guard let spec = game.farewell, progress.isFarewellDue(key: spec.key) else { return }
        try? await Task.sleep(for: .milliseconds(650))
        farewellFilm = spec.raise()
    }

    private func endFarewell(_ film: CutScene) {
        progress.markPlayed(sceneKey: film.key)
        farewellFilm = nil
    }

    /// Once the send-off has come down, the world hands on to the universe map — where the
    /// world just held now reads as held, and the next one has lit up. Opened from the title
    /// (the meadow, before the universe has been revealed), that hand-off is a callback that
    /// swaps the trail for the cosmic map; opened from the universe itself, dismiss is enough.
    private func leaveForTheUniverse() {
        if let onWorldHeld {
            onWorldHeld()
        } else {
            dismiss()
        }
    }

    /// The word owed to a player who has just run the trail out under a boss they cannot pay
    /// for: what it is asking, what they hold against it, and where the rest of it is to be
    /// won. Raised on that first arrival only — going back to better old pens while still
    /// short does not put the card up again; tapping the boss does.
    ///
    /// Raised after the walk and on the same beat the send-off would take, so it lands on a
    /// map at rest rather than over the top of a puzzle screen still sliding away. The two
    /// never both go up: a world with every pen in it held has paid its toll long since.
    private func raiseTheToll() async {
        guard let stop = progress.tolledStop else { return }
        guard let notice = TollNotice.afterALevel(
            boss: world[stop].level.name,
            toll: world[stop].starToll,
            starsBefore: starsWhenOpened,
            starsNow: progress.totalStars,
            isTheTrailBelowHeld: progress.isEverythingBelowHeld(stop),
            wasTheTrailBelowHeld: trailBelowHeldWhenOpened
        ) else { return }

        // Counted where it is raised rather than where it is read: how many players run the
        // trail out and cannot get in is the one question the top of a world asks.
        Analytics.record(.tollShort(world.name, stars: notice.have, of: notice.need))

        try? await Task.sleep(for: .milliseconds(650))
        tollNotice = notice
    }

    /// Walks the pig on once a puzzle has been played and put away — but only if playing it
    /// opened new ground. This is what a player sees for beating a level: the pig sets off
    /// up a trail that was not there a moment ago, and the mist pulls back off the next stop.
    ///
    /// A replay of a level already beaten opens nothing, so the pig stays at the signpost
    /// the player walked it down to. Being dragged back up the trail every time you go back
    /// for a better rating would undo the walk you just asked for.
    private func follow() async {
        let onwards = WalkAfterALevel(
            standingAt: pigStop,
            frontierBefore: frontierWhenOpened,
            frontierNow: progress.frontier
        )
        guard let stop = onwards.destination else { return }

        // Let the puzzle screen finish sliding away first, so the walk is not missed.
        try? await Task.sleep(for: .milliseconds(520))
        await walk(to: stop, secondsPerStop: 0.9)
        celebrate(Int(stop))
    }

    private func walk(to stop: Double, secondsPerStop: Double) async {
        let steps = abs(stop - pigStop)
        guard steps > 0.01 else { return }

        guard !reduceMotion else {
            pigStop = stop
            scroll(to: Int(stop.rounded()), over: 0)
            return
        }

        walking = true
        let seconds = min(secondsPerStop * steps, 1.8)
        scroll(to: Int(stop.rounded()), over: seconds)
        withAnimation(.easeInOut(duration: seconds)) { pigStop = stop }
        try? await Task.sleep(for: .seconds(seconds))
        walking = false
    }

    /// The signpost the pig has just walked up to takes a bow — unless the free game's clock
    /// is still on it, in which case the pig arrives, the buzz says a pen was held, and the
    /// sign stays put: a lock bouncing to be played would be promising something it cannot
    /// give until tomorrow.
    private func celebrate(_ index: Int) {
        guard progress.isUnlocked(index), !progress.isCleared(index) else { return }
        Haptics.buzz(.success)
        Sounds.play(.callout)

        guard !reduceMotion else { return }
        if case .waiting = rationStanding(at: index) { return }
        withAnimation(.spring(duration: 0.45, bounce: 0.55)) { unveiled = index }
        Task {
            try? await Task.sleep(for: .milliseconds(750))
            withAnimation(.spring(duration: 0.4, bounce: 0.3)) { unveiled = nil }
        }
    }

    // MARK: - The free game's clock

    /// Keeps `now` moving while a stop on this trail is waiting on the day: a minute at a
    /// time, so the count on its sign is never far out, and once more the moment the day
    /// is up, so the lock comes off without the player having to leave and come back.
    /// Nothing at all on a bought game, on the meadow, or with no level waiting.
    private func keepTheClock() async {
        while !Task.isCancelled, let due = nextRelease {
            let remaining = due.timeIntervalSince(Date())
            if remaining > 0 {
                try? await Task.sleep(for: .seconds(min(remaining, 60)))
            }
            guard !Task.isCancelled else { return }
            now = Date()
        }
    }

    // MARK: - Coming and going

    /// Brings the pig into view when the map opens. A world already part-way through runs
    /// up the trail from the barn, which says where the player is and how far there is to go.
    ///
    /// Only ever once: coming back from a puzzle puts the map on screen again, and the map
    /// there is already the one the player left — scrolled to wherever they walked the pig.
    /// Running up the trail a second time would haul the view off to the furthest stop while
    /// the pig stood at the old level the player went back for.
    private func arrive() async {
        let arrival = MapArrival(pigStop: pigStop, alreadyArrived: arrived)
        arrived = true
        guard let stop = arrival.stop else { return }

        guard !reduceMotion else {
            scroll(to: stop, over: 0)
            return
        }
        try? await Task.sleep(for: .milliseconds(300))
        scroll(to: stop, over: 0.9)
    }

    /// Leaves the scroller a note to bring a stop into view.
    ///
    /// The proxy that does the scrolling only exists inside the scroll view's own builder
    /// and cannot be carried into the tasks that walk the pig, so the walk writes down
    /// where it is going and the scroll view reads it off.
    private func scroll(to stop: Int, over seconds: Double) {
        ordersGiven += 1
        scrollOrder = ScrollOrder(stop: stop, seconds: seconds, number: ordersGiven)
    }

    private func obey(_ order: ScrollOrder, with scroller: ScrollViewProxy) {
        guard order.seconds > 0 else {
            scroller.scrollTo(order.stop, anchor: .center)
            return
        }
        withAnimation(.easeInOut(duration: order.seconds)) {
            scroller.scrollTo(order.stop, anchor: .center)
        }
    }
}

/// Where the pig goes when a level has been played and put away.
///
/// The map only ever moves the pig on its own for new ground. Beating the level the trail
/// had got to opens the next stop, and the pig walks up to it; so does a star won anywhere
/// on the trail that finally pays a boss its toll, since that opens a stop too.
///
/// Everything else leaves the pig where the player put it. Going back down the trail for a
/// better rating on a level already beaten opens nothing, and neither does a run at a level
/// that got away — in both cases the player chose that signpost, walked the pig to it, and
/// is left standing at it, free to have another go or to pick where to go next themselves.
struct WalkAfterALevel {
    private let standingTolerance = 0.01

    /// Where the pig is standing, which is the level just played.
    let standingAt: Double
    /// How far the world had been opened when that level was started.
    let frontierBefore: Int
    /// How far it is open now.
    let frontierNow: Int

    /// Whether playing the level opened new ground.
    var openedNewGround: Bool { frontierNow > frontierBefore }

    /// The stop to walk to, or nothing at all if the pig is staying where it is.
    var destination: Double? {
        guard openedNewGround, abs(Double(frontierNow) - standingAt) > standingTolerance else { return nil }
        return Double(frontierNow)
    }
}

/// What the map looks at when it comes on screen.
///
/// The first time, it runs up the trail to the pig, wherever the pig is standing — which on
/// a world picked up part-way through is the furthest stop reached, and on a fresh one is the
/// barn the map already opens on.
///
/// Every time after that the map is coming back from a puzzle rather than opening, and it
/// keeps the view the player left. The walk after a level does any scrolling that is owed,
/// and a replay of an old level owes none: the pig stays at the signpost the player walked it
/// down to, so the map has to stay there with it.
struct MapArrival {
    /// Where the pig is standing as the map comes on screen.
    let pigStop: Double
    /// Whether the map has been on screen before.
    let alreadyArrived: Bool

    /// The stop to bring into view, or nothing at all if the map stays as it is.
    var stop: Int? {
        guard !alreadyArrived else { return nil }
        let stop = Int(pigStop.rounded())
        // The map opens at the bottom of the trail, so the barn is already in view.
        guard stop > 0 else { return nil }
        return stop
    }
}

/// A level waiting behind the film that sets it up — whichever kind of film its world keeps.
private struct Briefing: Identifiable {
    let stop: Int
    let film: CutScene

    var id: Int { stop }
}

/// A stop to bring into view, and how long the map has to get there.
private struct ScrollOrder: Equatable {
    let stop: Int
    let seconds: Double
    /// Two orders to the same stop are still two orders.
    let number: Int
}

/// Stands each signpost on its own stop.
///
/// A layout rather than `.position`, because a positioned view fills the space it is
/// given and the scroller would have nothing to scroll a stop into view *by*. Laid out
/// properly, every signpost has a frame of its own and the map can be told to go to one.
private struct TrailLayout: Layout {
    let stops: [CGPoint]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        for (index, subview) in subviews.enumerated() where index < stops.count {
            subview.place(
                at: CGPoint(x: bounds.minX + stops[index].x, y: bounds.minY + stops[index].y),
                anchor: .center,
                proposal: .unspecified
            )
        }
    }
}

/// The trail, drawn as far as it has been opened. Animating the length is what makes the
/// path grow out ahead of the pig as it walks rather than snap into place all at once.
private struct TrailPath: Shape {
    var walked: Double
    let trail: WorldTrail

    var animatableData: Double {
        get { walked }
        set { walked = newValue }
    }

    func path(in rect: CGRect) -> Path {
        trail.path(upTo: walked)
    }
}

/// Carries the pig along the trail, hopping twice for every stop it walks. The hop falls
/// to nothing at a whole number of stops, so a pig that has arrived is standing still.
private struct TrailWalk: GeometryEffect {
    var walked: Double
    let trail: WorldTrail
    /// Where the pig stands next to the trail, so it never covers a signpost.
    var stance = CGSize(width: -34, height: 14)

    var animatableData: Double {
        get { walked }
        set { walked = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let spot = trail.point(at: walked)
        let hop = CGFloat(abs(sin(walked * 2 * .pi))) * 13
        return ProjectionTransform(
            CGAffineTransform(
                translationX: spot.x + stance.width - size.width / 2,
                y: spot.y + stance.height - size.height / 2 - hop
            )
        )
    }
}

#Preview {
    NavigationStack {
        WorldMapView(progress: .partWayThrough())
    }
}

#Preview("Free game, level due tomorrow") {
    // The thicket as a player who has not paid finds it the morning after their first day
    // in it: two stops held, and the third under a lock with the rest of the day on it.
    NavigationStack {
        WorldMapView(
            world: .thornwoodThicket,
            progress: .partWayThrough(world: .thornwoodThicket),
            fullGame: .locked(),
            ration: .partWayThrough(world: .thornwoodThicket)
        )
    }
}

#Preview("Free game, level ready") {
    // The same trail a day later: the clock has stopped and the third stop is open, the
    // ring on it the only thing on the map that moves.
    NavigationStack {
        WorldMapView(
            world: .thornwoodThicket,
            progress: .partWayThrough(world: .thornwoodThicket),
            fullGame: .locked(),
            ration: .partWayThrough(world: .thornwoodThicket, hoursAgo: 30)
        )
    }
}

#Preview("Stopped at the toll") {
    NavigationStack {
        WorldMapView(progress: .stoppedAtTheToll(), showsTollNotice: true)
    }
}

/// The fork: the orchard penned, the trail climbing on past it, and the dressing barn standing
/// open off to one side.
#Preview("The barn off the orchard") {
    NavigationStack {
        WorldMapView(progress: .atTheBarn())
    }
}

/// The thicket's fork: the fairy ring penned, and the woodland barn standing open off to the
/// east of it.
#Preview("The barn off the fairy ring") {
    NavigationStack {
        WorldMapView(
            world: .thornwoodThicket,
            progress: .atTheWoodlandBarn(),
            fullGame: .unlocked()
        )
    }
}
