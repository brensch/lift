import SwiftUI

/// The phone app's fonts, registered via Info.plist UIAppFonts (the files sit at the
/// bundle's root): DM Sans for words, DM Mono for numbers, each by its PostScript
/// name. DM Mono stops at medium, so bold numbers are its medium, as on the phone.
func textFontName(size: CGFloat, weight: Font.Weight = .medium) -> Font {
    .custom(weight == .bold ? "DMSans-Bold" : "DMSans-Medium", size: size)
}

func monoFontName(size: CGFloat, weight: Font.Weight = .bold) -> Font {
    .custom(weight == .regular ? "DMMono-Regular" : "DMMono-Medium", size: size)
}

/// Routes the phone's snapshot to one of the screens. The phone is authoritative:
/// every string is laid out as sent and every tap is an intent back to it.
struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.isLuminanceReduced) var isLuminanceReduced
    @EnvironmentObject var connector: PhoneConnector
    /// The question put away here (skip); the phone closes it at the next set.
    @State private var skipped = ""
    /// Whether a touch now may be the one that woke the dimmed screen.
    @State private var waking = false
    /// What an answer made next time, tapped away here, by when it ends.
    @State private var toldAway: Int64 = 0

    /// When rest ends (or ended), on this watch's clock.
    private var restBoundaryDate: Date? {
        guard let snapshot = connector.snapshot,
              snapshot.state == .resting || snapshot.state == .yapping,
              snapshot.restUntilMs > 0
        else {
            return nil
        }
        return connector.clock.watchDate(ofPhoneMs: snapshot.restUntilMs)
    }

    /// What the face's ticking readouts count from or to, on this watch's clock: the
    /// workout's start (its length) and the stage's (rest's end, or the set's start).
    /// Each readout turns over on a whole second from its own.
    private var readoutOrigins: [Date] {
        guard let snapshot = connector.snapshot else { return [] }
        var originsMs = [snapshot.workoutStartedAtMs]
        switch snapshot.state {
        case .resting, .yapping:
            originsMs.append(snapshot.restUntilMs)
        case .lifting:
            originsMs.append(snapshot.liftingStartedAtMs)
            // A pace of a part of a second: some reps turn between the clock's seconds.
            if snapshot.liftingRepMs % 1000 != 0 {
                originsMs.append(snapshot.liftingStartedAtMs + 500)
            }
        default:
            break
        }
        return originsMs.filter { $0 > 0 }.map { connector.clock.watchDate(ofPhoneMs: $0) }
    }

    var body: some View {
        let schedule = WatchSchedule(
            origins: readoutOrigins,
            restBoundary: restBoundaryDate,
            ambient: isLuminanceReduced
        )
        return TimelineView(schedule) { context in
            Group {
                if let snapshot = connector.snapshot, !endedLocally(snapshot) {
                    if let update = WearProtocol.updateNeeded(snapshot) {
                        UpdateScreen(updateNeeded: update)
                    } else {
                        workoutView(snapshot, now: context.date)
                    }
                } else {
                    IdleScreen()
                }
            }
        }
        .onAppear {
            connector.setUIVisible(true)
        }
        .onDisappear {
            connector.setUIVisible(false)
        }
        .onChange(of: scenePhase) { newPhase in
            connector.setUIVisible(newPhase == .active)
        }
        // The tap that wakes a dimmed screen does only that. The screen may light before it
        // hands the touch over, so none counts for a moment after either.
        .allowsHitTesting(!isLuminanceReduced && !waking)
        .task(id: isLuminanceReduced) {
            if isLuminanceReduced {
                waking = true
            } else if waking {
                try? await Task.sleep(nanoseconds: 300_000_000)
                if !Task.isCancelled {
                    waking = false
                }
            }
        }
        .onChange(of: isLuminanceReduced) { reduced in
            if !reduced {
                connector.setUIVisible(true)
            }
        }
    }

    /// Ended from the watch (End workout tapped) or by the phone's dedicated end command:
    /// `endLocalSession` records the id the instant it happens, so the watch returns to
    /// idle without waiting for the phone to echo a fresh snapshot.
    private func endedLocally(_ snapshot: Workout_V1_WearWorkoutSnapshot) -> Bool {
        !connector.endedWorkoutID.isEmpty && connector.endedWorkoutID == snapshot.workoutID
    }

    @ViewBuilder
    private func workoutView(_ heard: Workout_V1_WearWorkoutSnapshot, now: Date) -> some View {
        // A set just done is drawn as it was done, and as tapped, until its window is over.
        let snapshot = isLuminanceReduced ? heard : connector.justDone?.drawn(on: heard)
            ?? connector.uncounted?.counted(on: heard) ?? heard
        // One face for every live state, and Done at the end; a set just done that
        // asks how it went asks first.
        if snapshot.hasQuestion, snapshot.question.setID != skipped, !isLuminanceReduced {
            QuestionScreen(
                question: snapshot.question,
                setState: snapshot.circles.first { $0.setID == snapshot.question.setID }?.state ?? .full,
                onAnswer: { answer in
                    connector.sendAnswer(setID: snapshot.question.setID, answer: answer)
                },
                onSkip: { skipped = snapshot.question.setID }
            )
        } else if snapshot.hasTold, snapshot.told.untilMs != toldAway, !isLuminanceReduced,
                  now < connector.clock.watchDate(ofPhoneMs: snapshot.told.untilMs)
        {
            ToldScreen(told: snapshot.told) { toldAway = snapshot.told.untilMs }
        } else {
            switch snapshot.state {
            case .allDone where snapshot.hasCompletionSummary:
                WorkoutDoneScreen(snapshot: snapshot, now: now)
            default:
                FaceScreen(snapshot: snapshot, now: now)
            }
        }
    }
}

/// No snapshot: the phone has no workout running, or has not reached us yet.
struct IdleScreen: View {
    var body: some View {
        MessageScreen(text: WatchCopy.openPhone)
    }
}

/// A workout from a phone on another version: the older app wants updating.
struct UpdateScreen: View {
    let updateNeeded: UpdateNeeded

    var body: some View {
        switch updateNeeded {
        case .phone:
            MessageScreen(text: WatchCopy.updatePhone)
        case .watch:
            MessageScreen(text: WatchCopy.updateWatch)
        }
    }
}

private struct MessageScreen: View {
    let text: String

    var body: some View {
        Text(text)
            .font(textFontName(size: 15))
            .foregroundColor(WatchPalette.muted)
            .watchAutoShrink(lines: 2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WatchPalette.ground.ignoresSafeArea())
    }
}

extension View {
    func watchAutoShrink(lines: Int = 1, minScale: CGFloat = 0.5) -> some View {
        lineLimit(lines)
            .minimumScaleFactor(minScale)
            .allowsTightening(true)
    }
}

/// When the face is redrawn. Lit, each time one of its readouts turns over: a moment
/// past each whole second from each readout's origin (`origins`, this watch's clock),
/// so a count changes on its own second rather than up to a second late, and rest's
/// end (an origin while resting) is drawn the moment it comes. Dimmed, about once a
/// minute.
struct WatchSchedule: TimelineSchedule {
    let origins: [Date]
    let restBoundary: Date?
    let ambient: Bool

    /// How far past a turn the face is drawn, so the count drawn has turned.
    private static let past: TimeInterval = 0.02

    func entries(from startDate: Date, mode _: TimelineScheduleMode) -> AnyIterator<Date> {
        if ambient {
            return ambientEntries(from: startDate)
        }
        // With nothing counting, plain seconds from now.
        var ticks = (origins.isEmpty ? [startDate] : origins).map { Self.nextSecond(of: $0, after: startDate) }
        var first = true
        return AnyIterator {
            if first {
                first = false
                return startDate
            }
            guard let entry = ticks.min() else { return nil }
            // Every origin turning over at this moment (two on the same phase) is
            // drawn by this one entry.
            for index in ticks.indices where ticks[index].timeIntervalSince(entry) < 0.005 {
                ticks[index] = ticks[index].addingTimeInterval(1)
            }
            return entry
        }
    }

    /// The first whole second from [anchor] after [date], plus a moment.
    private static func nextSecond(of anchor: Date, after date: Date) -> Date {
        let phase = anchor.timeIntervalSince(date).truncatingRemainder(dividingBy: 1)
        return date.addingTimeInterval((phase <= 0 ? phase + 1 : phase) + past)
    }

    /// Dimmed, the face is redrawn about once a minute: on each whole minute of rest (so
    /// its minute count turns over on time) and on the clock's minute (the face shows the
    /// time), whichever comes next. A moment past the turn, so the count has changed.
    private func ambientEntries(from startDate: Date) -> AnyIterator<Date> {
        let clock = Date(timeIntervalSinceReferenceDate: 0)
        var restTick = restBoundary.map { Self.nextTurn(of: $0, after: startDate) }
        var clockTick = Self.nextTurn(of: clock, after: startDate)
        var first = true
        return AnyIterator {
            if first {
                first = false
                return startDate
            }
            if let rest = restTick, rest < clockTick {
                restTick = rest.addingTimeInterval(60)
                return rest
            }
            let entry = clockTick
            clockTick = clockTick.addingTimeInterval(60)
            return entry
        }
    }

    /// The first whole minute from [anchor] after [date], plus a moment.
    private static func nextTurn(of anchor: Date, after date: Date) -> Date {
        let phase = anchor.timeIntervalSince(date).truncatingRemainder(dividingBy: 60)
        return date.addingTimeInterval((phase <= 0 ? phase + 60 : phase) + 0.3)
    }
}
