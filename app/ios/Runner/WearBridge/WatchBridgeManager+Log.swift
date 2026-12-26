import Foundation
import WatchConnectivity

/// The watch's log (`WatchLog.swift`) as the phone keeps it, for a problem report: in a
/// file, as iOS stops this app when it likes.
extension WatchBridgeManager {
    private static let maxWatchLogLines = 600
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
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "MM-dd HH:mm:ss.SSS"
        keepWatchLog(["\(format.string(from: Date())) \(line)"])
    }

    func keepWatchLog(_ lines: [String]) {
        queue.async {
            let all = self.readWatchLog() + lines
            self.watchLogLines = Array(all.suffix(Self.maxWatchLogLines))
            guard let file = Self.watchLogFile else { return }
            try? self.watchLogLines?.joined(separator: "\n").write(to: file, atomically: true, encoding: .utf8)
        }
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

    /// How iOS says the watch is, then its log as the phone has it, oldest first, up to the
    /// watch's last ask.
    func watchLog(completion: @escaping (String) -> Void) {
        queue.async {
            // Each line starts with its time: the watch's come in after the phone's own.
            let lines = self.readWatchLog().sorted()
            let text = lines.isEmpty ? "" : ([Self.watchState] + lines).joined(separator: "\n")
            DispatchQueue.main.async { completion(text) }
        }
    }
}
