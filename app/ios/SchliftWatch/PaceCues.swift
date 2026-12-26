import Foundation
import WatchKit

/// A moment waited for to the millisecond: the system may not put it off to save power, as
/// it does a plain `asyncAfter`. It runs dimmed too, in the workout's session.
final class StrictTimer {
    private let source: DispatchSourceTimer

    init(afterMs: Int64, _ run: @escaping () -> Void) {
        source = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        source.schedule(wallDeadline: .now() + .milliseconds(Int(max(0, afterMs))), leeway: .milliseconds(0))
        source.setEventHandler(handler: run)
        source.resume()
    }

    deinit {
        source.cancel()
    }

    func cancel() {
        source.cancel()
    }
}

/// The buzzes of a set done at a pace: the count-in, go, and each rep. The last rep asked
/// for buzzes as a rest's end does. The phone is told this watch buzzes the set, and told
/// again while it does, so only one of them does. Main queue only.
final class PaceCues {
    /// A buzz later than this has missed its moment: the next one is right.
    private static let lateMs: Int64 = 200

    /// How often the phone is told: it takes a watch not heard for 45 s as gone.
    private static let tellMs: Int64 = 10000

    private let nowMs: () -> Int64
    private let tellPhone: (_ setID: String, _ startMs: Int64) -> Bool
    private var toldAtMs: Int64 = 0
    private var setID = ""
    private var pace: Pace?
    private var next: StrictTimer?

    /// `nowMs` is the phone's clock; `tellPhone` says which set, by its start, is buzzed,
    /// and answers whether it could.
    init(nowMs: @escaping () -> Int64, tellPhone: @escaping (_ setID: String, _ startMs: Int64) -> Bool) {
        self.nowMs = nowMs
        self.tellPhone = tellPhone
    }

    /// Cue `pace`, or nothing with nil.
    func follow(_ pace: Pace?, setID: String) {
        guard pace != self.pace || setID != self.setID else { return }
        next = nil
        self.pace = pace
        self.setID = setID
        toldAtMs = 0
        schedule()
    }

    private func schedule() {
        let now = nowMs()
        guard let pace, let momentMs = pace.nextMs(now) else {
            next = nil
            return
        }
        if now - toldAtMs >= PaceCues.tellMs, tellPhone(setID, pace.startMs) {
            toldAtMs = now
        }
        next = StrictTimer(afterMs: momentMs - now) { [weak self] in
            self?.cue(momentMs)
        }
    }

    private func cue(_ momentMs: Int64) {
        guard let pace else { return }
        let late = nowMs() - momentMs
        if late >= 0, late <= PaceCues.lateMs, pace.cues(momentMs) {
            WKInterfaceDevice.current().play(momentMs == pace.goMs ? .start : .click)
        }
        schedule()
    }
}
