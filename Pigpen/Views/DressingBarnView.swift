import SwiftUI

/// The dressing barn: the pig on a stand in the middle of it, and sixteen pegs round the walls
/// — twelve outfits that are hers for the asking, the bare one she arrived in, and three more on
/// a card of their own that the daily puzzle hangs up.
///
/// It is the one screen in the game that changes nothing about playing it. There is no budget
/// here, nothing to hold and nothing to lose: tap a peg and the pig is wearing it, everywhere,
/// from the next board onwards. So it is built like a barn rather than like a board — the mirror
/// first and big, the pegs under it, and the only way out a cross in the corner.
///
/// It is reached two ways. The barn stands on the meadow's map beside the orchard, and once that
/// stop has been penned, tapping it walks straight in — there is no puzzle between a player and
/// their hats. The card in settings is the other way, for a player who is nowhere near the
/// meadow's map when the urge takes them.
@MainActor
struct DressingBarnView: View {
    @Environment(\.dismiss) private var dismiss

    /// How many daily puzzles have been held on time, which is what opens the last three pegs.
    /// Handed in, and with no default, so that nobody can open the barn and forget to say.
    let daysHeld: Int
    /// What the pig is wearing. The shared one by default — dressing her here is meant to dress
    /// her everywhere — and handed in by the previews, which must not leave a hat on the pig of
    /// whoever is running them.
    var wardrobe: PigWardrobe = .shared
    var haptics: Haptics = .shared
    /// Whether the barn opens scrolled to its foot rather than its head. Only a screenshot run
    /// asks for it: the earned pegs are the last thing on the page, and a camera cannot scroll.
    var opensAtTheFoot = false

    /// The free pegs, in the order the wardrobe hangs them, with the bare one at the front.
    private var pegs: [PigOutfit] { [.asSheComes] + PigOutfit.free }

    /// How large the pig is drawn on the mirror and on a peg.
    private static let mirrorSize: CGFloat = 124
    private static let pegSize: CGFloat = 46

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [GamePalette.mudLit, GamePalette.mud],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    // One column with the mirror and the pegs, the way the settings page is.
                    .keptToAColumn()

                ScrollView {
                    VStack(spacing: 16) {
                        mirror
                        rail
                        earnedRail
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                    .keptToAColumn()
                }
                .scrollBounceBehavior(.basedOnSize)
                .defaultScrollAnchor(opensAtTheFoot ? UnitPoint.bottom : nil)
            }
        }
        // The barn is painted in one light, the way every board in the game is.
        .staysInDaylight()
    }

    // MARK: - Pieces

    private var header: some View {
        HStack(spacing: 12) {
            Text("Dressing Barn")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundStyle(GamePalette.post)

            Spacer(minLength: 0)

            Button {
                haptics.tap(.light)
                Sounds.play(.press)
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(GamePalette.post.opacity(0.6))
                    .frame(width: 34, height: 34)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close the dressing barn")
        }
        .padding(.horizontal, 20)
        .padding(.top, 22)
        .padding(.bottom, 16)
    }

    /// The pig, full height, in whatever is on her: the one place in the game she stands still
    /// long enough to be looked at.
    private var mirror: some View {
        card {
            VStack(spacing: 10) {
                DressedAnimal(animal: .pig, size: Self.mirrorSize, outfit: wardrobe.outfit)
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 8)
                    .padding(.top, 6)
                    // Room under her for whatever hangs below her chin, since the garment is
                    // laid over her rather than stacked with her and so asks for none of its
                    // own. Reserved for the deepest peg in the wardrobe rather than for the one
                    // she has on, so the mirror does not jump as outfits are tried on.
                    .padding(.bottom, Self.mirrorSize * PigOutfit.deepestOverhang)
                    // The whole point of the screen, so it is said out loud as well as drawn.
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(wardrobe.outfit.spoken)
                    // A new outfit arrives with a bounce rather than appearing, so a tap on a
                    // peg is answered here as well as there.
                    .animation(.spring(duration: 0.35, bounce: 0.45), value: wardrobe.outfit)

                Text(wardrobe.outfit.name)
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .foregroundStyle(GamePalette.post)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Every peg that is hers for the asking. Each one is the pig in that outfit rather than the
    /// garment on its own, because what a player is choosing between is so many pigs and not so
    /// many hats — and each says nothing but its name, since a picture of the pig in the thing
    /// is a better account of it than a line of writing under the picture.
    private var rail: some View {
        card {
            Text("The pegs")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            wall(of: pegs)
        }
    }

    /// The three the daily puzzle hangs up, on a card of their own under the rest: they are the
    /// only pegs with anything to say beside their name, and a peg with a count under it would
    /// stand taller than its neighbours on a wall it shared.
    private var earnedRail: some View {
        card {
            Text("Earned with daily puzzles")
                .font(.headline.weight(.heavy))
                .foregroundStyle(GamePalette.post)

            // What counts, said once here rather than on every peg, because the archive looks
            // as though it ought to and does not.
            Text(
                """
                Hold a daily puzzle on its day, or the day after, and it counts. \
                A missed day takes nothing away.
                """
            )
            .font(.footnote.weight(.semibold))
            .foregroundStyle(GamePalette.post.opacity(0.7))
            .fixedSize(horizontal: false, vertical: true)

            wall(of: PigOutfit.earned)
        }
    }

    private func wall(of pegs: [PigOutfit]) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 96), spacing: 10)],
            spacing: 10
        ) {
            ForEach(pegs) { outfit in
                peg(outfit)
            }
        }
        .padding(.top, 4)
    }

    /// Whether a peg is still shut. Never the one she is wearing, whatever the count says: a
    /// lock on something already on her would be the barn arguing with its own mirror.
    private func isLocked(_ outfit: PigOutfit) -> Bool {
        wardrobe.outfit != outfit && !outfit.isUnlocked(daysHeld: daysHeld)
    }

    /// The count under an earned peg: how far along it is while it is shut, and what it took
    /// once it is open.
    private func tally(for milestone: DailyMilestone, isLocked: Bool) -> String {
        isLocked
            ? String(localized: "\(daysHeld) of \(milestone.days) daily puzzles")
            : String(localized: "\(milestone.days) daily puzzles")
    }

    /// What a screen reader adds to a peg's name: that it is on her, or that it is shut and what
    /// opens it.
    private func spokenStanding(of outfit: PigOutfit) -> String {
        if wardrobe.outfit == outfit { return String(localized: "Worn") }
        guard isLocked(outfit), let milestone = outfit.milestone else { return "" }
        return String(localized: """
            Locked until \(milestone.days) daily puzzles are held, \(daysHeld) so far
            """)
    }

    private func peg(_ outfit: PigOutfit) -> some View {
        let worn = wardrobe.outfit == outfit
        let locked = isLocked(outfit)

        return Button {
            wear(outfit)
        } label: {
            VStack(spacing: 6) {
                DressedAnimal(animal: .pig, size: Self.pegSize, outfit: outfit)
                    // The same room under her the mirror leaves, so a boot does not land on
                    // the name of the peg it is hanging from. Aligned to the top, or the extra
                    // height would be shared out above and below and only half of it would fall
                    // where the boot is.
                    .frame(
                        height: Self.pegSize * (1.26 + PigOutfit.deepestOverhang),
                        alignment: .top
                    )
                    .opacity(locked ? 0.4 : 1)

                Text(outfit.name)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(GamePalette.post)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .opacity(locked ? 0.6 : 1)

                if let milestone = outfit.milestone {
                    Text(tally(for: milestone, isLocked: locked))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(GamePalette.post.opacity(0.7))
                        .multilineTextAlignment(.center)
                        // Two lines whatever it says, so the three of them stand level.
                        .lineLimit(2, reservesSpace: true)
                        .minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 6)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(worn ? GamePalette.pen.opacity(0.35) : GamePalette.mud.opacity(0.5))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(
                        worn ? GamePalette.clay : GamePalette.post.opacity(0.12),
                        lineWidth: worn ? 3 : 1
                    )
            )
            // The tick, where a signpost would carry its stars: the one peg in the barn that
            // is already on her.
            .overlay(alignment: .topTrailing) {
                if worn {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 17, weight: .black))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(GamePalette.cream, GamePalette.clover)
                        .padding(5)
                } else if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 13, weight: .black))
                        .foregroundStyle(GamePalette.post.opacity(0.6))
                        .padding(7)
                }
            }
        }
        .buttonStyle(SignpostButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(outfit.spoken)
        .accessibilityValue(spokenStanding(of: outfit))
        .accessibilityAddTraits(worn ? [.isButton, .isSelected] : .isButton)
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
        .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
    }

    // MARK: - Dressing her

    /// Takes a peg off the wall and puts it on the pig. Tapping the one she is already wearing
    /// is not nothing — it still answers in the hand — but it is not counted twice. Tapping one
    /// that is still shut gets the same no the board gives a tile it will not fence, and leaves
    /// her as she is.
    private func wear(_ outfit: PigOutfit) {
        guard outfit != wardrobe.outfit else {
            haptics.tap(.light)
            Sounds.play(.press)
            return
        }
        guard wardrobe.wear(outfit, daysHeld: daysHeld) else {
            haptics.buzz(.warning)
            Sounds.play(.refusal)
            return
        }
        haptics.tap(.medium)
        Sounds.play(.callout)
        Analytics.record(.outfitWorn(outfit.rawValue))
    }
}

#Preview("Wearing something") {
    DressingBarnView(daysHeld: 12, wardrobe: .remembering(.topHat))
}

#Preview("Nothing on her yet") {
    DressingBarnView(daysHeld: 0, wardrobe: .remembering())
}

#Preview("All of it earned") {
    DressingBarnView(daysHeld: 100, wardrobe: .remembering(.wings), opensAtTheFoot: true)
}
