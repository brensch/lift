import Foundation
import WatchConnectivity

/// The watch's log (`WatchLog.swift`) as the phone keeps it, for a problem report: in a
/// file, as iOS stops this app when it likes.
extension WatchBridgeManager {
    private static let maxWatchLogLines = 600
    /// "MM-dd HH:mm"
    private static let minuteLength = 11
    /// How far back a report goes: a workout's worth, not the days before it.
    private static let reportSeconds: TimeInterval = 60 * 60
    private static let saveSeconds: TimeInterval = 5
    private static let heardForSeconds: TimeInterval = 7 * 24 * 60 * 60

    private static var watchLogFile: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("watch.log")
    }

    /// What iOS says of the watch.
    static var watchState: String {
        let session = WCSession.default
        return "paired=\(session.isPaired) installed=\(session.isWatchAppInstalled) " +
            "reachable=\(session.isReachable) activation=\(session.activationState.rawValue)"
    }

    /// The watch app asked for something in the last week: it is installed, though iOS
    /// may say it isn't.
    static var heardLately: Bool {
        guard let heard = UserDefaults.standard.object(forKey: watchHeardKey) as? Date else { return false }
        return Date().timeIntervalSince(heard) < heardForSeconds
    }

    /// A line of the phone's own beside the watch's.
    func logForWatch(_ line: String) {
        keepWatchLog(["\(Self.stamp(Date())) \(line)"])
    }

    /// As the watch stamps its lines (`WatchLog.swift`).
    private static func stamp(_ date: Date) -> String {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "MM-dd HH:mm:ss.SSS"
        return format.string(from: date)
    }

    func keepWatchLog(_ lines: [String]) {
        queue.async {
            let all = self.readWatchLog() + lines
            self.watchLogLines = Array(all.suffix(Self.maxWatchLogLines))
            // Lines come a few at a time: the file is written once for all of them.
            guard !self.isWatchLogUnsaved else { return }
            self.isWatchLogUnsaved = true
            self.queue.asyncAfter(deadline: .now() + Self.saveSeconds) { self.saveWatchLog() }
        }
    }

    /// On `queue`.
    private func saveWatchLog() {
        isWatchLogUnsaved = false
        guard let file = Self.watchLogFile else { return }
        try? watchLogLines?.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
    }

    /// On `queue`.
    private func readWatchLog() -> [String] {
        if let lines = watchLogLines {
            return lines
        }
        guard let file = Self.watchLogFile,
              let text = try? String(contentsOf: file, encoding: .utf8)
        else { return [] }
        return text.split(separator: "\n").map(String.init)
    }

    /// How iOS says the watch is, then the last hour of its log as the phone has it, oldest
    /// first, up to the watch's last ask.
    func watchLog(completion: @escaping (String) -> Void) {
        queue.async {
            // Each line starts with its time: the watch's come in after the phone's own.
            // Compared in minutes past, so an hour over New Year still counts.
            let hour = Set((0 ... Int(Self.reportSeconds / 60) + 1).map {
                String(Self.stamp(Date().addingTimeInterval(60 - Double($0) * 60)).prefix(Self.minuteLength))
            })
            // Asks that crossed bring the same lines twice.
            let lines = Set(self.readWatchLog())
                .filter { hour.contains(String($0.prefix(Self.minuteLength))) }
                .sorted()
            let text = lines.isEmpty ? "" : ([Self.watchState] + lines).joined(separator: "\n")
            DispatchQueue.main.async { completion(text) }
        }
    }
}
