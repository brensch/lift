import Foundation
import WatchConnectivity
import WatchKit

/// The app to update before this watch can show a phone's snapshot.
enum UpdateNeeded {
    case phone
    case watch
}

/// What a snapshot's fields mean (`WearWorkoutSnapshot.wire_version`). The phone and the
/// watch update apart, for hours or days, so either may be the older. A snapshot of
/// another version is never read as this one: its times could be in another unit (until
/// 1.0 they were seconds, at the numbers 1.0 put milliseconds in). The watch asks for the
/// older app to be updated instead, and sends that phone nothing.
enum WearProtocol {
    /// The version this watch reads: the phone's `WearableSnapshotBuilder.wireVersion`.
    static let version: Int32 = 1

    /// Which app to update before `snapshot` can be shown; nil when it can be.
    static func updateNeeded(_ snapshot: Workout_V1_WearWorkoutSnapshot) -> UpdateNeeded? {
        if snapshot.wireVersion < version {
            return .phone
        }
        if snapshot.wireVersion > version {
            return .watch
        }
        return nil
    }
}

extension PhoneConnector {
    /// Every tap goes through here: one intent per action, deduped by `intentID` on the
    /// phone and gated locally until the next snapshot or the wait is up (`beginPendingAction`).
    func sendIntent(action: Workout_V1_WearAction) {
        // The tap's moment, on the phone's clock, taken before anything else runs.
        let tappedAtMs = phoneNowMs()
        // Explicit end from the watch: tear the session down immediately rather than waiting
        // for the phone to echo back an "ended" snapshot. We still send the intent below so
        // the phone ends the workout too.
        if action.type == .endWorkout {
            endLocalSession()
        }

        guard !isActionPending else { return }
        guard let snapshot, WearProtocol.updateNeeded(snapshot) == nil else { return }
        let workoutId = snapshot.workoutID
        guard !workoutId.isEmpty else { return }
        if action.type == .completeSet, tappedTooSoon(snapshot, atMs: tappedAtMs) {
            return
        }

        var intent = Workout_V1_WearIntent()
        intent.intentID = UUID().uuidString
        guard fill(&intent, with: action, workoutId: workoutId, atMs: tappedAtMs) else { return }

        guard let data = try? intent.serializedData() else { return }
        // Do NOT gate on isReachable — sendToPhone falls back to guaranteed transferUserInfo
        // delivery when the phone app isn't reachable, so the button press is never silently
        // dropped (the root cause of "I press it and nothing happens" + the watch/phone wedge).
        let shown = snapshot.face(afterTapOn: action.setID, atMs: tappedAtMs)
        takeTap(shown: shown, intentID: intent.intentID)
        holdIfDone(action.setID, in: shown)
        sendToPhone(path: WatchPaths.wearToPhoneIntent, data: data)
    }

    /// The set a tap did, held for its reps: when the phone had said the tap leads to it done.
    private func holdIfDone(_ setID: String, in shown: Workout_V1_WearWorkoutSnapshot?) {
        guard let done = shown?.circles.first(where: { $0.setID == setID && $0.state.isDone }) else { return }
        hold(done, face: shown)
    }

    /// A tap on the set just done: a rep off (or on), shown at once and sent at once, as
    /// fast as they come, as the phone takes its own.
    func tapJustDone() {
        guard let held = justDone, let intentID = sendAnswer(setID: held.setID, answer: .oneLess) else { return }
        tookRep(intentID)
    }

    /// Felt at once, and shown at once when the phone had said what it leads to.
    private func takeTap(shown: Workout_V1_WearWorkoutSnapshot?, intentID: String) {
        // Apps can't make their own haptics here: the nearest to the
        // phones' double knock (feel/DoubleKnock.kt) is Stop, two strong taps.
        WKInterfaceDevice.current().play(.stop)
        beginPendingAction(shown: shown != nil)
        askForAnswer(to: intentID)
        if let shown {
            foretell(shown, intentID: intentID)
        }
    }

    /// A tap on a set circle: the phone does what a tap on that circle does there, if the
    /// set is still as `circle` shows it. Gated like the other taps.
    func sendTap(circle: Workout_V1_WearSetCircle) {
        let tappedAtMs = phoneNowMs()
        guard !isActionPending else { return }
        guard let snapshot, WearProtocol.updateNeeded(snapshot) == nil else { return }
        let workoutId = snapshot.workoutID
        guard !workoutId.isEmpty else { return }
        if circle.state == .lifting, tappedTooSoon(snapshot, atMs: tappedAtMs) {
            return
        }
        var tap = Workout_V1_TapSetIntent()
        tap.workoutID = workoutId
        tap.setID = circle.setID
        tap.atMs = tappedAtMs
        tap.seenState = circle.state
        tap.seenText = circle.text
        var intent = Workout_V1_WearIntent()
        intent.intentID = UUID().uuidString
        intent.intent = .tapSet(tap)
        guard let data = try? intent.serializedData() else { return }
        let shown = snapshot.face(afterTapOn: circle.setID, atMs: tappedAtMs)
        takeTap(shown: shown, intentID: intent.intentID)
        holdIfDone(circle.setID, in: shown)
        sendToPhone(path: WatchPaths.wearToPhoneIntent, data: data)
    }

    /// An answer to the banner's question: easy, hard or a rep off; its intent's id, nil if
    /// not sent. Gated like the other taps but a rep off.
    @discardableResult
    func sendAnswer(setID: String, answer: Workout_V1_QuickAnswer) -> String? {
        // A rep off at each tap, as fast as they come, as the phone takes
        // them: not held for the phone's answer to the last.
        let repOff = answer == .oneLess
        guard repOff || !isActionPending else { return nil }
        guard let snapshot, WearProtocol.updateNeeded(snapshot) == nil else { return nil }
        let workoutId = snapshot.workoutID
        guard !workoutId.isEmpty else { return nil }
        var reply = Workout_V1_AnswerQuestionIntent()
        reply.workoutID = workoutId
        reply.setID = setID
        reply.answer = answer
        var intent = Workout_V1_WearIntent()
        intent.intentID = UUID().uuidString
        intent.intent = .answerQuestion(reply)
        guard let data = try? intent.serializedData() else { return nil }
        if repOff {
            WKInterfaceDevice.current().play(.stop)
            sentSince(intent.intentID)
            askForAnswer(to: intent.intentID)
        } else {
            takeTap(shown: nil, intentID: intent.intentID)
        }
        sendToPhone(path: WatchPaths.wearToPhoneIntent, data: data)
        return intent.intentID
    }

    /// Sets the intent's payload from the action the phone sent, tapped at `atMs` (the
    /// phone's clock). False for an action type the watch does not know how to send.
    private func fill(
        _ intent: inout Workout_V1_WearIntent,
        with action: Workout_V1_WearAction,
        workoutId: String,
        atMs: Int64
    ) -> Bool {
        switch action.type {
        case .startSet:
            var startSet = Workout_V1_StartSetIntent()
            startSet.workoutID = workoutId
            startSet.setID = action.setID
            startSet.startedAtMs = atMs
            intent.intent = .startSet(startSet)

        case .completeSet:
            var completeSet = Workout_V1_CompleteSetIntent()
            completeSet.workoutID = workoutId
            completeSet.setID = action.setID
            completeSet.reps = action.reps
            completeSet.actualWeight = action.actualWeight
            completeSet.completedAtMs = atMs
            intent.intent = .completeSet(completeSet)

        case .endWorkout:
            var endWorkout = Workout_V1_EndWorkoutIntent()
            endWorkout.workoutID = workoutId
            endWorkout.endedAtMs = atMs
            intent.intent = .endWorkout(endWorkout)

        default:
            return false
        }
        return true
    }

    /// Something of the phone's, that came `by` one of its ways here: live, queued, as the
    /// context (kept: read again from the one kept) or in reply.
    func handleIncomingMessage(_ message: [String: Any], by way: String) {
        guard let path = message["path"] as? String else { return }

        if path == WatchPaths.phoneToWearEndWorkout {
            // Dedicated, unconditional end command from the phone, delivered via
            // transferUserInfo (guaranteed) — the reliable way to stop the watch's HK session
            // when the user ends on the phone, bypassing the snapshot pipeline entirely.
            let id = (message["data"] as? Data).flatMap { String(data: $0, encoding: .utf8) }
            DispatchQueue.main.async {
                self.phoneEnded(id ?? "", by: way)
            }
            return
        }

        if path == WatchPaths.phoneToWearLaunch {
            DispatchQueue.main.async {
                self.setUIVisible(true)
                self.sendHeartbeat()
            }
            return
        }

        if path == WatchPaths.phoneToWearClockSync {
            guard let data = message["data"] as? Data,
                  let requestId = String(data: data, encoding: .utf8)
            else {
                return
            }
            // The phone's clock as this watch reads it: the phone sees how far off the
            // estimate is.
            let payload = "\(requestId):\(phoneNowMs())"
            sendToPhone(path: WatchPaths.wearToPhoneClockSync, data: Data(payload.utf8))
            return
        }

        if path == WatchPaths.phoneToWearSensorBatchAck {
            guard let data = message["data"] as? Data,
                  let ack = try? Workout_V1_WearSensorBatchAck(serializedBytes: data)
            else {
                return
            }
            sensorBatchOutbox.remove(batchID: ack.batchID)
            return
        }

        if path == WatchPaths.phoneToWearSnapshot {
            guard let data = message["data"] as? Data else { return }
            let arrivedMs = PhoneClock.watchMs()
            guard let snapshot = try? Workout_V1_WearWorkoutSnapshot(serializedBytes: data) else { return }
            clock.observe(
                emittedAtMs: snapshot.sentAtMs > 0 ? snapshot.sentAtMs : snapshot.emittedAtMs,
                arrivedMs: arrivedMs
            )
            DispatchQueue.main.async {
                self.handleSnapshot(snapshot, by: way)
            }
        }
    }

    /// The phone's word that `workoutID` is over. It is queued, so it can come once the next
    /// workout is on: that one's session is left alone. (If it is this watch that is behind,
    /// the ended snapshot the phone sends with this stops the session.)
    private func phoneEnded(_ workoutID: String, by way: String) {
        let shown = snapshot?.workoutID ?? ""
        guard workoutID.isEmpty || shown.isEmpty || shown == workoutID else {
            WatchLog.shared.add("passed over, end of another workout: \(way) \(workoutID.prefix(8))")
            return
        }
        WatchLog.shared.add("ended by the phone: \(way) \(workoutID.prefix(8))")
        endLocalSession(workoutID: workoutID)
    }

    func enqueueSensorBatch(_ batch: Workout_V1_WearSensorBatch) {
        sensorBatchOutbox.enqueue(batch)
        flushPendingSensorBatches()
    }

    /// Offers the phone every unacked batch not already waiting in a
    /// transferUserInfo: each one is guaranteed and kept across launches, so
    /// queueing it again on every sample would pile up duplicate transfers.
    /// A batch delivered but never acked is offered again.
    func flushPendingSensorBatches() {
        let batches = sensorBatchOutbox.pendingBatches()
        guard !batches.isEmpty else { return }
        let queued = Set(WCSession.default.outstandingUserInfoTransfers.compactMap { transfer -> String? in
            let info = transfer.userInfo
            guard info["path"] as? String == WatchPaths.wearToPhoneSensorBatch,
                  let data = info["data"] as? Data,
                  let batch = try? Workout_V1_WearSensorBatch(serializedBytes: data)
            else { return nil }
            return batch.batchID
        })
        for batch in batches where !queued.contains(batch.batchID) {
            guard let data = try? batch.serializedData() else {
                sensorBatchOutbox.remove(batchID: batch.batchID)
                continue
            }
            let sent = sendToPhone(
                path: WatchPaths.wearToPhoneSensorBatch,
                data: data,
                preferBackgroundDelivery: true
            )
            if !sent {
                return
            }
        }
    }

    @discardableResult
    private func sendToPhone(
        path: String,
        data: Data,
        preferBackgroundDelivery: Bool = false
    ) -> Bool {
        let session = WCSession.default
        let message: [String: Any] = ["path": path, "data": data]

        guard session.activationState == .activated else {
            print("SchliftWatch: WCSession not activated for path \(path)")
            return false
        }

        // When the phone app isn't reachable (backgrounded), sendMessage cannot deliver.
        // Fall back to transferUserInfo — WCSession's GUARANTEED FIFO delivery, which reaches
        // the phone app even when it's not running (the equivalent of Android's
        // MessageClient → WearableListenerService). This is what stops button presses from
        // being silently dropped and the two sides from wedging out of sync. Intents are
        // idempotent (deduped by intentID on the phone), so guaranteed-but-delayed is safe.
        let live = !preferBackgroundDelivery && session.isReachable
        WatchLog.shared.add("sent \(live ? "live" : "queued"): \(path.split(separator: "/").last ?? "")")
        if !live {
            session.transferUserInfo(message)
            return true
        }

        session.sendMessage(message, replyHandler: nil) { error in
            WatchLog.shared.add("live send failed, queued: \(error.localizedDescription)")
            // The live send failed — re-queue via guaranteed delivery so the action still
            // reaches the phone. Don't clear the pending action here; the resulting snapshot
            // (or the 2s safety timeout) re-enables the button.
            session.transferUserInfo(message)
        }
        return true
    }

    /// The phone always mirrors the latest snapshot into updateApplicationContext, which the
    /// system delivers to the watch without requiring reachability and caches in
    /// receivedApplicationContext. Reading it here lets the watch converge on the true state
    /// (including workout-ended → tear the session down) even when neither app can do live
    /// messaging — the gap that left the HK session (and the watch-face indicator) stuck on.
    func ingestLatestApplicationContext() {
        let ctx = WCSession.default.receivedApplicationContext
        guard !ctx.isEmpty else { return }
        handleIncomingMessage(ctx, by: "kept")
    }

    /// Costs nothing once there is a workout to show: the phone needs no telling that the
    /// face is lit.
    func sendHeartbeat() {
        if snapshot == nil {
            requestSnapshotFromPhone()
        }
    }

    func requestSnapshotFromPhone() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isReachable else { return }
        askedPhoneAt = Date()
        // Says which watch app asks ("26.51.4 (1160)"), which the phone shows in its
        // build info; a phone from before reads only the path.
        let info = Bundle.main.infoDictionary
        let name = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        let version = "\(name) (\(build))"
        let log = WatchLog.shared.unsent()
        let message: [String: Any] = [
            "path": WatchPaths.wearToPhoneSnapshotRequest,
            "version": version,
            "log": log.lines,
        ]
        // Use a reply handler: the phone replies with the latest snapshot on THIS message's
        // channel, which works even when the watch app is backgrounded. (A separate
        // phone->watch sendMessage reply would require the watch to be reachable, which it
        // isn't when you end on the phone with your wrist down — that's why ending on the
        // phone didn't tear the watch session down.)
        session.sendMessage(
            message,
            replyHandler: { [weak self] reply in
                WatchLog.shared.sent(upTo: log.end)
                guard let data = reply["data"] as? Data else { return }
                DispatchQueue.main.async {
                    self?.handleIncomingMessage([
                        "path": WatchPaths.phoneToWearSnapshot,
                        "data": data,
                    ], by: "reply")
                }
            },
            errorHandler: { error in
                WatchLog.shared.add("asking the phone failed: \(error.localizedDescription)")
            }
        )
    }
}
