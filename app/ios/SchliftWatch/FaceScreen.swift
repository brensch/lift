import SwiftUI

/// The watch face, one layout for every live state: the phone's status box stacked for
/// the wrist, panels split by thin lines. From the top: the exercise's set circles,
/// tappable unless a first time waits; the band (the stage, up next when it's you, its
/// clock), its colour draining off while you rest; the exercise and set; the weight (tap
/// it for the plates) × the reps in the set's circle; heart rate | workout length | the
/// time. On a first-time set the weight row says to open the phone and no tap touches a
/// set.
struct FaceScreen: View {
    @EnvironmentObject private var connector: PhoneConnector
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let snapshot: Workout_V1_WearWorkoutSnapshot
    let now: Date

    @State private var showPlates = debugShowsPlates

    private var card: Workout_V1_WearStatusCard {
        snapshot.youCard
    }

    private var primary: Workout_V1_WearAction? {
        snapshot.actions.first { $0.type == .completeSet }
            ?? snapshot.actions.first { $0.type == .startSet }
    }

    /// The set just done, while a tap on it is a rep; none dimmed.
    private var held: JustDone? {
        isLuminanceReduced ? nil : connector.justDone
    }

    /// The set in hand: the one being lifted, else the next.
    private var inHand: Workout_V1_WearSetCircle? {
        snapshot.circles.first { $0.state == .lifting }
            ?? snapshot.circles.first { $0.state == .next }
    }

    /// The moment drawn, on the phone's clock: what the snapshot's times are counted against.
    /// Lit, it is now: a tap redraws the face between its ticks, and the last tick's time
    /// would count a rest that has just begun as longer than it is.
    private var nowMs: Int64 {
        isLuminanceReduced ? connector.clock.phoneMs(of: now) : connector.phoneNowMs()
    }

    /// Dimmed (always-on), the same face in grey on black. It is redrawn about once a
    /// minute, so rest is counted in minutes and nothing ticks seconds.
    private var colors: FaceColors {
        isLuminanceReduced ? .dimmed : .lit
    }

    var body: some View {
        face
            // A tap on the dimmed face wakes it, and does nothing else.
            .allowsHitTesting(!isLuminanceReduced)
            // The system sheet: slides over the face, closes with its own button.
            .sheet(isPresented: $showPlates) {
                PlateScreen(card: card)
            }
    }

    // MARK: - The stage

    /// What drains the band, in ms on the phone's clock: a rest, from the end of the last
    /// set to the rest's end, or a timed or a paced set, from its start to its end.
    private var drainSpan: ClosedRange<Int64>? {
        let start: Int64
        let end: Int64
        switch snapshot.state {
        case .resting, .yapping:
            start = snapshot.lastSetEndedAtMs
            end = snapshot.restUntilMs
        case .lifting:
            start = snapshot.liftingStartedAtMs
            end = setEndMs(snapshot) ?? 0
        default:
            return nil
        }
        guard start > 0, end > start, nowMs < end else { return nil }
        return start ... end
    }

    private func bandFill(nowMs: Int64) -> Double {
        guard let span = drainSpan else { return 1 }
        let left = Double(span.upperBound - nowMs) / Double(span.upperBound - span.lowerBound)
        return min(max(left, 0), 1)
    }

    private var gotText: String? {
        gotSoFar(snapshot, nowMs: nowMs, dim: colors.dim)
    }

    private var stage: WatchStage {
        let stage = watchStage(snapshot, nowMs: nowMs, dim: colors.dim)
        guard colors.dim else { return stage }
        return WatchStage(label: stage.label, color: .black, ink: colors.text, timer: ambientRest?.minutes ?? "")
    }

    private var ambientRest: AmbientRest? {
        ambientRestFor(snapshot, nowMs: nowMs, now: now)
    }

    /// A first-time set waits on the phone: no tap on the face touches a set.
    private func tapSet(_ circle: Workout_V1_WearSetCircle) {
        if circle.setID == held?.setID {
            connector.tapJustDone()
            return
        }
        guard !card.firstTime else { return }
        connector.sendTap(circle: circle)
    }

    /// The rep circle takes a rep off the set just done, or taps the set in hand, or does
    /// the next thing there is to do.
    private func tapRep() {
        if held != nil {
            connector.tapJustDone()
            return
        }
        guard !card.firstTime else { return }
        if let set = inHand {
            tapSet(set)
        } else if let action = primary {
            connector.sendIntent(action: action)
        }
    }

    // MARK: - Layout

    private var face: some View {
        let stage = stage
        return GeometryReader { geo in
            // Read inside the safe area, where its insets are known (a view
            // that ignores them is told they are nothing). The rows share
            // the safe area and some of its edges, the weight the biggest
            // part: up into the system clock's strip to just under its
            // digits, and down to half the bottom inset, leaving a gap of
            // ground above the screen's rounded corners. The five lines
            // first.
            let raise = geo.safeAreaInsets.top * 0.4
            let down = geo.safeAreaInsets.bottom * 0.5
            let total = geo.size.height + raise + down
            let height = max(total - 5, 0)
            VStack(spacing: 0) {
                setRow(stage: stage, height: height * 0.20)
                line(colors.hairline)
                band(stage: stage, height: height * 0.22)
                line(colors.hairline)
                exerciseRow(height: height * 0.13)
                line(colors.hairline)
                if card.firstTimeText.isEmpty {
                    weightRow(stage: stage, height: height * 0.30)
                } else {
                    firstTimeRow(height: height * 0.30)
                }
                line(colors.hairline)
                stats(height: height * 0.15)
                line(colors.hairline)
            }
            .frame(height: total, alignment: .top)
            .offset(y: -raise)
        }
        // Rows and lines run to the screen's sides; the text keeps its own
        // padding.
        .ignoresSafeArea(edges: .horizontal)
        .background(colors.ground.ignoresSafeArea())
    }

    /// The exercise's sets, tappable unless a first time waits, scrolled to the one in hand.
    private func setRow(stage: WatchStage, height: CGFloat) -> some View {
        let size = height * 0.8
        let current = inHand?.setID
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: size * 0.12) {
                    ForEach(snapshot.circles, id: \.setID) { circle in
                        setCircle(circle, stage: stage, size: circle.warmup ? size * 0.84 : size)
                            .id(circle.setID)
                    }
                }
                .padding(.horizontal, 8)
                .frame(height: height)
            }
            .onAppear { proxy.scrollTo(current, anchor: .center) }
            .onChange(of: current) { setID in
                withAnimation { proxy.scrollTo(setID, anchor: .center) }
            }
        }
        .frame(height: height)
    }

    private func setCircle(_ circle: Workout_V1_WearSetCircle, stage: WatchStage, size: CGFloat) -> some View {
        Button {
            tapSet(circle)
        } label: {
            RepFill(state: circle.state, fill: Pace(snapshot)?.fill(nowMs), stage: stage, colors: colors) { look in
                Text(circle.state == .lifting ? gotText ?? circle.text : circle.text)
                    .font(monoFontName(size: size * 0.5))
                    .foregroundColor(look.ink)
                    .watchAutoShrink(minScale: 0.5)
                    .frame(width: size, height: size)
                    .background(Circle().fill(look.fill))
                    .overlay(Circle().strokeBorder(look.ring, lineWidth: circle.state == .next ? 2.5 : 1.5))
            }
        }
        .buttonStyle(.plain)
        // The set just done takes its reps while its Done is on its way.
        .disabled((connector.isActionPending || card.firstTime) && circle.setID != held?.setID)
    }

    /// The phone's status band: the stage, up next when it's you, its clock. Through a
    /// rest or a timed set the stage colour drains off it, leaving it darkened.
    private func band(stage: WatchStage, height: CGFloat) -> some View {
        // Never touching: the label shrinks before it meets the clock.
        HStack(spacing: height * 0.15) {
            Text(stage.label)
                .font(textFontName(size: height * 0.42, weight: .bold))
                .foregroundColor(stage.ink)
                .watchAutoShrink(minScale: 0.4)
                .padding(.leading, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !stage.timer.isEmpty {
                Text(stage.timer)
                    .font(monoFontName(size: height * 0.66))
                    .foregroundColor(stage.ink)
                    .watchAutoShrink(minScale: 0.4)
                    .layoutPriority(1)
                    .padding(.trailing, 8)
            }
        }
        .frame(height: height)
        .background(
            // A rest or a timed set drains the band a step each second, on the
            // screen's own tick as its clock turns: nothing redraws between.
            GeometryReader { geo in
                bandLayers(stage: stage, width: geo.size.width)
            }
        )
    }

    private func bandLayers(stage: WatchStage, width: CGFloat) -> some View {
        // Drawn on the screen's tick, a moment past the clock's second: now.
        let fill = bandFill(nowMs: connector.phoneNowMs())
        return ZStack(alignment: .leading) {
            Rectangle().fill(colors.ground)
            Rectangle().fill(stage.color.opacity(fill < 1 ? 0.4 : 1))
            Rectangle().fill(stage.color).frame(width: width * fill)
        }
    }

    private var exerciseLine: String {
        [card.exerciseName, card.setLine].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func exerciseRow(height: CGFloat) -> some View {
        HStack(spacing: 4) {
            Text(exerciseLine)
                .font(textFontName(size: height * 0.52))
                .foregroundColor(colors.muted)
                .watchAutoShrink(minScale: 0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            // In a session: who lifts next, hard right. "Next" and their
            // emoji.
            if !snapshot.upNextText.isEmpty {
                Text(snapshot.upNextText)
                    .font(textFontName(size: height * 0.52))
                    .foregroundColor(colors.text)
                    .lineLimit(1)
                // Their emoji, a little bigger than the word.
                Text(snapshot.upNextEmoji)
                    .font(.system(size: height * 0.64))
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: height)
    }

    private var weightText: String {
        card.weightText.isEmpty ? card.setText : card.weightText
    }

    /// The weight (tap it for the plates) × the reps, in the set's circle.
    private func weightRow(stage: WatchStage, height: CGFloat) -> some View {
        HStack(spacing: 6) {
            Button {
                if !card.platesText.isEmpty {
                    showPlates = true
                }
            } label: {
                HStack(spacing: 5) {
                    // The end of the bar as it is loaded, as the phone
                    // draws it: the bar comes in from the screen's edge.
                    if !card.plates.isEmpty {
                        watchHalfBar(plates: card.plates, height: height * 0.8, lead: 10)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text(weightText)
                            .font(monoFontName(size: height * 0.66))
                            .watchAutoShrink(minScale: 0.4)
                        if !card.unitText.isEmpty {
                            Text(card.unitText).font(monoFontName(size: height * 0.24))
                        }
                    }
                }
                .foregroundColor(colors.text)
                .padding(.leading, card.plates.isEmpty ? 10 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            // The press lights the panel from the face's edge to the ×.
            .buttonStyle(PanelPressStyle())
            Text("×")
                .font(monoFontName(size: height * 0.32))
                .foregroundColor(colors.text)
            repCircle(stage: stage, size: height * 0.8)
        }
        .padding(.trailing, 10)
        .frame(height: height)
    }
}

extension FaceScreen {
    private func repCircle(stage: WatchStage, size: CGFloat) -> some View {
        // The set just done is drawn as it was done, short once a rep is tapped off.
        // Through a paced set's count-in it is an outline: not a rep yet.
        let countingIn = !colors.dim && snapshot.state == .lifting && (Pace(snapshot)?.countIn(nowMs) ?? 0) > 0
        let state = held?.state ?? (countingIn ? .next : inHand?.state) ?? .pending
        let look = circleLook(state, stage: stage.color, colors: colors)
        return Button {
            tapRep()
        } label: {
            RepFill(state: state, fill: Pace(snapshot)?.fill(nowMs), stage: stage, colors: colors) { look in
                Text(held?.reps ?? gotText ?? card.repsText)
                    .font(monoFontName(size: size * 0.5))
                    .foregroundColor(look.ink)
                    .watchAutoShrink(minScale: 0.4)
                    .frame(width: size * 0.86, height: size * 0.86)
                    .background(Circle().fill(look.fill == .clear ? colors.ground : look.fill))
            }
            .frame(width: size, height: size)
            .background(Circle().fill(look.ring))
            .overlay { held.map { WindowRing(held: $0, width: size * 0.08) } }
        }
        .buttonStyle(.plain)
        .disabled(connector.isActionPending && held == nil)
    }

    /// A first-time set's weight row: the answer is on the phone. Not tappable.
    private func firstTimeRow(height: CGFloat) -> some View {
        Text(card.firstTimeText)
            .font(textFontName(size: height * 0.42, weight: .bold))
            .foregroundColor(colors.text)
            .watchAutoShrink(minScale: 0.4)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: height)
    }

    /// Heart rate | workout length | the time.
    private func stats(height: CGFloat) -> some View {
        let bpmColor = colors.dim ? colors.muted : heartRateColor(connector.latestBpm)
        let size = height * 0.48
        return HStack(spacing: 0) {
            HStack(spacing: 2) {
                Image(systemName: "heart.fill")
                    .font(.system(size: size * 0.8))
                    .foregroundColor(bpmColor)
                statText(formatBpm(connector.latestBpm), size: size, color: bpmColor)
            }
            .frame(maxWidth: .infinity)
            Rectangle().fill(colors.hairline).frame(width: 1)
            statText(middleStat, size: size)
                .frame(maxWidth: .infinity)
            Rectangle().fill(colors.hairline).frame(width: 1)
            statText(now.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()), size: size)
                .frame(maxWidth: .infinity)
        }
        .frame(height: height)
    }

    /// Workout length; dimmed, when rest ends in place of a ticking length.
    private var middleStat: String {
        if colors.dim {
            return ambientRest?.until ?? ""
        }
        return deriveElapsedText(snapshot, nowMs: nowMs)
    }

    private func statText(_ text: String, size: CGFloat, color: Color? = nil) -> some View {
        Text(text)
            .font(monoFontName(size: size))
            .foregroundColor(color ?? colors.muted)
            .watchAutoShrink(minScale: 0.5)
    }

    private func line(_ color: Color) -> some View {
        Rectangle().fill(color).frame(height: 1)
    }
}
