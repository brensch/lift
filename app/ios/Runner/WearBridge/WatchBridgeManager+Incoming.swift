import Flutter
import Foundation
import UIKit
import WatchConnectivity

extension WatchBridgeManager {
    /// Until 26.52.8 snapshots were queued, and iOS keeps a queue through an update: what is
    /// left of one is dropped.
    func dropQueuedSnapshots() {
        for transfer in WCSession.default.outstandingUserInfoTransfers
            where transfer.userInfo["path"] as? String == WatchBridgeManager.phoneToWearSnapshotPath
        {
            transfer.cancel()
        }
    }

    func handleIncomingMessage(_ message: [String: Any]) {
        guard let path = message["path"] as? String else { return }

        if path == WatchBridgeManager.wearToPhoneClockSyncPath {
            handleClockSyncReply(message)
            return
        }

        guard let data = message["data"] as? Data else { return }

        if path == WatchBridgeManager.wearToPhoneIntentPath {
            do {
                _ = try Workout_V1_WearIntent(serializedData: data)
                stayAwake()
                emitIntent(data)
            } catch {
                print("SchliftWearBridge: Failed to parse wear intent: \(error)")
            }
            return
        }

        if path == WatchBridgeManager.wearToPhoneSensorBatchPath {
            do {
                _ = try Workout_V1_WearSensorBatch(serializedData: data)
                emitSensor(data)
            } catch {
                print("SchliftWearBridge: Failed to parse wear sensor batch: \(error)")
            }
        }
    }

    private func handleClockSyncReply(_ message: [String: Any]) {
        guard let data = message["data"] as? Data,
              let payload = String(data: data, encoding: .utf8),
              let separator = payload.firstIndex(of: ":")
        else {
            return
        }
        let requestId = String(payload[..<separator])
        guard let watchTimeMs = Int64(String(payload[payload.index(after: separator)...])) else {
            return
        }
        completeClockSync(requestId: requestId, watchTimeMs: watchTimeMs, completion: nil)
    }

    private func sendSensorBatchAck(_ batch: Workout_V1_WearSensorBatch) {
        guard !batch.batchID.isEmpty else { return }
        var ack = Workout_V1_WearSensorBatchAck()
        ack.batchID = batch.batchID
        ack.workoutID = batch.workoutID
        guard let data = try? ack.serializedData() else { return }

        let message: [String: Any] = [
            "path": WatchBridgeManager.phoneToWearSensorBatchAckPath,
            "data": data,
        ]

        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired else { return }

        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                print("SchliftWearBridge: Failed sensor batch ack id=\(batch.batchID): \(error)")
            }
        } else {
            session.transferUserInfo(message)
        }
    }

    func completeClockSync(
        requestId: String,
        watchTimeMs: Int64?,
        completion fallbackCompletion: (([String: Int64]?) -> Void)?
    ) {
        queue.async {
            let pending = self.pendingClockSyncs.removeValue(forKey: requestId)
            guard let pending = pending else {
                if watchTimeMs == nil, let fallbackCompletion = fallbackCompletion {
                    DispatchQueue.main.async { fallbackCompletion(nil) }
                }
                return
            }
            DispatchQueue.main.async {
                if let watchTimeMs = watchTimeMs {
                    pending(watchTimeMs)
                } else {
                    fallbackCompletion?(nil)
                }
            }
        }
    }

    /// iOS wakes this app for a watch's tap for only a moment: long enough to record it and
    /// answer is asked for.
    private func stayAwake() {
        DispatchQueue.main.async {
            var task = UIBackgroundTaskIdentifier.invalid
            let end = {
                guard task != .invalid else { return }
                UIApplication.shared.endBackgroundTask(task)
                task = .invalid
            }
            task = UIApplication.shared.beginBackgroundTask(withName: "watch tap", expirationHandler: end)
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.answerSeconds, execute: end)
        }
    }

    private static let answerSeconds: TimeInterval = 8
    private static let maxTakenBatches = 200

    /// Heart rate to Dart, and only then the watch told it is here: until then it keeps it.
    /// On `queue`.
    func handOver(_ bytes: Data, to sink: @escaping FlutterEventSink) {
        DispatchQueue.main.async { sink(FlutterStandardTypedData(bytes: bytes)) }
        guard let batch = try? Workout_V1_WearSensorBatch(serializedData: bytes) else { return }
        takenBatchIDs = (takenBatchIDs + [batch.batchID]).suffix(Self.maxTakenBatches)
        sendSensorBatchAck(batch)
    }

    private func emitIntent(_ bytes: Data) {
        queue.async {
            if let sink = self.intentSink {
                DispatchQueue.main.async { sink(FlutterStandardTypedData(bytes: bytes)) }
            } else {
                self.pendingIntentPayloads.append(bytes)
            }
        }
    }

    private func emitSensor(_ bytes: Data) {
        queue.async {
            if let sink = self.sensorSink {
                self.handOver(bytes, to: sink)
            } else if !self.pendingSensorPayloads.contains(bytes) {
                self.pendingSensorPayloads.append(bytes)
            }
        }
    }

    /// The latest snapshot, pushed again: iOS may have refused it before the session was
    /// ready, or while it took the watch app for not installed.
    func pushLatest() {
        // Read where it is published, so an older one never follows a newer.
        DispatchQueue.main.async {
            guard let bytes = self.queue.sync(execute: { self.lastSnapshotBytes }) else { return }
            self.push(Self.sentNow(bytes))
        }
    }

    /// Nothing of this account's is told a watch that asks any more.
    func clearSnapshot() {
        queue.async { self.lastSnapshotBytes = nil }
    }

    /// The snapshot as it leaves now: the watch reads this phone's clock from it, and one
    /// held since before would put that clock behind.
    static func sentNow(_ bytes: Data) -> Data {
        guard var snapshot = try? Workout_V1_WearWorkoutSnapshot(serializedData: bytes) else { return bytes }
        snapshot.sentAtMs = Int64(Date().timeIntervalSince1970 * 1000)
        return (try? snapshot.serializedData()) ?? bytes
    }
}
