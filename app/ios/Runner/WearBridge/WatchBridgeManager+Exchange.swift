import Foundation
import WatchConnectivity

/// The phone's side of the exchange with the watch (`PhoneConnector+Exchange.swift`): one
/// snapshot on its way at a time, and only the latest waiting for it. Messages wait in line
/// for the link, so one for every change put the newest behind all those before it.
extension WatchBridgeManager {
    /// A snapshot not heard of for this long is given up on, and the latest left as the context.
    private static let sendSeconds: TimeInterval = 10

    /// What a watch that asks is told: which of the heart rate it offers is here, and the
    /// latest snapshot. One from before 26.52.10 offers none, and is told of all taken lately.
    func answer(heartRate offered: [Data]?, with replyHandler: @escaping ([String: Any]) -> Void) {
        queue.async {
            offered?.forEach { self.takeHeartRate($0, tells: false) }
            var acks = self.takenBatchIDs
            if let offered = offered {
                let ids = offered.compactMap { try? Workout_V1_WearSensorBatch(serializedData: $0).batchID }
                acks = acks.filter { ids.contains($0) }
            }
            var reply: [String: Any] = ["acks": acks, "takes_heart_rate": true]
            if let bytes = self.lastSnapshotBytes {
                reply["data"] = Self.sentNow(bytes)
            }
            replyHandler(reply)
        }
    }

    /// To a watch in reach live, to any other as the context, which holds only the latest and
    /// reaches one that is asleep. Never both, nor queued (`transferUserInfo`): a queue
    /// delivers every one, in order. On main.
    func push(_ data: Data) {
        let session = WCSession.default
        guard session.activationState == .activated else {
            // Pushed once it is (`pushLatest`).
            logForWatch("phone's snapshot not pushed: \(Self.watchState)")
            return
        }
        // No watch at all: nothing to push to, nor to say of it. One heard lately is there,
        // though iOS may say it isn't.
        guard session.isPaired || Self.heardLately else { return }
        guard session.isReachable else {
            waitingSnapshot = nil
            keepForLater(data)
            return
        }
        guard sendingSince == nil else {
            waitingSnapshot = data
            return
        }
        let sentAt = Date()
        sendingSince = sentAt
        isContextBehind = true
        session.sendMessage(Self.message(data), replyHandler: { [weak self] _ in
            DispatchQueue.main.async { self?.pushed(sentAt) }
        }, errorHandler: { [weak self] error in
            self?.logForWatch("phone's snapshot failed: \(error.localizedDescription)")
            DispatchQueue.main.async { self?.notPushed(data, sentAt: sentAt) }
        })
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.sendSeconds) { [weak self] in
            self?.notPushed(data, sentAt: sentAt)
        }
    }

    private func pushed(_ sentAt: Date) {
        guard sendingSince == sentAt else { return }
        logForWatch("phone's snapshot there in \(Int(Date().timeIntervalSince(sentAt) * 1000))ms")
        sendingSince = nil
        if let next = waitingSnapshot {
            waitingSnapshot = nil
            push(Self.sentNow(next))
        }
    }

    private func notPushed(_ data: Data, sentAt: Date) {
        guard sendingSince == sentAt else { return }
        sendingSince = nil
        let latest = waitingSnapshot ?? data
        waitingSnapshot = nil
        keepForLater(latest)
    }

    private func keepForLater(_ data: Data) {
        do {
            try WCSession.default.updateApplicationContext(Self.message(data))
            isContextBehind = false
            logForWatch("phone's snapshot left for the watch")
        } catch {
            logForWatch("phone's context refused: \(error.localizedDescription) \(Self.watchState)")
        }
    }

    /// The watch has gone out of reach: what it had live is what it finds when it is back.
    func keepLatestForLater() {
        DispatchQueue.main.async {
            guard !WCSession.default.isReachable, self.isContextBehind,
                  let bytes = self.queue.sync(execute: { self.lastSnapshotBytes })
            else { return }
            self.keepForLater(bytes)
        }
    }

    private static func message(_ data: Data) -> [String: Any] {
        ["path": phoneToWearSnapshotPath, "data": data]
    }

    /// iOS keeps a queue through an update. Until 26.52.8 snapshots were queued, and until
    /// 26.52.10 the word of each heart rate batch: what is left of either is dropped.
    func dropQueued() {
        let dropped = [Self.phoneToWearSnapshotPath, Self.phoneToWearSensorBatchAckPath]
        for transfer in WCSession.default.outstandingUserInfoTransfers
            where dropped.contains(transfer.userInfo["path"] as? String ?? "")
        {
            transfer.cancel()
        }
    }
}
