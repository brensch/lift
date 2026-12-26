import Foundation
import WatchConnectivity

/// The phone's side of the exchange with the watch (`PhoneConnector+Exchange.swift`): one
/// snapshot on its way at a time, and only the latest waiting for it. Messages wait in line
/// for the link, so one for every change put the newest behind all those before it.
extension WatchBridgeManager {
    /// A snapshot not heard of for this long is slow: the latest is left as the context too.
    /// Within the 8 s iOS lets this app run for a tap (`stayAwake`).
    private static let sendSeconds: TimeInterval = 6
    private static let acksForOlderWatch = 200

    /// What a watch that asks is told: which of the heart rate it offers is here, and the
    /// latest snapshot. One from before 26.52.10 offers none, and is told of all taken lately.
    func answer(heartRate offered: [Data]?, with replyHandler: @escaping ([String: Any]) -> Void) {
        queue.async {
            offered?.forEach { self.takeHeartRate($0, tells: false) }
            var acks = Array(self.takenBatchIDs.suffix(Self.acksForOlderWatch))
            if let offered = offered {
                let ids = offered.compactMap { try? Workout_V1_WearSensorBatch(serializedData: $0).batchID }
                acks = self.takenBatchIDs.filter { ids.contains($0) }
            }
            var reply: [String: Any] = ["acks": acks, "takes_heart_rate": true]
            let latest = self.lastSnapshotBytes
            if let bytes = latest {
                reply["data"] = Self.sentNow(bytes)
            }
            replyHandler(reply)
            DispatchQueue.main.async { self.answered(with: latest) }
        }
    }

    /// The watch has `latest` by its ask: that needn't wait to go live too. And the link is
    /// alive, so one slow to get there no longer holds up any newer.
    private func answered(with latest: Data?) {
        if waitingSnapshot == latest {
            waitingSnapshot = nil
        }
        guard isSendSlow, sendingSince != nil else { return }
        sendingSince = nil
        if let next = waitingSnapshot {
            waitingSnapshot = nil
            push(next)
        }
    }

    /// To a watch in reach live, to any other as the context, which reaches one that is
    /// asleep. Never queued (`transferUserInfo`): a queue delivers every one, in order. On main.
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
            // What was on its way live is older than this: its failing changes nothing.
            sendingSince = nil
            waitingSnapshot = nil
            keepForLater(data)
            return
        }
        // An end is left as the context as well: a watch app started again out of reach must
        // not find the workout before it going on.
        let ends = Self.saysEnded(data)
        if ends {
            keepForLater(data)
        }
        guard sendingSince == nil else {
            waitingSnapshot = data
            isContextBehind = !ends
            return
        }
        let sentAt = Date()
        sendingSince = sentAt
        isSendSlow = false
        isContextBehind = !ends
        session.sendMessage(Self.message(data), replyHandler: { [weak self] _ in
            DispatchQueue.main.async { self?.pushed(sentAt) }
        }, errorHandler: { [weak self] error in
            self?.logForWatch("phone's snapshot failed: \(error.localizedDescription)")
            DispatchQueue.main.async { self?.notPushed(data, sentAt: sentAt) }
        })
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.sendSeconds) { [weak self] in
            self?.slowToPush(data, sentAt: sentAt)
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

    /// Not there yet. It is still in line, so nothing more is put behind it: the latest is
    /// left as the context, once, and goes live when this one is heard of.
    private func slowToPush(_ data: Data, sentAt: Date) {
        guard sendingSince == sentAt else { return }
        logForWatch("phone's snapshot is slow")
        isSendSlow = true
        keepForLater(waitingSnapshot ?? data)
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
            self.sendingSince = nil
            self.waitingSnapshot = nil
            self.keepForLater(bytes)
        }
    }

    /// All done, with nothing left to end: as the watch reads it (`saysEnded`).
    private static func saysEnded(_ data: Data) -> Bool {
        guard let snapshot = try? Workout_V1_WearWorkoutSnapshot(serializedData: data) else { return false }
        return snapshot.state == .allDone && !snapshot.actions.contains { $0.type == .endWorkout }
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
