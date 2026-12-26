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
    /// Nil once it is old: a watch off the wrist, or whose session stopped, has none.
    var latestBpm: Double? {
        Date().timeIntervalSince(bpmAt) < Self.bpmSeconds ? newestBpm : nil
    }

    private static let bpmSeconds: TimeInterval = 60
    private var newestBpm: Double?
    private var bpmAt = Date.distantPast
    @Published var isActionPending = false
    /// A set just done, while its window runs: a tap on it is a rep (`JustDone`).
    @Published var justDone: JustDone?
    var justDoneEnd: DispatchWorkItem?
    /// The phone's clock, as this watch reads it: every time shown or sent is on it.
    let clock = PhoneClock()

    private var heartbeatTimer: Timer?
    let workoutSessionManager = WorkoutSessionManager()
    let sensorBatchOutbox = WatchSensorBatchOutbox()
    var pendingActionTimeout: DispatchWorkItem?
    /// The tap waiting for the phone's answer, while `snapshot` is what the phone said it
    /// leads to, and those sent since: the phone takes them in order, so its answer to any
    /// has the tap in it. Empty with none waiting. And the phone's latest own picture, to go
    /// back to if no answer comes.
    var foretoldIntentIDs: Set<String> = []
    var confirmedSnapshot: Workout_V1_WearWorkoutSnapshot?
    /// The latest tap sent and not yet answered: the phone is asked for its answer.
    var unansweredIntentID: String?
    var restExpiryRequest: DispatchWorkItem?
    var restCompletionHaptic: StrictTimer?
    lazy var paceCues = PaceCues(
        nowMs: { [weak self] in self?.phoneNowMs() ?? 0 },
        tellPhone: { [weak self] setID, startMs in self?.tellCueing(setID: setID, startMs: startMs) ?? false }
    )
    var lastHapticForRestUntil: Int64 = 0
    private var lastSnapshotKey: String?
    // Set when the user taps "End Workout" on the watch (or the phone sends a dedicated end).
    // Two jobs: (1) block a stale "all sets done" snapshot from restarting the session we
    // just tore down; (2) drive the UI OPTIMISTICALLY — @Published so ContentView re-renders
    // the instant we end, showing the ended state ("Done") without waiting for the phone to
    // push a fresh snapshot back (that round-trip is unreliable, which is why the button
    // appeared to "not update"). Reset when a new/different workout starts.
    // Kept through a launch: the phone's cached snapshot from before the end would start the
    // workout again.
    @Published var endedWorkoutID = UserDefaults.standard.string(forKey: PhoneConnector.endedKey) ?? "" {
        didSet { UserDefaults.standard.set(endedWorkoutID, forKey: Self.endedKey) }
    }

    private static let endedKey = "schlift.ended_workout"
    /// When the phone last launched this app for a workout (its clock): what it says of a
    /// workout ended before then says nothing against the session begun for this one.
    var launchedAtMs: Int64 = 0
    /// The set just done whose taps the phone hasn't all counted, its window over: its count
    /// stays as tapped.
    @Published var uncounted: JustDone?
    var pendingHRSamples: [Workout_V1_WorkoutHeartRatePoint] = []
    let hrLock = NSLock()
    var pendingHRWorkoutID: String = ""
    /// When heart rate last went to the phone. Under `hrLock`: readings come on
    /// HealthKit's own thread.
    var hrSentAt = Date.distantPast
    var hrWatchdogTimer: Timer?
    /// How often the phone is asked where the workout is up to: less with the face dimmed.
    private(set) var isFaceLit = false
    var askedPhoneAt = Date.distantPast
    /// When the ask now on its way went, nil with none; and whether another is wanted after
    /// it. On main (`PhoneConnector+Exchange`).
    var askingSince: Date?
    var asksAgain = false
    /// Whether the phone takes heart rate with an ask: as it last said.
    var phoneTakesHeartRate = true
    /// Heart rate given to watchOS to bring, in this run of the app.
    var queuedBatchIDs: Set<String> = []
    /// The same, each by itself, for a phone from before 26.52.10.
    var queuedSingly: Set<String> = []
    /// A late screen, not drawn while the phone is asked for how it is now.
    var heldLate: Workout_V1_WearWorkoutSnapshot?

    override init() {
        super.init()
        workoutSessionManager.onLatestHeartRateChanged = { [weak self] bpm in
            self?.newestBpm = bpm
            self?.bpmAt = Date()
        }
        workoutSessionManager.onRunningChanged = { [weak self] in
            self?.followPace()
        }
        workoutSessionManager.onHeartRateSample = { [weak self] sampledAt, bpm in
            guard let self = self else { return }
            var point = Workout_V1_WorkoutHeartRatePoint()
            point.sampledAtMs = self.clock.phoneMs(of: sampledAt)
            point.bpm = Float(bpm)
            self.takeHeartRate(point)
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
            handleIncomingMessage(session.receivedApplicationContext, by: "kept")
        }
        if activationState == .activated {
            dropQueuedHeartRate()
            DispatchQueue.main.async {
                self.requestSnapshotFromPhone()
            }
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        WatchLog.shared.add("phone \(session.isReachable ? "in" : "out of") reach")
        guard session.isReachable else { return }
        DispatchQueue.main.async {
            self.requestSnapshotFromPhone()
        }
    }

    func session(_: WCSession, didReceiveMessage message: [String: Any]) {
        handleIncomingMessage(message, by: "live")
    }

    func session(
        _: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        handleIncomingMessage(message, by: "live")
        replyHandler([:])
    }

    func session(_: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        handleIncomingMessage(applicationContext, by: "context")
    }

    func session(_: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        handleIncomingMessage(userInfo, by: "queued")
    }

    // MARK: - Private

    func setUIVisible(_ visible: Bool) {
        isFaceLit = visible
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
        followPace()
    }

    /// Now, on the phone's clock (unix ms): what the snapshot's times are compared
    /// against, and what every intent carries.
    func phoneNowMs() -> Int64 {
        clock.nowMs()
    }

    private func passesOverEnded(_ snapshot: Workout_V1_WearWorkoutSnapshot, by way: String) -> Bool {
        // This workout has already been ended (and torn down) from the watch. Ignore further
        // snapshots for it so a late "all done"/"complete" push can't re-surface the stale
        // complete screen after the user has moved on. A new workout has a different id and
        // resets endedWorkoutID via manageCompanionSession, so this never blocks new sessions.
        guard !endedWorkoutID.isEmpty, snapshot.workoutID == endedWorkoutID else { return false }
        WatchLog.shared.add("passed over, ended here: \(way) \(snapshot.workoutID.prefix(8))")
        unansweredIntentID = nil
        // What the phone answers is how it is now: a session still running is for nothing.
        if isOfSessionNow(snapshot, by: way) {
            endSession()
        }
        return true
    }

    /// Whether `snapshot` is from before the one held, whichever workout it is of: what waited
    /// on the way comes later, and one of a workout thrown away since must not take the face
    /// back to it.
    private func isOlder(_ snapshot: Workout_V1_WearWorkoutSnapshot) -> Bool {
        guard let existing = confirmedSnapshot ?? self.snapshot, snapshot.emittedAtMs > 0 else { return false }
        // Not beside one from a phone whose clock was ahead, and is right now: it would shut
        // out all since.
        return snapshot.emittedAtMs < existing.emittedAtMs &&
            existing.emittedAtMs < PhoneClock.watchMs() + Self.clockSlackMs
    }

    /// The phone's picture, that came `by` one of its ways to this watch.
    func handleSnapshot(_ snapshot: Workout_V1_WearWorkoutSnapshot, by way: String) {
        let what = "\(way) \(snapshot.workoutID.prefix(8)) \(snapshot.state) " +
            "age=\(phoneNowMs() - snapshot.emittedAtMs)ms"
        if passesOverEnded(snapshot, by: way) {
            return
        }
        if isOlder(snapshot) {
            // The one kept is read again every few seconds: nothing to tell.
            if way != "kept" {
                WatchLog.shared.add("passed over, older: \(what)")
            }
            return
        }
        let isShownAlready = confirmedSnapshot == nil && isShown(snapshot)
        if isShownAlready, way == "kept" {
            return
        }
        if isLate(snapshot, by: way) {
            WatchLog.shared.add("late, asking instead: \(what)")
            holdLate(snapshot)
            return
        }
        heldLate = nil
        if snapshot.lastIntentID == unansweredIntentID {
            unansweredIntentID = nil
        }
        // The phone's, but from before it took the tap the face already shows: kept to go
        // back to. An older phone names no tap, and foretells none.
        if !foretoldIntentIDs.isEmpty, !snapshot.saysEnded, existingWorkout(is: snapshot),
           !foretoldIntentIDs.contains(snapshot.lastIntentID)
        {
            confirmedSnapshot = snapshot
            WatchLog.shared.add("held, a tap is waiting: \(what)")
            return
        }
        WatchLog.shared.add("shown: \(what)")
        foretoldIntentIDs = []
        confirmedSnapshot = nil
        let snapshotKey = meaningfulSnapshotKey(snapshot)
        let before = self.snapshot
        // The same again leaves the face alone: dimmed, each drawing costs.
        if !isShownAlready {
            self.snapshot = snapshot
        }
        heard(snapshot, before: before)
        manageCompanionSession(for: snapshot, by: way)
        if isActionPending || lastSnapshotKey != snapshotKey {
            clearPendingAction()
        }
        lastSnapshotKey = snapshotKey
        scheduleRestExpiryRequest(for: snapshot)
        reconcileRestCompletionAlert()
        followPace()
    }

    /// How far the phone's clock and this one may be apart.
    private static let clockSlackMs: Int64 = 60000

    private func existingWorkout(is snapshot: Workout_V1_WearWorkoutSnapshot) -> Bool {
        self.snapshot?.workoutID == snapshot.workoutID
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

    /// With nothing to show, the phone is asked again every few seconds.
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

enum WatchPaths {
    static let phoneToWearSnapshot = "/schlift/phone/snapshot"
    static let phoneToWearLaunch = "/schlift/phone/launch"
    static let phoneToWearEndWorkout = "/schlift/phone/end_workout"
    static let phoneToWearClockSync = "/schlift/phone/clock_sync"
    static let phoneToWearSensorBatchAck = "/schlift/phone/sensor_batch_ack"
    static let wearToPhoneIntent = "/schlift/wear/intent"
    static let wearToPhoneSensorBatch = "/schlift/wear/sensor_batch"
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
                newestBpm = bpm
                bpmAt = .distantFuture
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
