import Foundation
import StoreKit
import SwiftUI

@main
struct PigpenApp: App {
    /// The ear on the game's own reminders, installed at launch because a tap on one is
    /// handed over before any screen is up to hear it. It writes the morning down; the
    /// title screen opens it.
    @UIApplicationDelegateAdaptor(ReminderTapListener.self) private var reminderTaps

    /// CI launches the app with one of the arguments in `Photograph` below, or one of the
    /// film arguments in `stills`, so the pull request screenshots can show the boards, the
    /// universe map, each world's trail, the dressing barn beside the meadow's orchard and a
    /// pig wearing what she found in it, the practice pen, the daily puzzle and its archive,
    /// the settings sheet, the offer of a daily reminder and every shot of every cut scene
    /// rather than only the title screen.
    ///
    /// The arguments themselves are not listed here any more. They were, and the list went
    /// out of date the way a list written down twice always does.
    ///
    /// The daily screens are opened on a fixed square of the calendar rather than on
    /// whatever day the runner is having, so the archive shows the same month of finished
    /// and shut days every time, and the clock over the board is handed over already stopped.
    /// The world and the plain board are shown part-way through, since an untouched world
    /// has nothing on it yet and an untouched field has no fencing and not a control on it
    /// lit. `-beaten` is the same first level opened again by somebody who has already held
    /// it: bare mud, and the tally up before a piece is laid with the score they took last
    /// time, the stars it was worth, and the trophy offering the whole wall back. The next
    /// two boards are the ones with something lying on the ground: the
    /// orchard with its best pen closed, where an apple inside the pen and an apple under
    /// the fencing sit side by side, and Sour Ground with a pen holding one of each, where
    /// the apple and the skull cancel out. `-boss` is the meadow's last level, where a
    /// stag stands on the far shore of the mere and the best pen holds both animals in two
    /// enclosures at once. Settings opens over a world part-way through as well, and one
    /// held in memory: the clear button then has something to clear, and nothing saved on
    /// the device to take with it. Every shot of the title screen is handed a rating prompt
    /// held in memory for the same reason turned the other way round: these open onto a
    /// player with a world held and a fortnight of days behind them, which is the very
    /// standing the prompt watches for, and Apple's prompt cannot be asked to keep out of a
    /// photograph once it is up.
    ///
    /// The films are shot a moment at a time rather than played, since a screenshot of
    /// something on a clock is a screenshot of whenever the runner happened to get round to
    /// it. Each film argument stops one of them on one of its shots, so the same frame
    /// comes out of every run.
    private let launch = ProcessInfo.processInfo.arguments

    /// The square of the calendar the daily screens are photographed on. A day well into a
    /// month, so the archive has held days behind it and shut ones ahead of it in the same
    /// picture, and a Wednesday, so the board is one of the middling ones.
    private static let photographed = DailyDate(year: 2026, month: 4, day: 22)

    /// Where each shot of each film is stopped for its photograph: far enough into the
    /// shot that the camera has moved and the caption is fully up, and far enough from
    /// either end of it that a line rewritten a word longer does not photograph a shot
    /// with half its type still fading. `CutSceneTests` pins every one of them to the
    /// middle of the shot it belongs to, so a script edit that walks a still off its shot
    /// fails there rather than in a screenshot nobody looks at twice.
    static let stills: [(argument: String, scene: CutScene.Name, seconds: TimeInterval)] = [
        ("-opening", .opening, 1.9),
        ("-opening-gate", .opening, 12.2),
        ("-opening-welcome", .opening, 20.6),
        ("-opening-treats", .opening, 30.7),
        ("-opening-close", .opening, 36.6),
        ("-mere", .stagMere, 2.4),
        ("-mere-resident", .stagMere, 9.1),
        ("-mere-both", .stagMere, 15.0),
        ("-held-penned", .theMeadowHeld, 1.9),
        ("-held-forest", .theMeadowHeld, 10.1),
        ("-held-away", .theMeadowHeld, 15.0),
        ("-thicket", .thornwoodOpening, 1.9),
        ("-thicket-treats", .thornwoodOpening, 11.9),
        ("-thicket-path", .thornwoodOpening, 20.1),
        ("-hollow", .boarHollow, 1.9),
        ("-hollow-apart", .boarHollow, 5.9),
        ("-hollow-pens", .boarHollow, 10.3),
        ("-thicket-held", .thornwoodHeld, 1.9),
        ("-thicket-mountain", .thornwoodHeld, 12.5),
        ("-thicket-volcano", .thornwoodHeld, 17.4),
        ("-peak-open-1", .emberpeakOpening, 1.9),
        ("-peak-open-2", .emberpeakOpening, 9.9),
        ("-peak-open-3", .emberpeakOpening, 18.3),
        ("-peak-boss-1", .wyrmCaldera, 2.7),
        ("-peak-boss-2", .wyrmCaldera, 10.0),
        ("-peak-boss-3", .wyrmCaldera, 18.5),
        ("-peak-held-1", .emberpeakHeld, 1.9),
        ("-peak-held-2", .emberpeakHeld, 8.6),
        ("-peak-held-3", .emberpeakHeld, 12.6),
        ("-city-open-1", .cogsworthOpening, 1.9),
        ("-city-open-2", .cogsworthOpening, 12.4),
        ("-city-open-3", .cogsworthOpening, 19.9),
        ("-city-boss-1", .ratKingWharf, 2.3),
        ("-city-boss-2", .ratKingWharf, 8.4),
        ("-city-boss-3", .ratKingWharf, 14.7),
        ("-city-held-1", .cogsworthHeld, 1.9),
        ("-city-held-2", .cogsworthHeld, 10.5),
        ("-city-held-3", .cogsworthHeld, 14.8),
        ("-reach-open-1", .starfallOpening, 1.9),
        ("-reach-open-2", .starfallOpening, 14.0),
        ("-reach-open-3", .starfallOpening, 19.3),
        ("-reach-boss-1", .visitorCrater, 2.2),
        ("-reach-boss-2", .visitorCrater, 6.2),
        ("-reach-boss-3", .visitorCrater, 14.5),
        ("-reach-held-1", .starfallHeld, 1.9),
        ("-reach-held-2", .starfallHeld, 12.1),
        ("-reach-held-3", .starfallHeld, 15.7),
        ("-cave-open-1", .gloamdeepOpening, 1.9),
        ("-cave-open-2", .gloamdeepOpening, 14.0),
        ("-cave-open-3", .gloamdeepOpening, 17.8),
        ("-cave-boss-1", .theRoost, 2.3),
        ("-cave-boss-2", .theRoost, 8.0),
        ("-cave-boss-3", .theRoost, 18.7),
        ("-cave-held-1", .gloamdeepHeld, 1.9),
        ("-cave-held-2", .gloamdeepHeld, 9.8),
        ("-cave-held-3", .gloamdeepHeld, 13.6),
        ("-fair-open-1", .lanternOpening, 9.2),
        ("-fair-open-2", .lanternOpening, 12.9),
        ("-fair-open-3", .lanternOpening, 20.2),
        ("-fair-boss-1", .theCenterRing, 1.9),
        ("-fair-boss-2", .theCenterRing, 8.4),
        ("-fair-boss-3", .theCenterRing, 12.5),
        ("-fair-held-1", .lanternHeld, 1.9),
        ("-fair-held-2", .lanternHeld, 12.1),
        ("-fair-held-3", .lanternHeld, 17.0),
        ("-dune-open-1", .duneOpening, 9.1),
        ("-dune-open-2", .duneOpening, 15.4),
        ("-dune-open-3", .duneOpening, 21.1),
        ("-dune-boss-1", .scorpionFlats, 2.4),
        ("-dune-boss-2", .scorpionFlats, 6.4),
        ("-dune-boss-3", .scorpionFlats, 15.6),
        ("-dune-held-1", .duneHeld, 1.9),
        ("-dune-held-2", .duneHeld, 8.3),
        ("-dune-held-3", .duneHeld, 12.5),
        ("-cove-open-1", .tidepoolOpening, 1.9),
        ("-cove-open-2", .tidepoolOpening, 14.0),
        ("-cove-open-3", .tidepoolOpening, 17.5),
        ("-cove-boss-1", .theCrabPool, 3.2),
        ("-cove-boss-2", .theCrabPool, 10.0),
        ("-cove-boss-3", .theCrabPool, 15.6),
        ("-cove-held-1", .tidepoolHeld, 1.9),
        ("-cove-held-2", .tidepoolHeld, 11.0),
        ("-cove-held-3", .tidepoolHeld, 16.4),
        ("-ice-open-1", .frostwhiskerOpening, 9.0),
        ("-ice-open-2", .frostwhiskerOpening, 15.1),
        ("-ice-open-3", .frostwhiskerOpening, 19.7),
        ("-ice-boss-1", .theHaulout, 2.4),
        ("-ice-boss-2", .theHaulout, 6.0),
        ("-ice-boss-3", .theHaulout, 16.3),
        ("-ice-held-1", .frostwhiskerHeld, 1.9),
        ("-ice-held-2", .frostwhiskerHeld, 12.0),
        ("-ice-held-3", .frostwhiskerHeld, 15.6),
        ("-fen-open-1", .mirebogOpening, 4.8),
        ("-fen-open-2", .mirebogOpening, 11.9),
        ("-fen-open-3", .mirebogOpening, 15.8),
        ("-fen-boss-1", .theWallow, 2.8),
        ("-fen-boss-2", .theWallow, 9.0),
        ("-fen-boss-3", .theWallow, 15.4),
        ("-fen-held-1", .mirebogHeld, 1.9),
        ("-fen-held-2", .mirebogHeld, 7.3),
        ("-fen-held-3", .mirebogHeld, 11.3),
        ("-spire-open-1", .cloudspireOpening, 1.9),
        ("-spire-open-2", .cloudspireOpening, 14.5),
        ("-spire-open-3", .cloudspireOpening, 19.1),
        ("-spire-boss-1", .theEyrie, 3.3),
        ("-spire-boss-2", .theEyrie, 8.9),
        ("-spire-boss-3", .theEyrie, 18.3),
        ("-spire-held-1", .cloudspireHeld, 4.8),
        ("-spire-held-2", .cloudspireHeld, 8.3),
        ("-spire-held-3", .cloudspireHeld, 14.8),
        ("-spire-held-4", .cloudspireHeld, 18.7),
        ("-spire-held-5", .cloudspireHeld, 28.3),
        ("-spire-held-6", .cloudspireHeld, 31.9),
        ("-spire-held-7", .cloudspireHeld, 35.8)
    ]

    /// Every screen the camera can be opened straight onto, named by the argument that opens
    /// it — and the only place those arguments are written down.
    ///
    /// It is an enum rather than a list of strings checked one by one because two things
    /// have to agree about it and used to be able to drift apart: what the app opens, and
    /// what counting treats as a camera rather than a player. A run that opens straight onto
    /// Stag Mere and photographs it is not somebody who beat Stag Mere, and twice in three
    /// merges a new argument arrived without anybody remembering to say so.
    ///
    /// Now there is nowhere to say it twice. `photographArguments` is derived from these
    /// cases, and the switch that opens them is exhaustive, so an argument cannot exist
    /// without the compiler asking what it opens and counting already knowing to ignore it.
    enum Photograph: String, CaseIterable {
        case puzzle = "-puzzle"
        case beaten = "-beaten"
        case orchard = "-orchard"
        case sour = "-sour"
        case boss = "-boss"
        case truffles = "-truffles"
        case embers = "-embers"
        case pies = "-pies"
        case floe = "-floe"
        case map = "-map"
        case toll = "-toll"
        case record = "-record"
        case peakRecord = "-peak-record"
        case barnMap = "-barn-map"
        case barn = "-barn"
        case barnEarned = "-barn-earned"
        case dressedBoard = "-dressed-board"
        case dressedTitle = "-dressed-title"
        case universe = "-universe"
        case universeLocked = "-universe-locked"
        case woodsMap = "-woods-map"
        case woodsRationed = "-woods-rationed"
        case waitOffer = "-wait-offer"
        case peakMap = "-peak-map"
        case cityMap = "-city-map"
        case tutorial = "-tutorial"
        case daily = "-daily"
        case dailyHeld = "-daily-held"
        case dailyMilestone = "-daily-milestone"
        case postcard = "-postcard"
        case archive = "-archive"
        case archiveFree = "-archive-free"
        case archiveOffer = "-archive-offer"
        case settings = "-settings"
        case reminder = "-reminder"
        case titleFresh = "-title-fresh"
        case title = "-title"
        case preview = "-preview"
        case spot = "-spot"
    }

    /// Every argument there is: the films above, and every screen beside them. The whole list
    /// of ways into the app that are not the front door, and none of them a player.
    static let photographArguments: Set<String> = Set(
        stills.map { $0.argument } + Photograph.allCases.map(\.rawValue)
    )

    static func isPhotographing(_ launch: [String] = ProcessInfo.processInfo.arguments) -> Bool {
        !photographArguments.isDisjoint(with: launch)
    }

    /// Which screen this run was opened onto, if it was opened onto one at all.
    private var photograph: Photograph? {
        Photograph.allCases.first { launch.contains($0.rawValue) }
    }

    /// Whether the game has been put down — the cue to send whatever has been counted so
    /// far, since a player who backgrounds the app may never bring it up again.
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                if let still = Self.stills.first(where: { launch.contains($0.argument) }) {
                    CutSceneView(.named(still.scene), still: still.seconds)
                } else if let photograph {
                    screen(for: photograph)
                } else {
                    TitleScreenView()
                }
            }
            .task {
                // Readied now rather than on the first fence, so that the first fence goes
                // in with its knock rather than a beat behind it while the files open. The
                // tune is told the game is up here as well as on the phase change below,
                // since the first screen is up before the phase has settled.
                _ = Sounds.shared
                Music.resume()
                guard !Self.isPhotographing(launch) else { return }
                // Tells the phone the game has been opened, which is the one thing an ad
                // network is told of an install: if an ad led here, Apple sends that network
                // a postback saying so, with the campaign on it and nothing about the player.
                // Apple's page on configuring an advertised app says the postback is not
                // sent unless the app makes one of these calls at first launch, so without
                // this line no install can be counted against an ad, whatever the ad does.
                // Every launch rather than the first alone, since a value already registered
                // is left as it is and a phone that was cleared is a first launch again. No
                // SDK, no identifier, and none of Apple's tracking permission: these APIs are
                // open to an app whatever its tracking authorisation.
                SKAdNetwork.updatePostbackConversionValue(0)
                Analytics.record(.sessionStarted(isFirstRun: Analytics.shared.isFirstRun))
                // Reconcile the full game with the App Store and then listen for anything it
                // pushes afterwards — a family member's approval, a refund, a buy made on
                // another device. The cache has already gated the first frame; this corrects it.
                FullGame.shared.watch()
            }
            // A day's own address — the bottom of a postcard, tapped in a chat — comes in
            // here and is written down the way a tapped reminder is, for the title screen
            // to open. Nothing is decided here: whether the day can be played is a question
            // with a screen's worth of context behind it, and this has none.
            .onOpenURL { url in
                TappedReminder.shared.followed(url)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // The tune plays while the game is up and stops the moment it is not: a
            // locked phone, a call, the app switcher. It picks up where it left off on
            // the way back.
            guard phase != .active else {
                Music.resume()
                return
            }
            Music.pause()
            // Anything counted since the last batch goes the moment the game is put down.
            // A phone in a pocket is where most sessions end, and a batch still in hand
            // when the system reclaims the app is a batch nobody ever sees.
            Analytics.flush()
        }
    }

    /// What each argument opens onto. Exhaustive on purpose: this is the half of the bargain
    /// that makes a new screen argument impossible to add quietly, since the compiler will
    /// not let a case go unanswered.
    @ViewBuilder
    private func screen(for photograph: Photograph) -> some View {
        switch photograph {
        case .puzzle:
            PuzzleView(game: .partWayThrough())
        case .beaten:
            PuzzleView(game: .pickedBackUp())
        case .orchard:
            PuzzleView(game: .theOrchardsBestPen())
        case .sour:
            PuzzleView(game: .applesAndSkulls())
        case .boss:
            PuzzleView(game: .theStagMeresBestPen())
        case .truffles:
            // A thicket board: the mushroom and the wilted flower stand where the apple
            // and the skull would, the same +5 and -5 dressed for the woods, on leaf
            // mould with peat pools in it rather than mud and open water.
            PuzzleView(
                level: .nettleBank,
                treatSkin: WorldTheme.thornwood.treats,
                skin: WorldTheme.thornwood.field,
                day: .forestDay,
                chrome: WorldTheme.thornwood.chrome
            )
        case .embers:
            // A mountain board: the coin and the flame stand where the apple and
            // the skull would, the same +5 and -5 dressed for the peak, on ash with
            // cinder still going in it and a tarn steaming where a mere would be. Its best
            // pen is standing, the ground gone rainbow, as the store listing shows it.
            PuzzleView(
                game: .theSmoulderRidgesBestPen(),
                treatSkin: WorldTheme.emberpeak.treats,
                skin: WorldTheme.emberpeak.field,
                day: .emberDay,
                chrome: WorldTheme.emberpeak.chrome
            )
        case .pies:
            // A city board: the pizza and the trash can stand where the apple and the
            // skull would, the same +5 and -5 dressed for the streets, on paving,
            // with a canal for water and wrought iron for fencing — nine pieces of it
            // down, as the store listing shows it, so there is iron on the board to see.
            PuzzleView(
                game: .clocktowerSquarePartWayThrough(),
                treatSkin: WorldTheme.cogsworth.treats,
                skin: WorldTheme.cogsworth.field,
                day: .cityDay,
                chrome: WorldTheme.cogsworth.chrome
            )
        case .floe:
            // A tundra board: the ski and the ice slick stand where the apple and
            // the skull would, the same +5 and -5 dressed for the ice, on packed
            // snow with dark water where a mere would be. Its best pen is standing, as
            // on the store listing, which opens on this board.
            PuzzleView(
                game: .theGreatFloesBestPen(),
                treatSkin: WorldTheme.frostwhiskerTundra.treats,
                skin: WorldTheme.frostwhiskerTundra.field,
                day: .frostDay,
                chrome: WorldTheme.frostwhiskerTundra.chrome
            )
        case .preview:
            // Not a still: the listing's preview video played by the app — three boards
            // laid and let go — recorded by the App Store Assets workflow.
            PreviewReel()
        case .spot:
            // Not a still either: the commercial — the pig out through a gap, the gap
            // shut, the lap of honour, the name — played by the app on a fixed clock and
            // recorded by the same workflow, with the game's own noises laid under it.
            SpotReel()
        case .map:
            WorldMapView(progress: .partWayThrough())
        case .toll:
            // The meadow run out to the top and stopped there: every pen below Stag Mere
            // held, on twos and threes, and the stars still short of the twenty-one it
            // asks for. The card the map puts up in that standing is already on screen,
            // since what is being photographed is the card and not the trail behind it.
            WorldMapView(progress: .stoppedAtTheToll(), showsTollNotice: true)
        case .record:
            // What the barn at the foot of the meadow has been keeping count of, for a player
            // with something worth reading in it: eight of the nine held, and one of the two
            // best pens they hold the meadow's rarest. The meadow is the one trail the
            // counting is thick enough to speak for, so it is the only world that can be
            // photographed with the second card on it.
            WorldMapView(progress: .withARecordWorthReading(), showsRecord: true)
        case .peakRecord:
            // The same panel further up the trail. It was once the quiet case, a world too few
            // players had climbed to compare against; since the December 2026 table the
            // mountain has a field of its own, so this is the panel on a world past the first.
            WorldMapView(
                world: .emberpeak,
                progress: .partWayThrough(world: .emberpeak),
                showsRecord: true,
                fullGame: .unlocked()
            )
        case .barnMap:
            // The fork: the orchard penned, the trail climbing on past it, and the barn
            // standing open off to one side — the one shape on any trail in the game that is
            // not a line, and the only way to photograph it is to stand a world at it.
            WorldMapView(progress: .atTheBarn())
        case .barn:
            // The barn itself, with something already on her, since an undressed pig on the
            // stand says nothing the trail does not say. The wellies rather than a hat: most
            // of the free pegs are on screen under the mirror already, and the ones that
            // are not are those worn lowest — so the shot shows the most of the barn by
            // standing one of those on the mirror, and a pair of boots, being the one garment
            // hung twice, is what most wants looking at large.
            DressingBarnView(daysHeld: 12, wardrobe: .remembering(.wellies))
        case .barnEarned:
            // The foot of the same barn, where the pegs the daily puzzle hangs up are: one of
            // them open, one on her, and one still shut with its count under it.
            DressingBarnView(
                daysHeld: 45,
                wardrobe: .remembering(.bell),
                opensAtTheFoot: true
            )
        case .dressedBoard:
            // What the barn is for, and the half of it the barn itself cannot show: a board
            // opened by a pig who has been dressed. The outfit is not a thing she wears in
            // there — it is a thing she wears, and this is the picture that says so.
            PuzzleView(game: .partWayThrough(), wardrobe: .remembering(.topHat))
        case .dressedTitle:
            // The same again out in front of the title, which is the one pig in the game
            // painted into a canvas rather than drawn as a glyph on a board — a different
            // piece of drawing, and so worth its own photograph. In the wings, because a pair is
            // the one thing that drawing has to do for itself that a single hat would not show.
            TitleScreenView(
                progress: .partWayThrough(),
                daily: .partWayThroughTheMonth(today: Self.photographed, includingToday: true),
                // Already offered, and held in memory. A fortnight of days behind the player is
                // exactly the standing the game's own reminder offer watches for, and a sheet
                // over the pasture is a photograph of a sheet: the pig is the whole subject here.
                reminder: .reminding(),
                today: Self.photographed,
                wardrobe: .remembering(.wings),
                rating: .neverAsked()
            )
        case .universe:
            // The meadow held, the thicket open and beckoning, and the worlds past it
            // still silhouettes — the map with something to show at every standing.
            UniverseMapView(progress: .partWayThrough())
        case .universeLocked:
            // The same map as a player sees it before they pay: the meadow held and free,
            // the thicket open and beckoning — theirs a level a day — and every world past
            // it for sale, each in colour with a gold lock. Tapping one of those opens the
            // offer.
            UniverseMapView(progress: .partWayThrough(forSale: true))
        case .woodsMap:
            // Every trail past the meadow is photographed bought, so the shot is the trail
            // and not whatever the runner's free-game clock happened to say. The one shot
            // of that clock is `-woods-rationed`, below.
            WorldMapView(
                world: .thornwoodThicket,
                progress: .partWayThrough(world: .thornwoodThicket),
                fullGame: .unlocked()
            )
        case .woodsRationed:
            // The thicket as a player who has not paid finds it the morning after their
            // first day in it: two stops held, and the third under a lock with the rest of
            // the free game's day counted down over it. The ration is held in memory, so
            // the wait photographs the same whatever day the runner is having.
            WorldMapView(
                world: .thornwoodThicket,
                progress: .partWayThrough(world: .thornwoodThicket),
                fullGame: .locked(),
                ration: .partWayThrough(world: .thornwoodThicket)
            )
        case .waitOffer:
            // The same trail with its waiting stop tapped: the sheet that says how long the
            // wait is, with the offer of a reminder for the end of it at the top. The reminder
            // is held in memory and never asked, so the runner is never asked for permission
            // to post a notification and the row photographs as a phone that has not been.
            WorldMapView(
                world: .thornwoodThicket,
                progress: .partWayThrough(world: .thornwoodThicket),
                fullGame: .locked(),
                ration: .partWayThrough(world: .thornwoodThicket)
            )
            .sheet(isPresented: .constant(true)) {
                FullGameOffer(
                    fullGame: .locked(),
                    source: .trail,
                    wait: LevelWait(minutes: 14 * 60),
                    nudge: LevelNudge(
                        reminder: .neverAsked(),
                        daily: DailyProgress(store: RememberedDailyRecords()),
                        level: NextLevel(
                            world: WorldTheme.thornwood.id,
                            worldName: GameWorld.thornwoodThicket.name,
                            due: Date().addingTimeInterval(14 * 60 * 60)
                        )
                    ),
                    asks: .empty()
                )
                .presentationDetents([.large])
            }
        case .peakMap:
            WorldMapView(
                world: .emberpeak,
                progress: .partWayThrough(world: .emberpeak),
                fullGame: .unlocked()
            )
        case .cityMap:
            WorldMapView(
                world: .cogsworthCity,
                progress: .partWayThrough(world: .cogsworthCity),
                fullGame: .unlocked()
            )
        case .tutorial:
            TutorialView()
        case .daily:
            // Part way through, like the meadow's plain board: an untouched field
            // has no fencing on it and not a control lit. The clock is handed over
            // already stopped, since a running one photographs as whenever the
            // runner got round to it, the same way a film does.
            if let day = DailyAlmanac.level(on: Self.photographed) {
                PuzzleView(game: .aDayPartWayThrough(day), clock: .showing(227))
            } else {
                DailyPuzzleView(
                    date: Self.photographed,
                    progress: DailyProgress(store: RememberedDailyRecords())
                )
            }
        case .dailyHeld, .dailyMilestone:
            // The same day with a pen that held and could still be bigger, opened on the
            // card it comes up with — the busiest that card gets: *Start over* and *Go
            // bigger*, *Share your score* under them, the trail to carry on to, and
            // yesterday's board beside *Done*. Nothing is recorded anywhere: the day's
            // record is a closure that does nothing. The milestone's shot is the same card with
            // the longest thing it ever has to say on it as well: a new outfit in the barn.
            if let day = DailyAlmanac.level(on: Self.photographed) {
                PuzzleView(
                    game: .aDayHeld(day),
                    clock: .showing(134),
                    wayOutTitle: String(localized: "Done"),
                    wayOutImage: "checkmark.seal.fill",
                    onward: WayOnward(
                        title: String(localized: "Continue \(GameWorld.mudlarkMeadow.name)")
                    ) {},
                    aside: WayOnward(title: String(localized: "Yesterday's puzzle")) {},
                    onPenned: { _, _, _ in },
                    postcard: { fences, seconds in
                        DailyPostcard(
                            date: Self.photographed,
                            level: day,
                            fences: fences,
                            seconds: seconds,
                            streak: 6
                        )
                    },
                    news: {
                        photograph == .dailyMilestone ? DailyMilestone.aWeek.news : nil
                    },
                    opensOnTheVerdict: true
                )
            } else {
                NoPuzzleView(date: Self.photographed)
            }
        case .postcard:
            // The picture a held day is sent as, exactly as it goes: the board as it opened,
            // with no wall on it, since it goes to people who have still to play the day.
            // The best pen the day has in it, so the card is photographed carrying everything
            // it can carry — three stars drifting through the spectrum, a gold tally, a clock
            // and a run of days — and the pig in a cap, since what she has on goes on the
            // card twice and that is worth being able to see.
            if let day = DailyAlmanac.level(on: Self.photographed),
               let card = DailyPostcard(
                   date: Self.photographed,
                   level: day,
                   fences: PuzzleGame.aDayAtItsBest(day).fences,
                   seconds: 134,
                   streak: 6
               ) {
                ZStack {
                    // The cream page the card used to be held up on before it went, so the
                    // shot is the card and not the card against whatever is behind it.
                    LinearGradient(
                        colors: [GamePalette.mudLit, GamePalette.mud],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()

                    ScrollView {
                        DailyPostcardCard(postcard: card, outfit: .baseballCap)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
                .staysInDaylight()
            } else {
                NoPuzzleView(date: Self.photographed)
            }
        case .archive:
            // Bought, so the picture the store's screenshots are cut from has no word of
            // the purchase in it.
            DailyArchiveView(
                today: Self.photographed,
                progress: .partWayThroughTheMonth(today: Self.photographed),
                fullGame: .unlocked()
            )
        case .archiveFree:
            // The same month for a player who has not bought the game: the line under the
            // calendar says which days are theirs.
            DailyArchiveView(
                today: Self.photographed,
                progress: .partWayThroughTheMonth(today: Self.photographed),
                fullGame: .locked()
            )
        case .archiveOffer:
            // And that month with a day before yesterday tapped: the offer, leading with
            // the days rather than the levels.
            DailyArchiveView(
                today: Self.photographed,
                progress: .partWayThroughTheMonth(today: Self.photographed),
                fullGame: .locked()
            )
            .sheet(isPresented: .constant(true)) {
                FullGameOffer(fullGame: .locked(), source: .archive, asks: .empty())
                    .presentationDetents([.large])
            }
        case .settings:
            // With a fortnight of days complete as well, so the card behind the gear
            // has the dailies to say something about and the clear button has all
            // of it to clear. The reminder is switched on and held in memory, so the
            // reminder card is photographed with its hour showing and nothing is
            // left standing on the machine that took the picture.
            TitleScreenView(
                progress: .partWayThrough(),
                daily: .partWayThroughTheMonth(today: Self.photographed),
                reminder: .reminding(),
                today: Self.photographed,
                showsSettings: true,
                // Locked with a price to show, so the settings shot carries the upgrade card
                // as a player who has not bought it sees it, and nothing bought on the runner.
                fullGame: .locked(),
                rating: .neverAsked()
            )
        case .reminder:
            // The game's own offer of a daily reminder, over a fortnight of days with
            // today held — which is the state it really appears in, since it is only
            // ever put up to somebody with a run of days to lose. Its reminder is
            // held in memory too: a screenshot runner must never be asked for
            // permission by the phone.
            TitleScreenView(
                progress: .partWayThrough(),
                daily: .partWayThroughTheMonth(
                    today: Self.photographed,
                    includingToday: true
                ),
                reminder: .neverAsked(),
                today: Self.photographed,
                showsReminderPrompt: true,
                rating: .neverAsked()
            )
        case .titleFresh:
            // The title screen with nothing won on it. It takes an argument of its
            // own now rather than being what a bare launch gives you, because a bare
            // launch on a device that has never been played opens the walkthrough
            // over the top of it — which is the point of the walkthrough, and no use
            // as a photograph of the title screen. The world is held in memory and
            // its tutorial already spent, so the shot is the empty title screen
            // however much the runner played before it.
            TitleScreenView(progress: .beforeTheFirstStar(), rating: .neverAsked())
        case .title:
            // Today complete as well as the fortnight behind it, since what there is to
            // see on the daily's row is the stars and the run of days that a day
            // already penned leaves on it.
            TitleScreenView(
                progress: .partWayThrough(),
                daily: .partWayThroughTheMonth(
                    today: Self.photographed,
                    includingToday: true
                ),
                today: Self.photographed,
                rating: .neverAsked()
            )
        }
    }
}
