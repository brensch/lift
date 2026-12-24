import SwiftUI

/// The plates for the set's weight, as the phone's edit sheet has them: the
/// end of the bar drawn loaded, the bar coming in from the screen's
/// edge, and beside it each plate size on a row of its own with how many
/// ("45×3"). All as big as this load leaves room for, so nothing scrolls or is
/// cut. Shown over the face when the weight is tapped.
struct PlateScreen: View {
    let card: Workout_V1_WearStatusCard

    /// From as big as the panel is tall to a load no bar takes: the first that fits across.
    private static let scales: [CGFloat] = [1, 0.92, 0.84, 0.76, 0.68, 0.6, 0.52, 0.44, 0.36, 0.28]

    var body: some View {
        GeometryReader { geo in
            let panel = geo.size.height * 0.72
            VStack(spacing: 0) {
                Text("\(card.weightText) \(card.unitText)")
                    .font(monoFontName(size: geo.size.height * 0.18))
                    .foregroundColor(WatchPalette.text)
                    .watchAutoShrink()
                    .padding(.horizontal, 12)
                    .frame(maxHeight: .infinity)
                Rectangle().fill(WatchPalette.hairline).frame(height: 1)
                ViewThatFits(in: .horizontal) {
                    ForEach(PlateScreen.scales, id: \.self) { scale in
                        loaded(panel: panel, scale: scale)
                    }
                }
                .frame(width: geo.size.width, height: panel)
            }
        }
        // The lines run to the screen's sides.
        .ignoresSafeArea(edges: .horizontal)
        .background(WatchPalette.ground.ignoresSafeArea())
    }

    /// The bar and the plates' numbers beside it, `scale` of the biggest they go in a panel
    /// this tall.
    private func loaded(panel: CGFloat, scale: CGFloat) -> some View {
        // An empty bar has no plates to count: it says so.
        let lines = card.plates.isEmpty ? [card.platesText] : plateCounts
        let row = min(panel * 0.26, panel * 0.94 / CGFloat(lines.count)) * scale
        return HStack(spacing: 0) {
            watchHalfBar(plates: card.plates, height: panel * 0.88 * scale, lead: 16)
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(monoFontName(size: row / 1.05))
                        .foregroundColor(WatchPalette.text)
                        .fixedSize()
                        .frame(height: row)
                }
            }
            .padding(.trailing, 12)
        }
    }

    /// Each plate size once, heaviest first; one loaded more than once says
    /// how many: "45×3", "10", "5".
    private var plateCounts: [String] {
        var lines: [String] = []
        var index = 0
        while index < card.plates.count {
            var count = 1
            while index + count < card.plates.count,
                  card.plates[index + count].label == card.plates[index].label
            {
                count += 1
            }
            let label = card.plates[index].label
            lines.append(count > 1 ? "\(label)×\(count)" : label)
            index += count
        }
        return lines
    }
}

extension View {
    /// The plates over this face, not in a sheet: they are there at once, and a tap
    /// anywhere closes them. Dimmed, the face shows.
    func plates(of card: Workout_V1_WearStatusCard, shown: Binding<Bool>, dim: Bool) -> some View {
        let isUp = shown.wrappedValue && !dim
        return ZStack {
            accessibilityHidden(isUp)
            if isUp {
                PlateScreen(card: card)
                    .contentShape(Rectangle())
                    .onTapGesture { shown.wrappedValue = false }
                    .accessibilityAction(named: Text(WatchCopy.closePlates)) { shown.wrappedValue = false }
            }
        }
    }
}

// Debug builds only: open on the plate screen when launched with SCHLIFT_PLATES=1, for
// the store screenshots (see `PhoneConnector.applyDebugLaunch`).
#if DEBUG
    let debugShowsPlates = ProcessInfo.processInfo.environment["SCHLIFT_PLATES"] == "1"
#else
    let debugShowsPlates = false
#endif
