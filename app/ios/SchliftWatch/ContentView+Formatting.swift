import SwiftUI

/// The phone app's tokens (app/lib/theme/schlift_spec.dart), on black: the stage colours
/// are the phone's, its greys turned over. The same as Wear OS's `WearPalette`.
enum WatchPalette {
    static let ground = Color.black
    static let hairline = Color(rgb: 0x4A4A44)
    static let rule = Color(rgb: 0x8A8981)
    static let text = Color(rgb: 0xEDECE5)
    static let muted = Color(rgb: 0xB7B6AC)
    static let onDark = Color.white
    /// On a lit fill (lifting, short of the target): the phone's ink.
    static let ink = Color(rgb: 0x111111)
    // As on the phone: ready is the signal orange (start the set), lifting
    // is green (under way). The inks are for text on black: the heart-rate
    // zones', the done line's and the resting ring's.
    static let ready = Color(rgb: 0xFF4F00)
    static let readyInk = Color(rgb: 0x6FBF7C)
    static let lifting = Color(rgb: 0x3D8B4A)
    static let liftingInk = Color(rgb: 0xFF7A3D)
    static let resting = Color(rgb: 0x3C5FB0)
    static let restingInk = Color(rgb: 0x8FA8E6)
    static let yapping = Color(rgb: 0xD94F8C)
    static let effort = Color(rgb: 0xD99A00) // done short of the target
    static let maxInk = Color(rgb: 0xFF6FA3)
    static let ambientText = Color(rgb: 0xB7B6AC)
    static let ambientLine = Color(rgb: 0x4A4A44)
}

extension Color {
    /// A colour from 0xRRGGBB.
    init(rgb: UInt32) {
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }

    /// A colour from "#RRGGBB"; grey if it doesn't parse.
    init(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        self.init(rgb: UInt32(digits, radix: 16) ?? 0x4A4A44)
    }
}

// Every readout below is counted at `nowMs`, the moment drawn on the phone's clock
// (`PhoneClock.phoneMs(of:)`), from the snapshot's times, which are the phone's.

/// Elapsed workout time, counted up from the workout's start; empty with no start.
func deriveElapsedText(_ snapshot: Workout_V1_WearWorkoutSnapshot, nowMs: Int64) -> String {
    guard snapshot.workoutStartedAtMs > 0 else { return "" }
    let elapsedSeconds = Int(max(0, (nowMs - snapshot.workoutStartedAtMs) / 1000))
    return formatElapsedDuration(elapsedSeconds)
}

/// The Lifting screen's timer: a count-up from Start; a timed or a paced set counts
/// down to its end instead, as on the phone.
func deriveLiftingTimer(_ snapshot: Workout_V1_WearWorkoutSnapshot, nowMs: Int64) -> String {
    guard snapshot.liftingStartedAtMs > 0 else { return "" }
    if let end = setEndMs(snapshot) {
        // Round up so the countdown reads 0:01 until it is truly over.
        return formatDuration(Int((max(0, end - nowMs) + 999) / 1000))
    }
    let seconds = Int(max(0, (nowMs - snapshot.liftingStartedAtMs) / 1000))
    return formatElapsedDuration(seconds)
}

/// The seconds got of a timed set being lifted, as its circle counts them: up to its
/// target as the clock counts down, and past it when it is as long as they can. Nil for
/// any other set.
func timedSetGot(_ snapshot: Workout_V1_WearWorkoutSnapshot, nowMs: Int64) -> Int? {
    let target = Int(snapshot.liftingTargetSeconds)
    guard snapshot.liftingStartedAtMs > 0, target > 0 else { return nil }
    let got = max(0, Int((nowMs - snapshot.liftingStartedAtMs) / 1000))
    return snapshot.circles.contains { $0.state == .lifting && $0.countsUp } ? min(3600, got) : min(target, got)
}

/// Whether a tap at `atMs` is the second of a double tap on the Start of a timed or a
/// paced set: less than a second in, it does nothing.
func tappedTooSoon(_ snapshot: Workout_V1_WearWorkoutSnapshot, atMs: Int64) -> Bool {
    setEndMs(snapshot) != nil && (0 ..< 1000).contains(atMs - snapshot.liftingStartedAtMs)
}

/// What the circle of the set being lifted counts: the seconds got of a timed one, or the
/// count-in and then the reps due of a paced one. Nil for any other set, with this watch's
/// clock behind the start, and dimmed, when it can't keep count and says the target.
func gotSoFar(_ snapshot: Workout_V1_WearWorkoutSnapshot, nowMs: Int64, dim: Bool) -> String? {
    guard !dim, snapshot.state == .lifting else { return nil }
    if let got = timedSetGot(snapshot, nowMs: nowMs) {
        return "\(got)s"
    }
    guard let pace = Pace(snapshot), nowMs >= pace.startMs else { return nil }
    let countIn = pace.countIn(nowMs)
    return countIn > 0 ? "\(countIn)" : "\(pace.repsDue(nowMs))"
}

/// The Rest screen's timer: a countdown to `restUntilMs` while it is ahead, then a
/// count-up from it (yapping) until the next Start. `restUntilMs` stays the rest's
/// end after the countdown runs out, which is what the count-up runs from.
struct RestTimer {
    let text: String
    let restEnded: Bool
}

func deriveRestTimer(_ snapshot: Workout_V1_WearWorkoutSnapshot, nowMs: Int64) -> RestTimer {
    let restUntilMs = snapshot.restUntilMs
    guard restUntilMs > 0 else {
        return RestTimer(text: "", restEnded: snapshot.state != .resting)
    }
    if nowMs < restUntilMs {
        // Round up so the countdown shows 0:01 for its last second, then flips.
        let remainingSeconds = Int((restUntilMs - nowMs + 999) / 1000)
        return RestTimer(text: formatDuration(remainingSeconds), restEnded: false)
    }
    let overSeconds = Int((nowMs - restUntilMs) / 1000)
    return RestTimer(text: formatElapsedDuration(overSeconds), restEnded: true)
}

func formatBpm(_ bpm: Double?) -> String {
    bpm.map { "\(Int($0))" } ?? "--"
}

private func formatDuration(_ totalSeconds: Int) -> String {
    let minutes = totalSeconds / 60
    let seconds = totalSeconds % 60
    return String(format: "%d:%02d", minutes, seconds)
}

private func formatElapsedDuration(_ totalSeconds: Int) -> String {
    let hours = totalSeconds / 3600
    let minutes = (totalSeconds % 3600) / 60
    let seconds = totalSeconds % 60
    if hours > 0 {
        return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }
    return String(format: "%d:%02d", minutes, seconds)
}

/// Heart rate in the app's colours: easy green, working ochre, hard orange, max magenta.
func heartRateColor(_ bpm: Double?) -> Color {
    guard let bpm = bpm, bpm > 0 else { return WatchPalette.muted }
    switch bpm {
    case ..<110:
        return WatchPalette.readyInk
    case ..<140:
        return WatchPalette.effort
    case ..<165:
        return WatchPalette.liftingInk
    default:
        return WatchPalette.maxInk
    }
}
