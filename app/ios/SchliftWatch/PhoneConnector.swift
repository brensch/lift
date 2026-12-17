import Foundation
import WatchConnectivity
import WatchKit

class PhoneConnector: NSObject, ObservableObject, WCSessionDelegate {
    /// Shared so the WKApplicationDelegate (which handles the phone-initiated launch) and
    /// the SwiftUI view tree both talk to the same connector — and so a cold background
    /// launch can reach it before any view, and therefore any @StateObject, exists.
    static let shared = PhoneConnector()

    static let restCompletionCatchUpWindowMs: Int64 = 15000

    @Published var snapshot: Workout_V1_WearWorkoutSnapshot?
    /// Not published: the face reads it on its own tick (every second lit, about once a
    /// minute dimmed), so a reading does not redraw the always-on face between its ticks.
    private(set) var latestBpm: Double?
    @Published private(set) var isActionPending = false
    /// The phone's clock, as this watch reads it: every time shown or sent is on it.
    let clock = PhoneClock()

    private var heartbeatTimer: Timer?
    private let workoutSessionManager = WorkoutSessionManager()
    let sensorBatchOutbox = WatchSensorBatchOutbox()
    private var pendingActionTimeout: DispatchWorkItem?
    /// The tap waiting for the phone's answer, while `snapshot` is what the phone said it
    /// leads to; and the phone's latest own picture, to go back to if no answer comes.
    private var foretoldIntentID: String?
    private var confirmedSnapshot: Workout_V1_WearWorkoutSnapshot?
    var restExpiryRequest: DispatchWorkItem?
    var restCompletionHaptic: DispatchWorkItem?
    var scheduledRestCompletionForRestUntil: Int64 = 0
    var lastHapticForRestUntil: Int64 = 0
    private var lastSnapshotKey: String?
    // Set when the user taps "End Workout" on the watch (or the phone sends a dedicated end).
    // Two jobs: (1) block a stale "all sets done" snapshot from restarting the session we
    // just tore down; (2) drive the UI OPTIMISTICALLY — @Published so ContentView re-renders
    // the instant we end, showing the ended state ("Done") without waiting for the phone to
    // push a fresh snapshot back (that round-trip is unreliable, which is why the button
    // appeared to "not update"). Reset when a new/different workout starts.
    @Published private(set) var endedWorkoutID: String = ""
    var pendingHRSamples: [Workout_V1_WorkoutHeartRatePoint] = []
    let hrLock = NSLock()
    var pendingHRWorkoutID: String = ""
    var hrWatchdogTimer: Timer?

    override init() {
        super.init()
        workoutSessionManager.onLatestHeartRateChanged = { [weak self] bpm in
            self?.latestBpm = bpm
        }
        workoutSessionManager.onHeartRateSample = { [weak self] sampledAt, bpm in
            guard let self = self else { return }
            var point = Workout_V1_WorkoutHeartRatePoint()
            point.sampledAtMs = self.clock.phoneMs(of: sampledAt)
            point.bpm = Float(bpm)
            self.bufferAndFlushHRSample(point)
        }
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
        #if DEBUG
            applyDebugLaunch()
        #endif
    }

    deinit {
        heartbeatTimer?.invalidate()
        hrWatchdogTimer?.invalidate()
        pendingActionTimeout?.cancel()
        restExpiryRequest?.cancel()
        restCompletionHaptic?.cancel()
    }

    // Called from the WKApplicationDelegate when the phone cold-launches us via
    // startWatchApp(with:). We must start the HK session from this launch path (see
    // WatchAppDelegate). ensureSessionActive is idempotent, so if a snapshot has already
    // started the session this is a no-op. HR samples collected before the phone's
    // snapshot supplies a workoutID are dropped until then; the session staying active is
    // what keeps us alive in the background so the snapshot can arrive.
    func startCompanionSessionFromLaunch() {
        workoutSessionManager.ensureSessionActive()
        startHRWatchdog()
    }

    // MARK: - Send intent to phone

    /// Force-ends the watch's HK workout session right now and blocks a stale "all sets
    /// done" snapshot from restarting it. Called when the user finishes from the watch's
    /// complete screen — including when the workout was already ended on the phone but the
    /// session lingered (watchOS has no always-on listener like Android, so the phone's
    /// "ended" snapshot can be missed/delayed and the HR watchdog keeps re-asserting it).
    func endLocalSession(workoutID explicitID: String? = nil) {
        // Prefer an explicit id (from the phone's dedicated end command) so we end the right
        // workout even if our own snapshot is stale; fall back to the current snapshot.
        let id = (explicitID?.isEmpty == false ? explicitID : nil) ?? snapshot?.workoutID
        if let id = id, !id.isEmpty {
            endedWorkoutID = id
        }
        stopHRWatchdog()
        hrLock.lock()
        pendingHRWorkoutID = ""
        pendingHRSamples.removeAll()
        hrLock.unlock()
        workoutSessionManager.endSessionIfActive()
    }

    // MARK: - WCSessionDelegate

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if let error = error {
            print("SchliftWatch: WCSession activation failed: \(error)")
        }
        if activationState == .activated, !session.receivedApplicationContext.isEmpty {
            handleIncomingMessage(session.receivedApplicationContext)
        }
        if activationState == .activated {
            flushPendingSensorBatches()
            requestSnapshotFromPhone()
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        guard session.isReachable else { return }
        DispatchQueue.main.async {
            if self.snapshot == nil {
                self.requestSnapshotFromPhone()
            }
        }
    }

    func session(_: WCSession, didReceiveMessage message: [String: Any]) {
        handleIncomingMessage(message)
    }

    func session(
        _: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        handleIncomingMessage(message)
        replyHandler([:])
    }

    func session(_: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handleIncomingMessage(applicationContext)
    }

    func session(_: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        handleIncomingMessage(userInfo)
    }

    // MARK: - Private

    func setUIVisible(_ visible: Bool) {
        if visible {
            startHeartbeat()
            reconcileRestCompletionAlert()
            sendHeartbeat()
            requestSnapshotFromPhone()
            // Also pull the last state the phone PUSHED. requestSnapshotFromPhone needs the
            // phone to be reachable to reply; receivedApplicationContext is cached locally and
            // works even when the phone app is backgrounded — so this is how we reliably pick
            // up "workout ended" on wrist-raise after the user ended on the phone.
            ingestLatestApplicationContext()
        } else {
            stopHeartbeat()
        }
    }

    /// Now, on the phone's clock (unix ms): what the snapshot's times are compared
    /// against, and what every intent carries.
    func phoneNowMs() -> Int64 {
        clock.nowMs()
    }

    func handleSnapshot(_ snapshot: Workout_V1_WearWorkoutSnapshot) {
        // This workout has already been ended (and torn down) from the watch. Ignore further
        // snapshots for it so a late "all done"/"complete" push can't re-surface the stale
        // complete screen after the user has moved on. A new workout has a different id and
        // resets endedWorkoutID via manageCompanionSession, so this never blocks new sessions.
        if !endedWorkoutID.isEmpty && snapshot.workoutID == endedWorkoutID {
            return
        }
        // Drop-stale guard: out-of-order publishes from the phone (unawaited
        // sends + last-writer-wins native cache) could otherwise clobber newer
        // state with an older snapshot. `emittedAtMs` is monotonic per workout.
        if let existing = confirmedSnapshot ?? self.snapshot,
           existing.workoutID == snapshot.workoutID,
           snapshot.emittedAtMs > 0,
           snapshot.emittedAtMs < existing.emittedAtMs
        {
            return
        }
        // The phone's, but from before it took the tap the face already shows: kept to go
        // back to. An older phone names no tap, and foretells none.
        if let waiting = foretoldIntentID, existingWorkout(is: snapshot), snapshot.lastIntentID != waiting {
            confirmedSnapshot = snapshot
            return
        }
        foretoldIntentID = nil
        confirmedSnapshot = nil
        let snapshotKey = meaningfulSnapshotKey(snapshot)
        self.snapshot = snapshot
        manageCompanionSession(for: snapshot)
        if isActionPending || lastSnapshotKey != snapshotKey {
            clearPendingAction()
        }
        lastSnapshotKey = snapshotKey
        scheduleRestExpiryRequest(for: snapshot)
        reconcileRestCompletionAlert()
    }

    private func existingWorkout(is snapshot: Workout_V1_WearWorkoutSnapshot) -> Bool {
        self.snapshot?.workoutID == snapshot.workoutID
    }

    /// The face goes on to what the phone said the tap leads to, until it answers
    /// `intentID` or the 2 s are up.
    func foretell(_ shown: Workout_V1_WearWorkoutSnapshot, intentID: String) {
        confirmedSnapshot = snapshot
        foretoldIntentID = intentID
        snapshot = shown
    }

    private func manageCompanionSession(for snapshot: Workout_V1_WearWorkoutSnapshot) {
        // A new/different workout clears any prior watch-initiated end.
        if !endedWorkoutID.isEmpty, snapshot.workoutID != endedWorkoutID {
            endedWorkoutID = ""
        }
        // Finishing the planned sets (ALL_DONE) keeps the session alive while an End action
        // is still offered — the user may add more. The session ends only on an explicit
        // End Workout: either the phone drops the End action from the snapshot (handled
        // here), or the user ends from the watch (locallyEnded, set in sendIntent).
        let locallyEnded = !endedWorkoutID.isEmpty && snapshot.workoutID == endedWorkoutID
        let hasEndWorkoutAction = snapshot.actions.contains { $0.type == .endWorkout }
        let activeWorkout = !locallyEnded && !snapshot.workoutID.isEmpty &&
            (snapshot.state != .allDone || hasEndWorkoutAction)
        if activeWorkout {
            hrLock.lock()
            pendingHRWorkoutID = snapshot.workoutID
            hrLock.unlock()
            workoutSessionManager.ensureSessionActive()
            startHRWatchdog()
            flushPendingSensorBatches()
        } else {
            // If this snapshot says the workout is ENDED (all sets done AND no End action),
            // lock it as ended. Without this, a snapshot-driven end (e.g. ending on the phone)
            // left endedWorkoutID empty, so the very next snapshot could flip activeWorkout
            // back true and RESTART the HK session — the intermittent "hk: running after
            // finishing". (The watch-button/dedicated-command paths already set it.)
            if !snapshot.workoutID.isEmpty,
               snapshot.state == .allDone,
               !hasEndWorkoutAction
            {
                endedWorkoutID = snapshot.workoutID
            }
            hrLock.lock()
            pendingHRWorkoutID = ""
            pendingHRSamples.removeAll()
            hrLock.unlock()
            stopHRWatchdog()
            workoutSessionManager.endSessionIfActive()
        }
    }

    /// What a tap can change. A snapshot with a different key re-enables the buttons
    /// before the 2 s safety timeout; one with the same key is the phone re-sending.
    private func meaningfulSnapshotKey(_ snapshot: Workout_V1_WearWorkoutSnapshot) -> String {
        [
            snapshot.workoutID,
            "\(snapshot.state.rawValue)",
            "\(snapshot.restUntilMs)",
            "\(snapshot.liftingStartedAtMs)",
            snapshot.youCard.stateLabel,
            snapshot.actions.map { "\($0.type.rawValue)" }.joined(separator: ","),
            snapshot.circles.map { "\($0.setID):\($0.state.rawValue):\($0.text)" }.joined(separator: ","),
            snapshot.youCard.weightText,
            snapshot.youCard.repsText,
        ].joined(separator: "|")
    }

    func beginPendingAction() {
        isActionPending = true
        pendingActionTimeout?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.giveUpOnAnswer()
        }
        pendingActionTimeout = workItem
        // Safety timeout: the button re-enables 2s after a tap even if no fresh snapshot
        // arrives. Normal reply is <500ms, so 2s is ample and avoids the old 8s "stuck
        // grey" window users complained about.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: workItem)
    }

    /// No answer: the face goes back to what the phone last said, with a buzz if it had
    /// moved on from it. A tap still on its way shows when the phone has it.
    private func giveUpOnAnswer() {
        if foretoldIntentID != nil, let confirmed = confirmedSnapshot {
            foretoldIntentID = nil
            confirmedSnapshot = nil
            snapshot = confirmed
            WKInterfaceDevice.current().play(.failure)
        }
        clearPendingAction()
    }

    private func clearPendingAction() {
        pendingActionTimeout?.cancel()
        pendingActionTimeout = nil
        isActionPending = false
    }

    private func startHeartbeat() {
        guard heartbeatTimer == nil else { return }
        heartbeatTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.sendHeartbeat()
        }
    }

    private func stopHeartbeat() {
        heartbeatTimer?.invalidate()
        heartbeatTimer = nil
    }
}

/// The phone's clock, as this watch estimates it. Each snapshot says when the phone
/// sent it (`emittedAtMs`, its clock); it arrives here some delivery time later, so
/// `emitted − arrived` is the phone's lead on this watch less that delivery: never more
/// than the true lead. The largest of the last ten minutes' is taken (the quickest
/// delivery). A snapshot seen before (the cached application context, a reply with
/// cached bytes) says nothing new, and one more than five seconds behind was delivered
/// late (the two clocks are NTP-synced to well within that), so neither counts. With no
/// reading yet, the watch's own clock stands for the phone's.
final class PhoneClock {
    private static let windowMs: Int64 = 10 * 60000
    private static let lateMs: Int64 = 5000

    private let lock = NSLock()
    private var readings: [(arrivedMs: Int64, aheadMs: Int64)] = []
    private var latestEmittedMs: Int64 = 0
    private var aheadMs: Int64 = 0

    /// A snapshot sent at `emittedAtMs` (the phone's clock) arrived at `arrivedMs`
    /// (this watch's).
    func observe(emittedAtMs: Int64, arrivedMs: Int64) {
        guard emittedAtMs > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        guard emittedAtMs > latestEmittedMs else { return }
        latestEmittedMs = emittedAtMs
        let ahead = emittedAtMs - arrivedMs
        guard ahead >= -PhoneClock.lateMs else { return }
        readings.append((arrivedMs: arrivedMs, aheadMs: ahead))
        readings.removeAll { arrivedMs - $0.arrivedMs > PhoneClock.windowMs }
        aheadMs = readings.map { $0.aheadMs }.max() ?? aheadMs
    }

    private var ahead: Int64 {
        lock.lock()
        defer { lock.unlock() }
        return aheadMs
    }

    /// Now on the phone's clock, unix ms.
    func nowMs() -> Int64 {
        phoneMs(of: Date())
    }

    /// `date` (this watch's clock) on the phone's clock, unix ms.
    func phoneMs(of date: Date) -> Int64 {
        PhoneClock.watchMs(date) + ahead
    }

    /// A time on the phone's clock as a moment on this watch's.
    func watchDate(ofPhoneMs phoneMs: Int64) -> Date {
        Date(timeIntervalSince1970: TimeInterval(phoneMs - ahead) / 1000)
    }

    /// `date` in unix ms on this watch's own clock.
    static func watchMs(_ date: Date = Date()) -> Int64 {
        Int64((date.timeIntervalSince1970 * 1000).rounded())
    }
}

enum WatchPaths {
    static let phoneToWearSnapshot = "/schlift/phone/snapshot"
    static let phoneToWearLaunch = "/schlift/phone/launch"
    static let phoneToWearEndWorkout = "/schlift/phone/end_workout"
    static let phoneToWearClockSync = "/schlift/phone/clock_sync"
    static let phoneToWearSensorBatchAck = "/schlift/phone/sensor_batch_ack"
    static let wearToPhoneIntent = "/schlift/wear/intent"
    static let wearToPhoneSensorBatch = "/schlift/wear/sensor_batch"
    static let wearToPhoneHeartbeat = "/schlift/wear/ui_heartbeat"
    static let wearToPhoneClockSync = "/schlift/wear/clock_sync"
    static let wearToPhoneSnapshotRequest = "/schlift/wear/snapshot_request"
}

#if DEBUG
    /// Debug builds only: a snapshot and heart rate from the launch environment, as the
    /// phone would send them, so the face can be shown (and screenshotted for the stores)
    /// on a simulator with no phone paired. `scripts/capture_watch_screenshots.py` sets
    /// them through `simctl launch`:
    ///
    ///     SIMCTL_CHILD_SCHLIFT_SNAPSHOT=<base64 WearWorkoutSnapshot>
    ///     SIMCTL_CHILD_SCHLIFT_BPM=141
    ///     SIMCTL_CHILD_SCHLIFT_PLATES=1   (opens the plate screen; see FaceScreen)
    extension PhoneConnector {
        func applyDebugLaunch() {
            let env = ProcessInfo.processInfo.environment
            if let bpm = env["SCHLIFT_BPM"].flatMap(Double.init) {
                latestBpm = bpm
            }
            guard let encoded = env["SCHLIFT_SNAPSHOT"],
                  let data = Data(base64Encoded: encoded),
                  let snapshot = try? Workout_V1_WearWorkoutSnapshot(serializedBytes: data)
            else { return }
            // Straight to the face: no HealthKit session for a snapshot no phone sent.
            self.snapshot = snapshot
        }
    }
#endif
