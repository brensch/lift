import Foundation
import WatchConnectivity
import WatchKit

extension PhoneConnector {
    /// How often heart rate goes to the phone, and how often a dimmed watch asks it where
    /// the workout is up to: each wakes the radio and the phone's app.
    private static let sendSeconds: TimeInterval = 10
    private static let dimmedAskSeconds: TimeInterval = 30

    /// Heart rate from now on is `workoutID`'s ("" for no workout's). What is held is the
    /// workout before's, and goes to the phone first.
    func followHeartRate(of workoutID: String) {
        hrLock.lock()
        let batch = pendingHRWorkoutID == workoutID ? nil : takeBatchLocked()
        pendingHRWorkoutID = workoutID
        hrLock.unlock()
        if let batch = batch {
            enqueueSensorBatch(batch)
        }
    }

    /// A reading, held until the next batch is due. One from before the phone has said
    /// which workout this is belongs to none.
    func takeHeartRate(_ sample: Workout_V1_WorkoutHeartRatePoint) {
        hrLock.lock()
        if !pendingHRWorkoutID.isEmpty {
            pendingHRSamples.append(sample)
        }
        hrLock.unlock()
        sendHeartRateIfDue()
    }

    private func sendHeartRateIfDue() {
        hrLock.lock()
        let waited = Date().timeIntervalSince(hrSentAt)
        // Below 0 the watch's clock has been put back: don't wait for it to catch up.
        let batch = waited < 0 || waited >= Self.sendSeconds ? takeBatchLocked() : nil
        hrLock.unlock()
        if let batch = batch {
            enqueueSensorBatch(batch)
        }
    }

    /// What is held, to send; nil if nothing. With `hrLock` held.
    private func takeBatchLocked() -> Workout_V1_WearSensorBatch? {
        guard !pendingHRWorkoutID.isEmpty, !pendingHRSamples.isEmpty else { return nil }
        var batch = Workout_V1_WearSensorBatch()
        batch.batchID = UUID().uuidString
        batch.workoutID = pendingHRWorkoutID
        batch.heartRate = pendingHRSamples
        pendingHRSamples.removeAll()
        hrSentAt = Date()
        return batch
    }

    /// Periodic safety net: while a workout is active, re-assert that the HK session is
    /// running and that HR samples have arrived recently. If either check fails we ask
    /// WorkoutSessionManager to (re)start. This covers ambient-mode drops, transient HK
    /// errors, and silent HR streams.
    func startHRWatchdog() {
        guard hrWatchdogTimer == nil else { return }
        hrWatchdogTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.runHRWatchdog()
        }
    }

    func stopHRWatchdog() {
        hrWatchdogTimer?.invalidate()
        hrWatchdogTimer = nil
    }

    private func runHRWatchdog() {
        // Converge on the phone's latest PUSHED state (works without reachability) so we
        // notice "workout ended" and tear the session down even when both apps are
        // backgrounded — this is the reliable phone-end teardown path.
        //
        // We deliberately do NOT restart or re-create the workout session here. Re-creating
        // it on HR gaps (which are normal indoors / from wrist position) stacked up orphaned
        // HKWorkoutSessions — the "multiple Schlift timers" zombies that kept the app active.
        // The session is created once at workout start and ended once at workout end; an HR
        // gap just means no samples for a bit, not a reason to spawn another session.
        ingestLatestApplicationContext()
        // The last readings, if none has come since to take them along.
        sendHeartRateIfDue()
        // ALSO actively pull the phone's current state. Ending on the phone while the watch is
        // backgrounded is the case that wasn't tearing down: the phone's pushed end can be
        // delayed, and the cached applicationContext may be stale. The watch app is alive
        // (the session keeps it running), so it can ask the phone — which iOS wakes to reply —
        // for the latest snapshot. When that snapshot is "ended",
        // handleSnapshot -> manageCompanionSession tears the session down: within ~10s lit,
        // ~30s dimmed. Dimmed it is asked less, as each ask wakes the phone; the pushed end
        // and the mirrored session usually get there first.
        // A tick may come a moment early: half a tick's grace.
        let waited = Date().timeIntervalSince(askedPhoneAt)
        let due = isFaceLit || snapshot == nil ? Self.sendSeconds : Self.dimmedAskSeconds
        // Heart rate went with an ask: that was this one.
        if waited < 0 || waited >= due - 5 {
            requestSnapshotFromPhone()
        }
    }

    // Called from the WKApplicationDelegate when the phone cold-launches us via
    // startWatchApp(with:). We must start the HK session from this launch path (see
    // WatchAppDelegate). ensureSessionActive is idempotent, so if a snapshot has already
    // started the session this is a no-op. HR samples collected before the phone's
    // snapshot supplies a workoutID are dropped until then; the session staying active is
    // what keeps us alive in the background so the snapshot can arrive.
    func startCompanionSessionFromLaunch() {
        launchedAtMs = phoneNowMs()
        workoutSessionManager.ensureSessionActive(for: "")
        startHRWatchdog()
    }

    /// watchOS started us again after a crash mid-workout: the session is still running
    /// and is taken back up.
    func recoverCompanionSession() {
        startHRWatchdog()
        workoutSessionManager.recoverSession { [weak self] in
            // The phone may have said the workout is over before the session was back: its
            // later snapshots are passed over, so nothing else would end it.
            guard let self = self, !self.endedWorkoutID.isEmpty else { return }
            self.stopHRWatchdog()
            self.workoutSessionManager.endSessionIfActive()
        }
    }
}
