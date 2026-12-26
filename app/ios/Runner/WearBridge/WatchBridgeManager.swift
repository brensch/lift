import Flutter
import Foundation
import HealthKit
import WatchConnectivity

/// Singleton that manages WatchConnectivity on the phone side.
/// Mirrors the Android `WearBridgeManager` — publishes snapshots to watch,
/// receives intents/sensors from watch.
class WatchBridgeManager: NSObject, WCSessionDelegate {
    static let shared = WatchBridgeManager()

    static let phoneToWearSnapshotPath = "/schlift/phone/snapshot"
    private static let phoneToWearLaunchPath = "/schlift/phone/launch"
    private static let phoneToWearEndWorkoutPath = "/schlift/phone/end_workout"
    private static let phoneToWearClockSyncPath = "/schlift/phone/clock_sync"
    static let phoneToWearSensorBatchAckPath = "/schlift/phone/sensor_batch_ack"
    static let wearToPhoneIntentPath = "/schlift/wear/intent"
    static let wearToPhoneSensorBatchPath = "/schlift/wear/sensor_batch"
    static let wearToPhoneClockSyncPath = "/schlift/wear/clock_sync"
    static let wearToPhoneSnapshotRequestPath = "/schlift/wear/snapshot_request"
    /// The watch app's version, as it last said asking for a snapshot.
    static let watchVersionKey = "schlift.watch_version"

    var intentSink: FlutterEventSink?
    var sensorSink: FlutterEventSink?
    /// Taps no Dart is there to take yet, kept through a launch: iOS can end this app before
    /// one is, and the watch won't send them again.
    var pendingIntentPayloads: [Data] = UserDefaults.standard.array(forKey: pendingIntentsKey) as? [Data] ?? [] {
        didSet { UserDefaults.standard.set(pendingIntentPayloads, forKey: Self.pendingIntentsKey) }
    }

    private static let pendingIntentsKey = "schlift.watch_intents"
    /// The latest heart rate batches taken, told again with each answer to the watch: iOS can
    /// refuse the word of each, and the watch sends what it hasn't heard is here for ever.
    /// On `queue`.
    var takenBatchIDs: [String] = []
    var pendingSensorPayloads: [Data] = []
    var pendingClockSyncs: [String: (Int64) -> Void] = [:]
    var lastSnapshotBytes: Data?
    /// The latest of what the watch says it did and of what was sent it, for a problem
    /// report. On `queue`; nil until read from its file.
    var watchLogLines: [String]?
    static let watchHeardKey = "schlift.watch_heard_at"
    private let healthStore = HKHealthStore()
    // The watch mirrors its HKWorkoutSession here (iOS 17+). Holding the mirror lets us end
    // the workout directly from the phone, which propagates to the watch — Apple's supported
    // way to end a watch workout from the phone. Stored untyped because HKWorkoutSession does
    // not exist on iOS < 17 (deployment target is 15.5); cast behind #available at use sites.
    private var mirroredSession: Any?
    let queue = DispatchQueue(label: "com.brensch.schlift.watchbridge", qos: .userInitiated)

    override private init() {
        super.init()
        if WCSession.isSupported() {
            let session = WCSession.default
            session.delegate = self
            session.activate()
        }
        // Receive the watch's mirrored workout session so we can end it from the phone.
        if #available(iOS 17.0, *) {
            healthStore.workoutSessionMirroringStartHandler = { [weak self] session in
                DispatchQueue.main.async {
                    self?.mirroredSession = session
                    print("SchliftWearBridge: received mirrored workout session from watch")
                }
            }
        }
    }

    // MARK: - Sink management

    func setIntentSink(_ sink: FlutterEventSink?) {
        queue.async {
            self.intentSink = sink
            if let sink = sink {
                self.flushPendingIntentPayloads(sink)
            }
        }
    }

    func setSensorSink(_ sink: FlutterEventSink?) {
        queue.async {
            self.sensorSink = sink
            if let sink = sink {
                self.flushPendingSensorPayloads(sink)
            }
        }
    }

    // MARK: - Publish snapshot to watch

    func publishSnapshot(_ bytes: FlutterStandardTypedData) {
        // Kept first: a watch that asks is answered with it, whatever can be pushed.
        let data = bytes.data
        queue.async { self.lastSnapshotBytes = data }
        push(data)
    }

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

        let message: [String: Any] = [
            "path": WatchBridgeManager.phoneToWearSnapshotPath,
            "data": data,
        ]

        do {
            try session.updateApplicationContext(message)
        } catch {
            logForWatch("phone's context refused: \(error.localizedDescription) \(Self.watchState)")
        }

        // Live as well while the watch is awake to take it. Never queued (`transferUserInfo`):
        // a queue delivers every one, in order, and a sleeping watch then draws each old
        // screen as it wakes. The context above holds only the latest, and iOS delivers it to
        // a watch that is asleep or out of reach.
        logForWatch("phone sent snapshot\(session.isReachable ? ", live too" : "")")
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { [weak self] error in
                self?.logForWatch("phone's snapshot failed: \(error.localizedDescription)")
            }
        }
    }

    /// End the watch's workout from the phone. Primary path: end the MIRRORED session
    /// directly — with HKWorkoutSession mirroring the watch's session is reflected here, and
    /// ending it propagates to the watch (Apple's supported phone->watch end). Fallback: the
    /// WCSession message asking the watch app to end its own session, for the case where
    /// mirroring isn't established (older OS, mirror not yet received).
    func endWatchWorkout(workoutId: String) {
        if #available(iOS 17.0, *), let mirrored = mirroredSession as? HKWorkoutSession {
            print("SchliftWearBridge: ending mirrored workout session from phone")
            mirrored.end()
            mirroredSession = nil
        }

        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired else { return }
        let message: [String: Any] = [
            "path": WatchBridgeManager.phoneToWearEndWorkoutPath,
            "data": Data(workoutId.utf8),
        ]
        session.transferUserInfo(message)
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil) { error in
                print("SchliftWearBridge: Failed to send end-workout command: \(error)")
            }
        }
    }

    // MARK: - Watch app management

    func isWatchAppAvailable() -> Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        return session.isPaired && (session.isWatchAppInstalled || Self.heardLately)
    }

    func requestWatchAppOpen(completion: @escaping (Bool) -> Void) {
        let session = WCSession.default
        guard session.activationState == .activated,
              isWatchAppAvailable()
        else {
            completion(false)
            return
        }

        // Preferred path: HKHealthStore.startWatchApp can cold-launch the watch app even
        // when it's closed/suspended (WatchConnectivity cannot — see below). It hands the
        // workout configuration to the watch's WKApplicationDelegate.handle(_:). If the
        // launch can't be honoured for any reason we fall back to the connectivity nudge,
        // so this is strictly additive — no regression versus the old behaviour.
        guard HKHealthStore.isHealthDataAvailable() else {
            wakeWatchViaConnectivity(session: session, completion: completion)
            return
        }

        // All HealthKit permissions are requested ONCE, on the permissions screen after
        // sign-in, by the Flutter `health` plugin (HealthService.requestWorkoutHealthPermissions).
        // Authorization is shared across the paired iPhone + Watch app,
        // so that single grant covers the workout-share access startWatchApp needs. We do NOT
        // request here: a competing native request was racing the plugin's grant and leaving
        // workout-write (and heart-rate-read) unset in Health settings.
        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        healthStore.startWatchApp(with: configuration) { [weak self] success, error in
            if let error = error {
                print("SchliftWearBridge: startWatchApp failed, falling back to connectivity: \(error)")
            }
            if success {
                completion(true)
            } else {
                self?.wakeWatchViaConnectivity(session: session, completion: completion)
            }
        }
    }

    /// Fallback wake path. `sendMessage` foregrounds the watch app only if it is already
    /// running/reachable; otherwise we queue via `transferUserInfo` so the launch intent
    /// is picked up the next time the user opens the app on their wrist. This cannot
    /// cold-launch a suspended app — that's what `startWatchApp` above is for.
    private func wakeWatchViaConnectivity(session: WCSession, completion: @escaping (Bool) -> Void) {
        let message: [String: Any] = ["path": WatchBridgeManager.phoneToWearLaunchPath]
        if session.isReachable {
            session.sendMessage(message, replyHandler: { _ in
                completion(true)
            }, errorHandler: { error in
                print("SchliftWearBridge: sendMessage launch failed, falling back to transferUserInfo: \(error)")
                session.transferUserInfo(message)
                completion(true)
            })
        } else {
            session.transferUserInfo(message)
            completion(true)
        }
    }

    func requestWatchClockSync(completion: @escaping ([String: Int64]?) -> Void) {
        guard WCSession.default.activationState == .activated,
              WCSession.default.isPaired,
              WCSession.default.isReachable
        else {
            completion(nil)
            return
        }

        let requestId = UUID().uuidString
        let sentAtMs = Int64(Date().timeIntervalSince1970 * 1000)
        let message: [String: Any] = [
            "path": WatchBridgeManager.phoneToWearClockSyncPath,
            "data": Data(requestId.utf8),
        ]

        queue.async {
            self.pendingClockSyncs[requestId] = { watchTimeMs in
                let receivedAtMs = Int64(Date().timeIntervalSince1970 * 1000)
                completion([
                    "watchTimeMs": watchTimeMs,
                    "sentAtMs": sentAtMs,
                    "receivedAtMs": receivedAtMs,
                ])
            }
        }

        WCSession.default.sendMessage(message, replyHandler: nil) { [weak self] error in
            print("SchliftWearBridge: Failed clock sync request: \(error)")
            self?.completeClockSync(requestId: requestId, watchTimeMs: nil, completion: completion)
        }

        queue.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let strongSelf = self else { return }
            if strongSelf.pendingClockSyncs.removeValue(forKey: requestId) != nil {
                DispatchQueue.main.async { completion(nil) }
            }
        }
    }

    // MARK: - WCSessionDelegate

    func session(_: WCSession, activationDidCompleteWith _: WCSessionActivationState, error: Error?) {
        if let error = error {
            print("SchliftWearBridge: WCSession activation failed: \(error)")
        }
        dropQueuedSnapshots()
        pushLatest()
    }

    func sessionWatchStateDidChange(_: WCSession) {
        logForWatch("watch state changed: \(Self.watchState)")
        pushLatest()
    }

    func sessionDidBecomeInactive(_: WCSession) {}

    func sessionDidDeactivate(_: WCSession) {
        // Re-activate for multi-watch support
        WCSession.default.activate()
    }

    func session(_: WCSession, didReceiveMessage message: [String: Any]) {
        handleIncomingMessage(message)
    }

    func session(
        _: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        // Snapshot request with a reply handler (the watch's watchdog poll): reply with the
        // latest snapshot bytes on this channel. This reaches the watch even when its app is
        // backgrounded, so a phone-initiated end propagates to the watch within ~10s.
        if message["path"] as? String == WatchBridgeManager.wearToPhoneSnapshotRequestPath {
            UserDefaults.standard.set(Date(), forKey: Self.watchHeardKey)
            if let version = message["version"] as? String {
                UserDefaults.standard.set(version, forKey: Self.watchVersionKey)
            }
            if let lines = message["log"] as? [String], !lines.isEmpty {
                keepWatchLog(lines)
            }
            queue.async {
                var reply: [String: Any] = ["acks": self.takenBatchIDs]
                if let bytes = self.lastSnapshotBytes {
                    reply["data"] = Self.sentNow(bytes)
                }
                replyHandler(reply)
            }
            return
        }
        handleIncomingMessage(message)
        replyHandler([:])
    }

    func session(_: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        handleIncomingMessage(userInfo)
    }

    // MARK: - Private

    private func flushPendingIntentPayloads(_ sink: @escaping FlutterEventSink) {
        let payloads = pendingIntentPayloads
        pendingIntentPayloads.removeAll()
        for payload in payloads {
            DispatchQueue.main.async { sink(FlutterStandardTypedData(bytes: payload)) }
        }
    }

    private func flushPendingSensorPayloads(_ sink: @escaping FlutterEventSink) {
        let payloads = pendingSensorPayloads
        pendingSensorPayloads.removeAll()
        for payload in payloads {
            handOver(payload, to: sink)
        }
    }
}
