import Foundation

/// What this watch did lately, for a problem report made on the phone: what it heard and by
/// which way, what it made of it, and what was tapped. The lines go to the phone with each
/// ask for a snapshot, which keeps the latest (`WatchBridgeManager.watchLog`). No heart
/// rate, weights or names: only what happened and when.
final class WatchLog {
    static let shared = WatchLog()

    /// More than a report's five minutes, and well inside what one message holds.
    private static let maxLines = 200
    /// In one ask: the rest go with the next.
    private static let maxLinesSent = 60

    private let lock = NSLock()
    private var lines: [String] = []
    /// How many lines were dropped from the front, ever: a place in the log that holds while
    /// it is trimmed.
    private var dropped = 0
    private let stamp: DateFormatter = {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "MM-dd HH:mm:ss.SSS"
        return format
    }()

    func add(_ line: String) {
        print("SchliftWatch: \(line)")
        lock.lock()
        defer { lock.unlock() }
        lines.append("\(stamp.string(from: Date())) \(line)")
        let over = lines.count - Self.maxLines
        if over > 0 {
            lines.removeFirst(over)
            dropped += over
        }
    }

    /// The oldest lines the phone hasn't had, and the place to say it has them up to (`sent`).
    func unsent() -> (lines: [String], end: Int) {
        lock.lock()
        defer { lock.unlock() }
        let some = Array(lines.prefix(Self.maxLinesSent))
        return (some, dropped + some.count)
    }

    /// The phone has every line up to `end`.
    func sent(upTo end: Int) {
        lock.lock()
        defer { lock.unlock() }
        let had = min(max(end - dropped, 0), lines.count)
        lines.removeFirst(had)
        dropped += had
    }
}
