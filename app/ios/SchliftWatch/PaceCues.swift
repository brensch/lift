import Foundation
import WatchKit

/// A moment waited for to the millisecond: the system may not put it off to save power, as
/// it does a plain `asyncAfter`. It runs dimmed too, in the workout's session.
final class StrictTimer {
    private let source: DispatchSourceTimer

    init(afterMs: Int64, _ run: @escaping () -> Void) {
        source = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        source.schedule(deadline: .now() + .milliseconds(Int(max(0, afterMs))), leeway: .milliseconds(0))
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
/// for buzzes as a rest's end does. The phone is told this watch buzzes the set, so only
/// one of them does. Main queue only.
final class PaceCues {
    /// A buzz later than this has missed its moment: the next one is right.
    private static let lateMs: Int64 = 200

    private let nowMs: () -> Int64
    private var setID = ""
    private var pace: Pace?
    private var next: StrictTimer?

    /// `nowMs` is the phone's clock.
    init(nowMs: @escaping () -> Int64) {
        self.nowMs = nowMs
    }

    /// Cue `pace`, or nothing with nil. True when it is a set not cued until now.
    func follow(_ pace: Pace?, setID: String) -> Bool {
        guard pace != self.pace || setID != self.setID else { return false }
        next = nil
        self.pace = pace
        self.setID = setID
        schedule()
        return pace != nil
    }

    private func schedule() {
        let now = nowMs()
        guard let pace, let momentMs = pace.nextMs(now) else {
            next = nil
            return
        }
        next = StrictTimer(afterMs: momentMs - now) { [weak self] in
            self?.cue(momentMs)
        }
    }

    private func cue(_ momentMs: Int64) {
        guard let pace else { return }
        let late = nowMs() - momentMs
        let last = !pace.openEnded && momentMs >= pace.endMs
        if late >= 0, late <= PaceCues.lateMs, !last {
            WKInterfaceDevice.current().play(momentMs == pace.goMs ? .start : .click)
        }
        schedule()
    }
}
