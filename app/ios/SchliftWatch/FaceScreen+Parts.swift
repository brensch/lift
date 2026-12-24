import SwiftUI

/// The stage a face is drawn in: its name, its colour, the ink on it, its clock.
struct WatchStage {
    let label: String
    let color: Color
    let ink: Color
    let timer: String
}

/// The face's colours: the app's, or dimmed for always-on, where the same face is
/// drawn as grey lines and text on black with nothing filled.
struct FaceColors {
    let ground: Color
    let hairline: Color
    let rule: Color
    let text: Color
    let muted: Color
    let dim: Bool

    static let lit = FaceColors(
        ground: WatchPalette.ground, hairline: WatchPalette.hairline,
        rule: WatchPalette.rule, text: WatchPalette.text, muted: WatchPalette.muted, dim: false
    )
    static let dimmed = FaceColors(
        ground: WatchPalette.ground, hairline: WatchPalette.ambientLine,
        rule: WatchPalette.ambientLine, text: WatchPalette.ambientText, muted: WatchPalette.ambientText,
        dim: true
    )
}

/// The weight's press lights its whole panel orange, edge to edge.
struct PanelPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? WatchPalette.lifting : Color.clear)
    }
}

/// How a set circle is drawn: the phone's SetCircle colours.
struct CircleLook {
    let fill: Color
    let ring: Color
    let ink: Color
}

func circleLook(_ state: Workout_V1_WearCircleState, stage: Color, colors: FaceColors) -> CircleLook {
    if colors.dim {
        // Dimmed, every circle is an outline: no lit discs.
        return CircleLook(fill: .clear, ring: colors.rule, ink: colors.text)
    }
    switch state {
    case .next:
        // The resting blue is lifted to read on black.
        let ink = stage == WatchPalette.resting ? WatchPalette.restingInk : stage
        return CircleLook(fill: .clear, ring: ink, ink: ink)
    case .lifting:
        return CircleLook(fill: WatchPalette.lifting, ring: WatchPalette.lifting, ink: WatchPalette.ink)
    case .full:
        return CircleLook(fill: WatchPalette.text, ring: WatchPalette.text, ink: WatchPalette.ground)
    case .short:
        return CircleLook(fill: WatchPalette.effort, ring: WatchPalette.effort, ink: WatchPalette.ink)
    case .zero:
        return CircleLook(fill: .clear, ring: WatchPalette.effort, ink: WatchPalette.effort)
    case .skipped:
        return CircleLook(fill: .clear, ring: WatchPalette.hairline, ink: WatchPalette.muted)
    default:
        return CircleLook(fill: .clear, ring: WatchPalette.rule, ink: WatchPalette.muted)
    }
}

/// The stage the snapshot is in, at [nowMs]; `dim` on a face redrawn about once a minute.
func watchStage(_ snapshot: Workout_V1_WearWorkoutSnapshot, nowMs: Int64, dim: Bool) -> WatchStage {
    let card = snapshot.youCard
    let onDark = WatchPalette.onDark
    switch snapshot.state {
    case .lifting:
        // Get ready through a paced set's count-in, whatever it was when the phone sent this;
        // dimmed, it would still say so a minute later.
        let label = Pace(snapshot).map { !dim && $0.countIn(nowMs) > 0 ? WatchCopy.getReady : WatchCopy.lifting }
        return WatchStage(
            label: label ?? card.stateLabel, color: WatchPalette.lifting, ink: onDark,
            timer: deriveLiftingTimer(snapshot, nowMs: nowMs)
        )
    case .resting, .yapping:
        let rest = deriveRestTimer(snapshot, nowMs: nowMs)
        if rest.restEnded {
            let label = card.yappingLabel.isEmpty ? card.stateLabel : card.yappingLabel
            return WatchStage(label: label, color: WatchPalette.yapping, ink: onDark, timer: rest.text)
        }
        return WatchStage(label: card.stateLabel, color: WatchPalette.resting, ink: onDark, timer: rest.text)
    default:
        return WatchStage(label: card.stateLabel, color: WatchPalette.ready, ink: onDark, timer: "")
    }
}

/// Rest on the dimmed face, in whole minutes: it is redrawn about once a minute, so
/// seconds would be wrong most of the time. `until` is when rest ends, which stays right
/// however late the redraw comes.
struct AmbientRest {
    let minutes: String
    let until: String
}

func ambientRestFor(_ snapshot: Workout_V1_WearWorkoutSnapshot, nowMs: Int64, now: Date) -> AmbientRest? {
    guard snapshot.state == .resting || snapshot.state == .yapping, snapshot.restUntilMs > 0 else { return nil }
    let words = snapshot.ambientCopy
    let minuteMs: Int64 = 60000
    let leftMs = snapshot.restUntilMs - nowMs
    let minutes: String
    if leftMs > minuteMs {
        minutes = words.minLeft.replacingOccurrences(of: "{n}", with: "\((leftMs + minuteMs - 1) / minuteMs)")
    } else if leftMs > 0 {
        minutes = words.underAMin
    } else {
        let over = max(1, (-leftMs + minuteMs - 1) / minuteMs)
        minutes = words.minOver.replacingOccurrences(of: "{n}", with: "\(over)")
    }
    // `nowMs` is `now` on the phone's clock, so the end on this watch's is `now` + what is left.
    let endsAt = now.addingTimeInterval(TimeInterval(leftMs) / 1000)
    let time = endsAt.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute())
    // Once rest is over its end is past: no "till".
    let until = leftMs > 0 ? words.restUntil.replacingOccurrences(of: "{time}", with: time) : ""
    return AmbientRest(minutes: minutes, until: until)
}

/// One end of the bar, loaded: the bar running in from the left for `lead`
/// (the screen's edge to the content), then the plates from the heaviest to
/// the lightest, then the sleeve's tip. Past four plates each is drawn
/// thinner, so a heavy bar leaves room for what is beside it.
func watchHalfBar(plates: [Workout_V1_WearPlate], height: CGFloat, lead: CGFloat) -> some View {
    let count = CGFloat(plates.count)
    let squeeze = count > 4 ? max(4 / count, 0.5) : 1
    let steel = height * 0.08
    return HStack(spacing: 1) {
        Rectangle().fill(WatchPalette.muted).frame(width: lead, height: steel)
        ForEach(Array(plates.enumerated()), id: \.offset) { _, plate in
            Rectangle()
                .fill(onBlack(plate.colorHex))
                .frame(
                    width: height * (0.07 + 0.09 * CGFloat(plate.size)) * squeeze,
                    height: height * (0.45 + 0.55 * CGFloat(plate.size))
                )
        }
        Rectangle().fill(WatchPalette.muted).frame(width: height * 0.14, height: steel)
    }
}

/// A plate's colour from "#RRGGBB"; one too dark to see on black, in grey.
private func onBlack(_ hex: String) -> Color {
    let rgb = UInt32(hex.hasPrefix("#") ? String(hex.dropFirst()) : hex, radix: 16) ?? 0
    let light = [(16, 0.2126), (8, 0.7152), (0, 0.0722)].reduce(0.0) { sum, part in
        sum + pow(Double((rgb >> UInt32(part.0)) & 0xFF) / 255, 2.2) * part.1
    }
    return light < 0.04 ? WatchPalette.rule : Color(hex: hex)
}

/// The banner's question after a set that asks how it went: the phone's words, easy /
/// perfect / hard and the reps as buttons, and a quiet skip that puts it away.
struct QuestionScreen: View {
    let question: Workout_V1_WearQuestion
    /// The asked set as it was done: its reps button takes its colour, short
    /// of them in the effort colour, as its circle.
    let setState: Workout_V1_WearCircleState
    let onAnswer: (Workout_V1_QuickAnswer) -> Void
    let onSkip: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text(question.title)
                    .font(textFontName(size: 15, weight: .bold))
                    .foregroundColor(WatchPalette.text)
                    .multilineTextAlignment(.center)
                    .watchAutoShrink(lines: 2)
                ForEach(question.answers, id: \.label) { answer in
                    let look = answer.answer == .oneLess
                        ? circleLook(setState, stage: WatchPalette.ready, colors: .lit)
                        : CircleLook(fill: WatchPalette.ready, ring: WatchPalette.ready, ink: WatchPalette.onDark)
                    Button {
                        onAnswer(answer.answer)
                    } label: {
                        Text(answer.label)
                            .font(textFontName(size: 17, weight: .bold))
                            .foregroundColor(look.ink)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(look.fill)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(look.ring, lineWidth: 2))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
                Button(action: onSkip, label: {
                    Text(question.skipLabel)
                        .font(textFontName(size: 13))
                        .foregroundColor(WatchPalette.muted)
                })
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
        }
        .background(WatchPalette.ground.ignoresSafeArea())
    }
}

/// What an answer made next time, for a few seconds: "Squat 🍰" over "Next time: 160 lb
/// × 5". A tap goes on at once.
struct ToldScreen: View {
    let told: Workout_V1_WearTold
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                Text(told.title)
                    .font(textFontName(size: 15))
                    .foregroundColor(WatchPalette.muted)
                    .watchAutoShrink(lines: 2)
                Text(told.text)
                    .font(textFontName(size: 20, weight: .bold))
                    .foregroundColor(WatchPalette.text)
                    .watchAutoShrink(lines: 2)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .background(WatchPalette.ground.ignoresSafeArea())
    }
}

/// A circle in `state` as `content` draws it in its look; the one being lifted at a pace,
/// on a lit face, empty and over that full, up from the bottom through each rep, a step
/// each second as its clock turns, as the phone's.
struct RepFill<Content: View>: View {
    let state: Workout_V1_WearCircleState
    /// How far up the set being lifted is full; nil for one with no pace.
    let fill: Double?
    let stage: WatchStage
    let colors: FaceColors
    @ViewBuilder let content: (CircleLook) -> Content

    var body: some View {
        let full = circleLook(state, stage: stage.color, colors: colors)
        if let fill, state == .lifting, !colors.dim {
            content(circleLook(.next, stage: stage.color, colors: colors)).overlay {
                content(full)
                    .mask {
                        GeometryReader { geo in
                            Rectangle()
                                .frame(height: geo.size.height * fill)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                    }
                    .accessibilityHidden(true)
            }
        } else {
            content(full)
        }
    }
}
