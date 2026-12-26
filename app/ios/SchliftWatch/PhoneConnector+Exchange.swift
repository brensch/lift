import Foundation
import WatchConnectivity

/// This watch's asks of the phone. One is on its way at a time, and it carries all there is
/// to say: heart rate and the log go with it, and its answer brings the snapshot and which
/// heart rate the phone has. Messages wait in line for the link, so sending each thing by
/// itself, and again while it was unanswered, put every later one behind it by a minute.
extension PhoneConnector {
    /// An ask unanswered for this long is given up on, and the next may go.
    private static let askSeconds: TimeInterval = 12
    /// A message holds 64 KB; the log and the rest go in it too.
    private static let maxHeartRateBytes = 30000

    /// On main.
    func requestSnapshotFromPhone() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable, !isAsking else { return }
        // The last was never answered: what it carried may still be in line, and isn't sent twice.
        let isRetry = askingSince != nil
        let askedAt = Date()
        askingSince = askedAt
        askedPhoneAt = askedAt
        asksAgain = false
        // Says which watch app asks ("26.51.4 (1160)"), which the phone shows in its
        // build info; a phone from before reads only the path.
        let info = Bundle.main.infoDictionary
        let name = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let log = isRetry ? nil : WatchLog.shared.unsent()
        var message: [String: Any] = [
            "path": WatchPaths.wearToPhoneSnapshotRequest,
            "version": "\(name) (\(build))",
            "log": log?.lines ?? [],
        ]
        if phoneTakesHeartRate, !isRetry {
            message["batches"] = Self.fitting(sensorBatchOutbox.pendingBatches())
        }
        // The answer comes on this message's own channel, which works with this app in the
        // background too: a message of the phone's own needs this watch in reach, and it
        // isn't with the wrist down.
        session.sendMessage(
            message,
            replyHandler: { [weak self] reply in
                if let log = log {
                    WatchLog.shared.sent(upTo: log.end)
                }
                DispatchQueue.main.async { self?.answered(reply, askedAt: askedAt) }
            },
            errorHandler: { [weak self] error in
                WatchLog.shared.add("asking the phone failed: \(error.localizedDescription)")
                DispatchQueue.main.async { self?.unanswered(askedAt: askedAt) }
            }
        )
    }

    private var isAsking: Bool {
        guard let since = askingSince else { return false }
        // Below 0 the watch's clock has been put back.
        let waited = Date().timeIntervalSince(since)
        return waited >= 0 && waited < Self.askSeconds
    }

    private func answered(_ reply: [String: Any], askedAt: Date) {
        let took = Int(Date().timeIntervalSince(askedAt) * 1000)
        if askingSince == askedAt {
            askingSince = nil
        }
        let acks = reply["acks"] as? [String] ?? []
        sensorBatchOutbox.remove(batchIDs: Set(acks))
        WatchLog.shared.add("answered in \(took)ms, \(acks.count) heart rate taken")
        phoneTakesHeartRate = reply["takes_heart_rate"] as? Bool ?? false
        if let data = reply["data"] as? Data {
            handleIncomingMessage(["path": WatchPaths.phoneToWearSnapshot, "data": data], by: "reply")
        }
        let isMoreLeft = asksAgain || (phoneTakesHeartRate && !acks.isEmpty)
        if isMoreLeft || !phoneTakesHeartRate {
            flushPendingSensorBatches()
        }
    }

    private func unanswered(askedAt: Date) {
        if askingSince == askedAt {
            askingSince = nil
        }
        queueWhatIsLeft()
    }

    /// Older than this as it comes, a screen the phone pushed was held up on the way, and
    /// others are likely behind it: drawn one by one they'd play the workout again.
    private static let lateMs: Int64 = 8000
    /// How long the phone's word of now is waited for before a late screen is drawn.
    private static let lateWaitSeconds: TimeInterval = 5

    /// Whether `snapshot` was held up on the way while there is a workout on the face to
    /// leave there meanwhile, and a phone to ask. An end is never held.
    func isLate(_ snapshot: Workout_V1_WearWorkoutSnapshot, by way: String) -> Bool {
        guard way != "reply", way != "held", live != nil else { return false }
        guard !snapshot.saysEnded, snapshot.emittedAtMs > 0 else { return false }
        return WCSession.default.isReachable && phoneNowMs() - snapshot.emittedAtMs > Self.lateMs
    }

    func holdLate(_ snapshot: Workout_V1_WearWorkoutSnapshot) {
        let isFirst = heldLate == nil
        heldLate = snapshot
        requestSnapshotFromPhone()
        guard isFirst else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.lateWaitSeconds) { [weak self] in
            guard let self = self, let held = self.heldLate else { return }
            self.heldLate = nil
            self.handleSnapshot(held, by: "held")
        }
    }

    /// Whether the face already shows `snapshot`, and not what a tap leads to.
    func isShown(_ snapshot: Workout_V1_WearWorkoutSnapshot) -> Bool {
        foretoldIntentIDs.isEmpty && snapshot.emittedAtMs > 0 &&
            self.snapshot?.emittedAtMs == snapshot.emittedAtMs &&
            self.snapshot?.workoutID == snapshot.workoutID
    }

    func enqueueSensorBatch(_ batch: Workout_V1_WearSensorBatch) {
        sensorBatchOutbox.enqueue(batch)
        flushPendingSensorBatches()
    }

    /// Heart rate the phone hasn't said it has goes with an ask. Out of reach it is kept
    /// here till the phone is back, or the workout is over (`queueWhatIsLeft`).
    func flushPendingSensorBatches() {
        DispatchQueue.main.async {
            guard !self.sensorBatchOutbox.pendingBatches().isEmpty else { return }
            if !self.phoneTakesHeartRate {
                self.queueForOlderPhone()
            } else if self.isAsking {
                self.asksAgain = true
            } else {
                self.requestSnapshotFromPhone()
            }
        }
    }

    /// The workout is over: this app is about to be stopped, perhaps before an ask is answered,
    /// so what is left is given to watchOS to bring. The phone takes each batch once.
    func queueWhatIsLeft() {
        guard live == nil, phoneTakesHeartRate else { return }
        var left = sensorBatchOutbox.pendingBatches().filter { !queuedBatchIDs.contains($0.batchID) }
        while !left.isEmpty {
            let some = Self.fitting(left)
            guard !some.isEmpty else { return }
            WCSession.default.transferUserInfo(["path": WatchPaths.wearToPhoneSensorBatch, "batches": some])
            WatchLog.shared.add("queued \(some.count) heart rate")
            queuedBatchIDs.formUnion(left.prefix(some.count).map(\.batchID))
            left.removeFirst(some.count)
        }
    }

    /// A phone from before 26.52.10 takes heart rate only by itself: each batch is queued,
    /// once.
    private func queueForOlderPhone() {
        for batch in sensorBatchOutbox.pendingBatches() where !queuedSingly.contains(batch.batchID) {
            guard let data = try? batch.serializedData() else { continue }
            WCSession.default.transferUserInfo(["path": WatchPaths.wearToPhoneSensorBatch, "data": data])
            queuedSingly.insert(batch.batchID)
        }
    }

    /// Until 26.52.10 unacked heart rate was queued again with every snapshot, and watchOS
    /// keeps a queue through an update. The outbox still has all of it.
    func dropQueuedHeartRate() {
        for transfer in WCSession.default.outstandingUserInfoTransfers
            where transfer.userInfo["path"] as? String == WatchPaths.wearToPhoneSensorBatch
            && transfer.userInfo["data"] != nil
        {
            transfer.cancel()
        }
    }

    /// The first of `batches`, as many as one message takes.
    private static func fitting(_ batches: [Workout_V1_WearSensorBatch]) -> [Data] {
        var room = maxHeartRateBytes
        var some: [Data] = []
        for batch in batches {
            guard let data = try? batch.serializedData() else { break }
            room -= data.count
            guard room >= 0 || some.isEmpty else { break }
            some.append(data)
        }
        return some
    }
}
