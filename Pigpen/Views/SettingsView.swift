import SwiftUI
import UIKit

/// What is behind the gear on the title screen: which version of the game this is, whether
/// the phone is allowed to make a noise or buzz, how far the player has got, and the one
/// button that hands it all back.
///
/// Nothing in here is part of playing, but there is enough of it to scroll, so it takes a
/// screen of its own and gives it all back on the cross — and the button that throws away
/// every star a player owns asks before it does anything.
@MainActor
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    /// The way out to the two pages the game keeps on the web.
    @Environment(\.openURL) private var openURL

    let progress: WorldProgress
    /// The book of days goes with the meadow's stars: a player asking for the game back as
    /// they found it means all of it, dailies included.
    let daily: DailyProgress
    /// The daily reminder. Here rather than only on the sheet that offers it, because a
    /// player who waved that offer away has to be able to find it afterwards, and one who
    /// took it has to be able to move the hour or stop it.
    ///
    /// Handed in rather than made here, and made nowhere else either: the title screen owns
    /// the one reminder the game has, so this card and the fortnight it lays down are always
    /// talking about the same switch.
    let reminder: DailyReminder
    /// Every film in the game, in the order the journey meets them. Handed in rather than
    /// reached for inside the card so a preview can put a short reel behind the button.
    var reel: FilmReel = .everything
    /// The switch the whole game feels through. The shared one by default, since a toggle
    /// wired to anything else would move a switch nothing is listening to.
    @Bindable var haptics: Haptics = .shared
    /// The switch the whole game is heard through, on the same terms.
    @Bindable var sounds: Sounds = .shared
    /// The switch the tune under it all is heard through, on the same terms again.
    @Bindable var music: Music = .shared
    /// The switch everything the game counts goes through, on the same terms as the
    /// buzzing: the shared one, so the toggle moves the thing it names.
    @Bindable var analytics: Analytics = .shared
    /// What the pig is wearing, so that the card below can show her in it and the dressing barn
    /// this sheet opens is dressing the same pig the boards are drawing.
    var wardrobe: PigWardrobe = .shared
    /// Whether the full game has been bought. The card it draws is the third door to the
    /// offer — beside the locked worlds on the map and the shut days in the archive — and
    /// the one place a player who already owns it can be told so.
    var fullGame: FullGame = .shared
    /// The free game's clock, read so the reminder card can lay the level reminder down
    /// beside the mornings whenever the switch or the hour moves. The shared one, since there
    /// is only one clock.
    var ration: LevelRation = .shared
    /// What to do when the walkthrough is asked for. The practice pen is pushed onto the
    /// title screen rather than raised over this sheet, so the screen behind is told and this
    /// sheet gets out of the way.
    var onWalkthrough: () -> Void = {}

    /// Whether the projection room is up: every film in the game, one after another.
    @State private var isWatchingFilms = false
    /// Whether the dressing barn is up.
    @State private var isDressingUp = false
    /// Whether the woodland barn is up.
    @State private var isKeepingCompany = false
    /// Raised by the clear button. Nothing is erased until the prompt it puts up says so.
    @State private var isAsking = false
    /// Whether the offer of the full game is up, raised by the card's own button.
    @State private var isOffering = false
    /// Remembered so that the card says something after it empties, rather than simply
    /// reading as though the player had never played.
    @State private var hasCleared = false

    private var world: WorldMap { progress.world }
    /// What the whole game holds, world by world, since that is what the clear button takes:
    /// `progress` speaks for the world it is standing in, and the card speaks for all of them.
    private var starsHeld: Int { Universe.all.totalStars(stars: progress.bestStars) }
    private var levelsHeld: Int { Universe.all.clearedCount(stars: progress.bestStars) }
    private var hasSomethingToClear: Bool {
        levelsHeld > 0 || daily.completedCount > 0 || daily.hasDrafts
    }

    var body: some View {
        ZStack {
            // The sheet is a cream page rather than timber, so the cards on it separate by
            // standing off it — a shade of parchment under them and a dark shadow apiece —
            // rather than by being the only light thing on a dark ground.
            LinearGradient(
                colors: [GamePalette.mudLit, GamePalette.mud],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    // The name and the cross keep to the same column the cards do, so on a
                    // tablet the page reads as one sheet standing in the middle of the glass
                    // rather than a heading the width of the screen over a list that is not.
                    .keptToAColumn()

                ScrollView {
                    VStack(spacing: 14) {
                        about
                        // Straight under the version, above everything else on the sheet.
                        // It is the one card a player comes in here in a hurry for — a game
                        // that has started talking on a quiet train is a game being turned
                        // off unless the switch is the first thing under the thumb — where
                        // the rest of this sheet is read once and then not again.
                        feel
                        fullGameCard
                        help
                        tutorial
                        rate
                        films
                        dressingBarn
                        woodlandBarn
                        reminders
                        counting
                        gameData
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                    .keptToAColumn()
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        // The switches, the reminder's clock and the alert that asks before it clears
        // everything are all stock, and stock controls follow the phone unless they are
        // told not to.
        .staysInDaylight()
        // Permission is granted and taken away in the system settings, which is a place
        // this screen cannot see into. Reading it on the way in is what lets the card admit
        // that the phone has stopped passing the reminders on.
        .task { await reminder.readTheStanding() }
        // Over the whole screen rather than on another card of this sheet: a film is shown
        // between black bars with nothing else on the glass, and a reel of them is no different.
        .fullScreenCover(isPresented: $isWatchingFilms) {
            FilmReelView(reel: reel)
        }
        // A page of its own, like this sheet and the reel: the barn is a pig on a stand and
        // thirteen pegs, and a half screen would have the player choosing through a letterbox.
        .fullScreenCover(isPresented: $isDressingUp) {
            DressingBarnView(wardrobe: wardrobe, haptics: haptics)
                .onAppear {
                    Analytics.record(.dressingBarnOpened(from: DressingBarn.Door.settings.rawValue))
                }
        }
        // The same page again with the other wall on it, for the same reason.
        .fullScreenCover(isPresented: $isKeepingCompany) {
            DressingBarnView(rack: .companions, wardrobe: wardrobe, haptics: haptics)
                .onAppear {
                    Analytics.record(.woodlandBarnOpened(from: DressingBarn.Door.settings.rawValue))
                }
        }
        .sheet(isPresented: $isOffering) {
            FullGameOffer(fullGame: fullGame, source: .settings)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .alert("Clear all game data?", isPresented: $isAsking) {
            Button("Cancel", role: .cancel) {}
            Button("Clear everything", role: .destructive) { clearEverything() }
        } message: {
            Text(
                """
                Every star you have earned, every level you have opened and every daily \
                puzzle you have finished will be forgotten, and \(world.name) goes back to \
                its first puzzle. There is no getting them back.
                """
            )
        }
    }

    // MARK: - Pieces

    private var header: some View {
        HStack(spacing: 12) {
            Text("Settings")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(GamePalette.post)

            Spacer(minLength: 0)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(GamePalette.post.opacity(0.6))
                    // No disc under it, but the tap target stays the size a disc would give.
                    // It is the only way out now that this is a page, so it keeps its room.
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close settings")
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 16)
    }

    /// The name, set as it is on the title screen, and the version underneath it — which
    /// is the number a player reads out when something has gone wrong.
    private var about: some View {
        card {
            Text("PIGPEN")
                .font(.system(size: 24, weight: .black, design: .rounded))
                .tracking(3)
                .foregroundStyle(GamePalette.post)
                .accessibilityLabel("Pigpen")

            Text(version)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GamePalette.post.opacity(0.7))
        }
    }

    /// The third door to the full game, and the only one a player who already owns it ever
    /// sees: a card that offers the upgrade while it is locked, and thanks the player who has
    /// bought it once it is theirs — so somebody who paid is never shown a button asking them
    /// to pay again.
    ///
    /// While locked it opens the same offer sheet the map and the archive raise, restore and
    /// all, rather than keeping a second buy button of its own that could drift from theirs.
    @ViewBuilder
    private var fullGameCard: some View {
        if fullGame.isUnlocked {
            card {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 20, weight: .black))
                        .foregroundStyle(GamePalette.clover)
                    Text("The full game")
                        .font(.headline.weight(.heavy))
                        .foregroundStyle(GamePalette.post)
                }

                Text("Every world and every day is yours. Thank you for buying Pigpen.")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GamePalette.post.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            card {
                Text("The full game")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)

                Text(
                    """
                    The meadow and today's daily puzzle are free, and every world past the \
                    meadow opens a level a day. Unlock all of them at once, and the whole \
                    archive — once, for good.
                    """
                )
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GamePalette.post.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

                Button {
                    haptics.tap(.medium)
                    Analytics.record(.offerShown(from: FullGameOfferSource.settings.rawValue))
                    isOffering = true
                } label: {
                    Label(unlockTitle, systemImage: "lock.open.fill")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(GamePalette.cream)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
                .padding(.top, 4)
            }
        }
    }

    /// The card's button, with the price on it when the store has handed one over.
    private var unlockTitle: String {
        if let price = fullGame.price {
            return String(localized: "Unlock the full game · \(price)")
        }
        return String(localized: "Unlock the full game")
    }

    /// The way out of the game to a person.
    ///
    /// A player who has hit something broken has, until now, had nowhere to say so from
    /// inside the game — and a reviewer looking for the support page has had nowhere to find
    /// it either. The button opens the page; the address underneath it is there in plain text
    /// for the phone that is not on a network, or the player who would rather write from
    /// their own mail app than be handed one.
    private var help: some View {
        card {
            Text("Help")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            Text(
                """
                Something broken, something confusing, or an idea for the game — the support \
                page has the common questions on it, and an address that reaches a person.
                """
            )
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GamePalette.post.opacity(0.7))
            .fixedSize(horizontal: false, vertical: true)

            Button {
                open(SupportLinks.support, as: "support")
            } label: {
                Label("Support and contact", systemImage: "lifepreserver.fill")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
            .padding(.top, 4)

            Text("Or write to \(SupportLinks.email).")
                .font(.caption2)
                .foregroundStyle(GamePalette.post.opacity(0.55))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The way to the listing, for a player who wants to say something about the game.
    ///
    /// The game's other way of asking is Apple's own prompt, and it is deliberately rare: it
    /// goes up on a high point at most once a version and never inside four months, Apple
    /// allows three a year whatever the game wants, and whether it appears at all is Apple's to
    /// decide. None of that is any use to somebody who has decided on their own that they have
    /// something to say. This button is, and it always opens.
    ///
    /// It is not drawn until there is a listing to open. The Apple ID is minted the day the app
    /// is created in App Store Connect and cannot be guessed before then, and a button that
    /// opens nothing is worse than no button — the same call the front page makes with its
    /// *Coming to the App Store* chip, in the same state, for the same reason.
    @ViewBuilder
    private var rate: some View {
        if let listing = AppStoreListing.reviewPage {
            card {
                Text("Rate Pigpen")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)

                Text(
                    """
                    If the game has been worth your time, a rating on the App Store is the \
                    single most useful thing you can do for it.
                    """
                )
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GamePalette.post.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

                Button {
                    haptics.tap(.light)
                    Analytics.record(.ratingPageOpened)
                    openURL(listing)
                } label: {
                    Label("Rate it on the App Store", systemImage: "star.fill")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(GamePalette.cream)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
                .padding(.top, 4)
            }
        }
    }

    /// The daily reminder: whether the game says anything when a new board goes up, and at
    /// what hour.
    ///
    /// The switch is the player's wish and the line under it is the phone's answer, and the
    /// two come apart the moment somebody turns this game's notifications off in the system
    /// settings. When they do, the card says so and hands over the only door that can put
    /// it right, rather than sitting on a switch that is on and silent.
    private var reminders: some View {
        card {
            Text("Daily puzzle reminder")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            Toggle(isOn: wantsReminding) {
                Text("Remind me when a new puzzle is ready")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)
            }
            .tint(GamePalette.clover)

            if reminder.isOn, !reminder.isBeingRefused {
                DatePicker(
                    selection: hour,
                    displayedComponents: .hourAndMinute
                ) {
                    Text("At")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(GamePalette.post)
                }
                .tint(GamePalette.clay)

                Text(planned)
                    .font(.caption2)
                    .foregroundStyle(GamePalette.post.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if reminder.isBeingRefused {
                refusal
            }
        }
        .animation(.easeInOut(duration: 0.25), value: reminder.isOn)
        .animation(.easeInOut(duration: 0.25), value: reminder.isBeingRefused)
    }

    /// What to say when the player wants reminding and the phone will not pass it on. There
    /// is nothing the game can do about it from in here, so it says which door to go
    /// through and opens it.
    private var refusal: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(
                """
                Notifications for Pigpen are turned off on this phone, so nothing will come \
                through.
                """,
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(.caption.weight(.semibold))
            .foregroundStyle(GamePalette.barn)
            .fixedSize(horizontal: false, vertical: true)

            Button {
                Haptics.tap(.light)
                openTheSystemSettings()
            } label: {
                Label("Open iPhone Settings", systemImage: "arrow.up.forward.app.fill")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 4))
        }
        .padding(.top, 2)
    }

    /// The noises, the music and the buzzing, and the three switches that stop them.
    ///
    /// First on the sheet under the version, because it is the card somebody opens settings
    /// *for*: the rest of what is in here is read once, and this is the one a player reaches
    /// for in a hurry, with the sound already coming out of the phone.
    ///
    /// Turning any of them on gives the thing it is promising straight away — a knock, a
    /// tick, the waltz picking up — so the switch answers in the thing it governs rather
    /// than in words. Turning it off says nothing, which is the whole point of turning it off.
    ///
    /// Three switches rather than one, because the three reasons are three: a phone on a
    /// table wants the buzz off and the sound on, a quiet carriage wants it the other way
    /// round, and a player who likes the knock of the fencing and not a tune under it is
    /// not a strange one. The sound and the music also follow the phone's own ring/silent
    /// switch, and the line under them says so, since a switch that is on and a phone that
    /// is silent would otherwise look like a game that has gone quiet.
    private var feel: some View {
        card {
            Text("Sound and feel")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            Toggle(isOn: $sounds.isOn) {
                Text("Sounds")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)
            }
            .tint(GamePalette.clover)
            .onChange(of: sounds.isOn) { _, on in
                sounds.play(.press)
                Analytics.record(.soundsSwitched(on: on))
            }

            // The tune answers for itself: on, and the waltz picks up where it left off;
            // off, and it stops — which is the thing it governs, and needs no tick.
            Toggle(isOn: $music.isOn) {
                Text("Music")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)
            }
            .tint(GamePalette.clover)
            .onChange(of: music.isOn) { _, on in
                Analytics.record(.musicSwitched(on: on))
            }

            Toggle(isOn: $haptics.isOn) {
                Text("Haptics")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)
            }
            .tint(GamePalette.clover)
            .onChange(of: haptics.isOn) { _, on in
                haptics.tap(.medium)
                Analytics.record(.hapticsSwitched(on: on))
            }

            Text(
                """
                The knock and the little buzz as fencing goes in, a pen holds, or the pig \
                gets away, and the waltz under it all. Sounds and music follow the \
                ring/silent switch on the side of the phone, and the music stays out of \
                the way of anything you already have playing.
                """
            )
            .font(.caption2)
            .foregroundStyle(GamePalette.post.opacity(0.55))
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// What the game counts, and the switch that stops it.
    ///
    /// It says what is counted in the same words it would be said in out loud, because a
    /// player deciding whether to leave it on deserves the actual answer rather than a
    /// link to one: which puzzles are played, how they went, and nothing else. There is no
    /// name here, no account, no advertising identifier and nothing that leaves the phone
    /// with a player's name on it — which is why the switch sits here rather than in front
    /// of a game a child might be opening.
    private var counting: some View {
        card {
            Text("Privacy")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            Toggle(isOn: $analytics.isOn) {
                Text("Anonymous usage")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)
            }
            .tint(GamePalette.clover)
            .onChange(of: analytics.isOn) { _, _ in
                haptics.tap(.medium)
            }

            Text(
                """
                Which puzzles get played and how they go — stars, scores, and how many \
                tries a puzzle took. It shows which levels are too hard. No name, no \
                account, no advertising identifier, and nothing that says who you are.
                """
            )
            .font(.caption2)
            .foregroundStyle(GamePalette.post.opacity(0.55))
            .fixedSize(horizontal: false, vertical: true)

            // The words above are the whole of what the game counts, and the policy says the
            // same thing at length. The button is here rather than only on the store listing
            // because this card is where somebody wondering about it is standing.
            Button {
                open(SupportLinks.privacy, as: "privacy")
            } label: {
                Label("Privacy policy", systemImage: "hand.raised.fill")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
            .padding(.top, 4)
        }
    }

    /// Every film in the game, and the way back to them.
    ///
    /// A film plays once, where it means something, and a player who skipped one or wants the
    /// story told to them again has had no way back to any of it. This is that way back: the
    /// whole reel end to end, in the order the journey meets them, with Skip moving on to the
    /// next film rather than out of the lot.
    ///
    /// The walkthrough, which used to be a row on the title screen's own list of ways to
    /// play. It is read once and then never again, where everything else on that list is
    /// somewhere to go back to — so it sits in the drawer with the rest of what a player
    /// reads once, and the list is the shorter for it.
    private var tutorial: some View {
        card {
            Text("How to play")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            Text(
                """
                The practice pen, start to finish: laying a fence, dragging a run of it, what \
                a bonus and a penalty are worth, and what shutting the pig in is worth.
                """
            )
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GamePalette.post.opacity(0.7))
            .fixedSize(horizontal: false, vertical: true)

            Button {
                haptics.tap(.medium)
                onWalkthrough()
                dismiss()
            } label: {
                Label("Walk through the tutorial", systemImage: "hand.tap.fill")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
            .padding(.top, 4)
        }
    }

    /// It is the whole game's films rather than the ones a player has earned, and the line under
    /// the button says so plainly, since somebody a world in is being offered eleven worlds of
    /// story they have not reached. Watching them here changes nothing the game remembers: every
    /// film still plays where it belongs, to the player who has got there.
    private var films: some View {
        card {
            Text("Cut scenes")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            Text(
                """
                Every film in the game, one after another: the opening, the boss briefing \
                and the send-off of every world there is. Tap to move on, swipe back for the \
                one before.
                """
            )
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GamePalette.post.opacity(0.7))
            .fixedSize(horizontal: false, vertical: true)

            Button {
                haptics.tap(.medium)
                Analytics.record(.reelOpened)
                isWatchingFilms = true
            } label: {
                Label("Watch every cut scene", systemImage: "film.fill")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
            .padding(.top, 4)

            Text(runningOrder)
                .font(.caption2)
                .foregroundStyle(GamePalette.post.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The way back into the dressing barn.
    ///
    /// The barn stands on the meadow's own map, beside the orchard, and that is where a player
    /// meets it — but the map is a long way from here if the urge takes them anywhere else in
    /// the game. So this is the door that is always in the same place, beside the rest of what a
    /// player goes looking for.
    ///
    /// It is drawn locked rather than hidden. A card that is not there says nothing; a card that
    /// says which stop opens the barn turns it into something to go and find. The pig on it is
    /// wearing whatever is on the peg, so the card says what the barn is for without a word.
    private var dressingBarn: some View {
        card {
            HStack(spacing: 10) {
                Text("The dressing barn")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)

                Spacer(minLength: 0)

                DressedAnimal(
                    animal: .pig,
                    size: 34,
                    outfit: wardrobe.outfit,
                    companion: wardrobe.companion
                )
                .accessibilityHidden(true)
            }

            Text(dressingBarnBlurb)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GamePalette.post.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

            Button {
                haptics.tap(.medium)
                isDressingUp = true
            } label: {
                Label("Open the dressing barn", systemImage: "tshirt.fill")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
            .disabled(!isDressingBarnOpen)
            .opacity(isDressingBarnOpen ? 1 : 0.45)
            .padding(.top, 4)

            if !isDressingBarnOpen {
                Label(DressingBarn.directions, systemImage: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(GamePalette.post.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isDressingBarnOpen)
    }

    /// Whether the stop the barn stands beside has been penned. Asked of the stars rather than
    /// of the world the sheet happens to be standing in, so the answer is the same whichever
    /// trail opened settings.
    private var isDressingBarnOpen: Bool {
        DressingBarn.isOpen(stars: progress.bestStars)
    }

    private var dressingBarnBlurb: String {
        guard isDressingBarnOpen else {
            return String(localized: """
                There is a barn beside the meadow's orchard. Get the pig that far and \
                \(PigOutfit.wardrobe.count) outfits are hers to try on.
                """)
        }
        return String(localized: """
            \(PigOutfit.wardrobe.count) outfits on the wall, and the bare peg she arrived on. \
            Whatever is on her in there, she wears it on every board.
            """)
    }

    /// The way back into the woodland barn, on the dressing barn's terms: the barn stands on
    /// the thicket's own map, beside the fairy ring, and this is the door that is always in the
    /// same place. Drawn locked rather than hidden for the same reason, so a player who has
    /// not reached the thicket is told there is something in it worth reaching.
    ///
    /// The pig on it is the one on the card above, wearing and keeping whatever she is: the
    /// two cards are two doors into the same pig.
    private var woodlandBarn: some View {
        card {
            HStack(spacing: 10) {
                Text("The woodland barn")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(GamePalette.post)

                Spacer(minLength: 0)

                DressedAnimal(
                    animal: .pig,
                    size: 34,
                    outfit: wardrobe.outfit,
                    companion: wardrobe.companion
                )
                .accessibilityHidden(true)
            }

            Text(woodlandBarnBlurb)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GamePalette.post.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

            Button {
                haptics.tap(.medium)
                isKeepingCompany = true
            } label: {
                Label("Open the woodland barn", systemImage: "leaf.fill")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.clay, depth: 5))
            .disabled(!isWoodlandBarnOpen)
            .opacity(isWoodlandBarnOpen ? 1 : 0.45)
            .padding(.top, 4)

            if !isWoodlandBarnOpen {
                Label(WoodlandBarn.directions, systemImage: "lock.fill")
                    .font(.caption2)
                    .foregroundStyle(GamePalette.post.opacity(0.55))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isWoodlandBarnOpen)
    }

    /// Whether the stop the woodland barn stands beside has been penned, asked of the stars
    /// for the reason the dressing barn's is.
    private var isWoodlandBarnOpen: Bool {
        WoodlandBarn.isOpen(stars: progress.bestStars)
    }

    private var woodlandBarnBlurb: String {
        guard isWoodlandBarnOpen else {
            return """
                There is a second barn in Thornwood Thicket, beside the fairy ring. Get the pig \
                that far and \(PigCompanion.friends.count) woodland friends will ride along with her.
                """
        }
        return """
            \(PigCompanion.friends.count) friends on the perches, and the empty one for a pig who \
            likes her own company. Whoever is with her in there rides along on every board, \
            whatever she has on.
            """
    }

    /// Everything the game has kept, and the way to be rid of it.
    private var gameData: some View {
        card {
            Text("Game data")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            Text(saved)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GamePalette.post.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)

            Button {
                haptics.tap(.medium)
                isAsking = true
            } label: {
                Label("Clear all game data", systemImage: "trash.fill")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(GamePalette.cream)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(ChunkyButtonStyle(tint: GamePalette.barn, depth: 5))
            .disabled(!hasSomethingToClear)
            .opacity(hasSomethingToClear ? 1 : 0.45)
            .padding(.top, 4)

            Text("You will be asked first. It cannot be undone.")
                .font(.caption2)
                .foregroundStyle(GamePalette.post.opacity(0.55))
        }
        .animation(.easeInOut(duration: 0.25), value: starsHeld)
        .animation(.easeInOut(duration: 0.25), value: daily.completedCount)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(GamePalette.cream)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(GamePalette.post.opacity(0.15), lineWidth: 1)
        )
        // A darker, longer drop than a card on timber needed: on a cream page the shadow
        // is the whole of what lifts a cream card off it.
        .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
    }

    // MARK: - Words

    /// What is running. The build number is a timestamp on anything that came from
    /// TestFlight, so it says which build a player is actually holding. Read through
    /// `AppRelease` rather than out of the bundle here, because the rating prompt reads the
    /// same version to know whether this player has already been asked about this build, and
    /// two files reading the same two keys is one place too many for them to disagree.
    private var version: String { AppRelease.full }

    /// What is on the reel and how long it takes, said before the button is pressed rather than
    /// found out eight minutes in — and the warning that goes with it, since the reel holds the
    /// story of worlds a player may be nowhere near.
    private var runningOrder: String {
        let minutes = max(1, Int((reel.runtime / 60).rounded()))
        let films = String(localized: "\(reel.count) films")
        let runtime = String(localized: "\(minutes) minutes")
        return String(localized: """
            \(films), about \(runtime) in all — including the worlds you have not reached yet.
            """)
    }

    private var saved: String {
        if hasCleared {
            return String(localized: "Cleared. \(world.name) is back to the start.")
        }
        guard hasSomethingToClear else {
            return String(localized: "Nothing saved yet — \(world.name) is untouched.")
        }
        // The whole universe rather than the world the player happens to be standing in.
        // This card counted the meadow's stars out of the meadow's total, under a button
        // that clears every world there is — so a player with stars up the map read a
        // smaller number here than the title screen was showing them.
        let held = String(localized: """
            \(starsHeld) of \(Universe.all.starTotal) stars, \
            \(levelsHeld) of \(Universe.all.levelTotal) puzzles complete.
            """)
        guard daily.completedCount > 0 else { return held }
        let dailies = String(localized: "\(daily.completedCount) daily puzzles")
        return held + " " + String(localized: "\(dailies) as well.")
    }

    /// What the reminder is going to do, under the hour it is set to. The fortnight is said
    /// out loud because it is the one surprising thing about it: the game lays down every
    /// morning it can see ahead at once, so it goes on reminding through a fortnight the
    /// player never opens it. The level is said too, to a player who has not bought the
    /// game, since it is the one reminder that comes at no particular o'clock — a bought
    /// game never waits for a level, so it is never promised one.
    private var planned: String {
        // Two whole sentences rather than one with a clause bolted on: a language that
        // moves the verb cannot have a second half appended to a finished first one.
        guard !fullGame.isUnlocked else {
            return String(localized: """
                A reminder at \(reminder.time.face) on any morning you have not yet finished \
                the day's puzzle.
                """)
        }
        return String(localized: """
            A reminder at \(reminder.time.face) on any morning you have not yet finished the \
            day's puzzle, and one the moment your next free level opens.
            """)
    }

    /// The level the free game's clock is holding shut, if there is one, for the reminder
    /// about it to be laid down with the rest whenever the fortnight is.
    private var nextLevel: NextLevel? {
        ration.nextLevelWaiting(stars: progress.bestStars, isBought: fullGame.isUnlocked)
    }

    // MARK: - The switch

    /// The player's wish, read out of the reminder and written back through it. Turning it
    /// on is a conversation with the phone rather than a flag, so the switch may come back
    /// off — which is exactly what should happen when the phone says no.
    private var wantsReminding: Binding<Bool> {
        Binding(
            get: { reminder.isOn && !reminder.isBeingRefused },
            set: { wanted in
                Haptics.tap(.light)
                Task {
                    if wanted {
                        // The phone's answer travels with the player's, the same way it does
                        // on the offer sheet: a switch that comes straight back off is a
                        // refusal, and a refusal counted as an opt-out would read as somebody
                        // changing their mind.
                        let allowed = await reminder.turnOn(progress: daily, nextLevel: nextLevel)
                        Analytics.record(.reminderSwitched(on: true, allowed: allowed))
                    } else {
                        await reminder.turnOff()
                        Analytics.record(.reminderSwitched(on: false))
                    }
                }
            }
        )
    }

    /// The hour, as the picker wants it: a moment on today's date with the right o'clock on
    /// it. Only the hour and the minute are read back out, since the day is the picker's
    /// scaffolding rather than anything the reminder keeps.
    private var hour: Binding<Date> {
        Binding(
            get: { reminder.time.on(Date()) },
            set: { moved in
                let wanted = ReminderTime(of: moved)
                // Counted only when the hour actually moves. A picker being dragged emits a
                // set on every step it passes through, and an hour reported forty times on
                // the way from nine to seven is forty rows saying nothing.
                guard wanted != reminder.time else { return }
                Analytics.record(.reminderHourChanged(to: wanted))
                Task { await reminder.change(to: wanted, progress: daily, nextLevel: nextLevel) }
            }
        )
    }

    // MARK: - Actions

    private func clearEverything() {
        // Said before it is thrown away, since the number it would be counted under is one
        // of the things going. What survives is the switch itself: a player who turned
        // counting off and then cleared their stars has not asked to be counted again.
        Analytics.record(.dataCleared)
        Analytics.flush()
        progress.eraseEverything()
        daily.eraseEverything()
        analytics.eraseEverything()
        // The hats go with the stars. The stop that opened the dressing barn has just been shut
        // again, so a pig still wearing a crown would be wearing something the game no longer
        // admits she has been given.
        wardrobe.eraseEverything()
        hasCleared = true
        haptics.buzz(.success)
        // The reminder is a preference rather than progress, so it survives — but what it had
        // planned does not. Every day is unheld again, so every morning is worth reminding
        // about again, and the fortnight has to be laid down knowing that. The trail is back
        // at the meadow, which the clock never shuts, so the level reminder comes down.
        Task { await reminder.replan(progress: daily, nextLevel: nextLevel) }
    }

    /// Out to one of the game's own pages on the web. Counted by which page rather than by
    /// the address, so the signal survives the day the pages move.
    private func open(_ page: URL, as name: String) {
        haptics.tap(.light)
        Analytics.record(.pageOpened(name))
        openURL(page)
    }

    /// The one door out of the game, for the phone that has stopped passing reminders on.
    private func openTheSystemSettings() {
        guard let door = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(door)
    }
}

/// A switch held in memory, so that flicking the toggle in a preview is not a change to the
/// setting on the machine the preview is running on.
@MainActor
private func previewHaptics(isOn: Bool = true) -> Haptics {
    Haptics(store: RememberedHaptics(isOn: isOn), engine: RecordedHaptics())
}

/// The same for the noise: a switch held in memory and a speaker that keeps a list instead
/// of playing anything, so a preview neither changes the setting nor makes a sound.
@MainActor
private func previewSounds(isOn: Bool = true) -> Sounds {
    Sounds(store: RememberedSounds(isOn: isOn), engine: RecordedSounds())
}

/// And for the tune.
@MainActor
private func previewMusic(isOn: Bool = true) -> Music {
    Music(store: RememberedMusic(isOn: isOn), engine: RecordedMusic())
}

/// Counting held in memory and going nowhere, so that flicking the toggle in a preview
/// neither changes the setting on this machine nor puts a preview on the charts.
@MainActor
private func previewAnalytics(isOn: Bool = true) -> Analytics {
    Analytics(store: RememberedAnalytics(isOn: isOn), sink: RecordedAnalytics())
}

#Preview("Part way through") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            SettingsView(
                progress: .partWayThrough(),
                daily: .partWayThroughTheMonth(today: DailyDate(year: 2026, month: 4, day: 22)),
                reminder: .reminding(),
                haptics: previewHaptics(),
                sounds: previewSounds(),
                music: previewMusic(),
                analytics: previewAnalytics(),
                wardrobe: .remembering(.sunHat),
                fullGame: .locked()
            )
            .presentationDetents([.medium, .large])
        }
}

#Preview("The full game bought") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            SettingsView(
                progress: .partWayThrough(),
                daily: .partWayThroughTheMonth(today: DailyDate(year: 2026, month: 4, day: 22)),
                reminder: .reminding(),
                haptics: previewHaptics(),
                sounds: previewSounds(),
                music: previewMusic(),
                analytics: previewAnalytics(),
                wardrobe: .remembering(.crown),
                fullGame: .unlocked()
            )
            .presentationDetents([.medium, .large])
        }
}

#Preview("Nothing saved") {
    SettingsView(
        progress: WorldProgress(store: RememberedProgress()),
        daily: DailyProgress(store: RememberedDailyRecords()),
        reminder: .neverAsked(),
        haptics: previewHaptics(),
        sounds: previewSounds(),
        music: previewMusic(),
        analytics: previewAnalytics(),
        wardrobe: .remembering()
    )
}

#Preview("The phone is refusing") {
    SettingsView(
        progress: .partWayThrough(),
        daily: .partWayThroughTheMonth(today: DailyDate(year: 2026, month: 4, day: 22)),
        reminder: .refused(),
        haptics: previewHaptics(),
        sounds: previewSounds(),
        music: previewMusic(),
        analytics: previewAnalytics(),
        wardrobe: .remembering()
    )
}

#Preview("Sounds, music and haptics off") {
    SettingsView(
        progress: .partWayThrough(),
        daily: DailyProgress(store: RememberedDailyRecords()),
        reminder: .reminding(),
        haptics: previewHaptics(isOn: false),
        sounds: previewSounds(isOn: false),
        music: previewMusic(isOn: false),
        analytics: previewAnalytics(),
        wardrobe: .remembering(.wellies)
    )
}
