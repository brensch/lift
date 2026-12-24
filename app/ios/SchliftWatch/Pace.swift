import Foundation

/// A paced set being lifted: a count-in from Start, then a rep every so often. Every
/// moment is worked out from the start, never from the tick before, so a late one is late
/// alone. The phone (`pace.dart`) and Wear OS (`Pace.kt`) do the same sums.
struct Pace: Equatable {
    /// As long as the buzz for the last rep asked for goes on.
    private static let endCueMs: Int64 = 1500

    /// How long a paced set with no end goes on being cued.
    private static let openEndedMs: Int64 = 10 * 60000

    let startMs: Int64
    let leadMs: Int64
    let repMs: Int64
    let target: Int64
    let openEnded: Bool

    /// When the first rep starts.
    var goMs: Int64 {
        startMs + leadMs
    }

    /// When the last rep asked for is due done.
    var endMs: Int64 {
        goMs + target * repMs
    }

    /// The whole seconds of the count-in left at `nowMs`: 3, 2, 1, then 0.
    func countIn(_ nowMs: Int64) -> Int64 {
        nowMs >= goMs ? 0 : (goMs - nowMs + 999) / 1000
    }

    /// The reps due by `nowMs`; at the target it stays, unless they are to do as many as
    /// they can.
    func repsDue(_ nowMs: Int64) -> Int64 {
        guard nowMs >= goMs else { return 0 }
        let reps = (nowMs - goMs) / repMs
        return openEnded ? reps : min(reps, target)
    }

    /// How full the circle is at `nowMs`, 0 to 1, by the rep being done: a step each second
    /// of the set's clock, full in the rep's last. Empty through the count-in, full once
    /// every rep is cued.
    func fill(_ nowMs: Int64) -> Double {
        if nowMs < goMs {
            return 0
        }
        if nowMs >= lastMs {
            return 1
        }
        let into = nowMs - goMs
        let secondEnds = (into / 1000 + 1) * 1000
        return min(Double(secondEnds - into / repMs * repMs) / Double(repMs), 1)
    }

    /// When it stops being cued.
    private var lastMs: Int64 {
        openEnded ? startMs + Pace.openEndedMs : endMs
    }

    /// The next moment after `nowMs` that it cues something: a second of the count-in, the
    /// first rep's start, or a rep done. Nil once there are no more.
    func nextMs(_ nowMs: Int64) -> Int64? {
        if nowMs < startMs {
            return startMs
        }
        if nowMs < goMs {
            return goMs - (goMs - nowMs - 1) / 1000 * 1000
        }
        let next = goMs + ((nowMs - goMs) / repMs + 1) * repMs
        return next <= lastMs ? next : nil
    }

    /// Whether a buzz is due at `atMs`, one of `nextMs`'s moments. Not at the tap on Start,
    /// and not at the last rep asked for, which buzzes as a rest's end does; nor, going on
    /// past it, until that has played out.
    func cues(_ atMs: Int64) -> Bool {
        atMs > startMs && (atMs < endMs || (openEnded && atMs >= endMs + Pace.endCueMs))
    }
}

extension Pace {
    /// The pace of the set being lifted; nil for one with none.
    init?(_ snapshot: Workout_V1_WearWorkoutSnapshot) {
        guard snapshot.liftingStartedAtMs > 0, snapshot.liftingRepMs > 0 else { return nil }
        self.init(
            startMs: snapshot.liftingStartedAtMs,
            leadMs: Int64(snapshot.liftingLeadMs),
            repMs: Int64(snapshot.liftingRepMs),
            target: Int64(snapshot.liftingTargetReps),
            openEnded: snapshot.liftingOpenEnded
        )
    }
}

/// When the set being lifted is due done, of a timed or a paced one; nil for any other. On
/// the phone's clock.
func setEndMs(_ snapshot: Workout_V1_WearWorkoutSnapshot) -> Int64? {
    guard snapshot.liftingStartedAtMs > 0 else { return nil }
    if snapshot.liftingTargetSeconds > 0 {
        return snapshot.liftingStartedAtMs + Int64(snapshot.liftingTargetSeconds) * 1000
    }
    return Pace(snapshot)?.endMs
}
