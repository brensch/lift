import Foundation
import HealthKit

class WorkoutSessionManager: NSObject, HKWorkoutSessionDelegate, HKLiveWorkoutBuilderDelegate {
    var onLatestHeartRateChanged: ((Double?) -> Void)?
    /// A heart-rate reading: when it was taken (this watch's clock) and its bpm.
    var onHeartRateSample: ((Date, Double) -> Void)?
    /// The session began or stopped running; on the main thread.
    var onRunningChanged: (() -> Void)?

    private let healthStore = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var starting = false
    private var currentSessionState: HKWorkoutSessionState = .notStarted {
        didSet {
            guard (currentSessionState == .running) != (oldValue == .running) else { return }
            DispatchQueue.main.async { [weak self] in self?.onRunningChanged?() }
        }
    }

    private var builderCollectionStarted = false
    /// True while a graceful end is in flight (stopActivity → .stopped → discard → end()).
    private var endingInProgress = false

    /// The system keeps this app running, dimmed or not on screen.
    var isRunning: Bool {
        currentSessionState == .running
    }

    private var isSessionRunning: Bool {
        session != nil &&
            builder != nil &&
            builderCollectionStarted &&
            currentSessionState == .running
    }

    func ensureSessionActive() {
        guard !isSessionRunning else { return }
        guard HKHealthStore.isHealthDataAvailable() else {
            print("SchliftWatch: HealthKit unavailable on this device")
            return
        }
        guard !starting else { return }
        starting = true
        if session != nil || builder != nil {
            print(
                "SchliftWatch: Resetting unhealthy workout session before restart " +
                    "state=\(currentSessionState.rawValue) collectionStarted=\(builderCollectionStarted)"
            )
            tearDownCurrentSession(endUnderlyingSession: true)
        }
        // HealthKit authorization is requested ONCE by the phone (the Flutter `health`
        // plugin) before the watch is launched; auth is shared across the paired app, so we
        // do not request it again here. A second native request from the watch was racing
        // the phone's grant and leaving heart-rate-read / workout-share toggles unset. Just
        // start — HK silently yields no samples if access was actually denied, which the HR
        // watchdog surfaces.
        startSession()
    }

    private func startSession() {
        guard session == nil, builder == nil else {
            starting = false
            return
        }

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor

        do {
            let startDate = Date()
            let session = try HKWorkoutSession(healthStore: healthStore, configuration: configuration)
            session.delegate = self
            let builder = session.associatedWorkoutBuilder()
            builder.delegate = self
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: healthStore, workoutConfiguration: configuration)

            self.session = session
            self.builder = builder
            currentSessionState = .prepared
            builderCollectionStarted = false

            session.startActivity(with: startDate)
            builder.beginCollection(withStart: startDate) { [weak self] success, error in
                guard let self = self else { return }
                self.starting = false
                if let error = error {
                    print("SchliftWatch: Failed to begin workout collection: \(error)")
                    self.tearDownCurrentSession(endUnderlyingSession: true)
                } else if !success {
                    print("SchliftWatch: Workout collection reported success=false")
                    self.tearDownCurrentSession(endUnderlyingSession: true)
                } else {
                    self.builderCollectionStarted = true
                    print("SchliftWatch: Workout collection started success=\(success)")
                    self.mirror(session)
                }
            }
        } catch {
            print("SchliftWatch: Failed to create workout session: \(error)")
            starting = false
            tearDownCurrentSession(endUnderlyingSession: true)
        }
    }

    /// Mirror the session to the paired iPhone. With mirroring, the phone holds a live
    /// mirror and can END the session directly — Apple's supported way to end a watch
    /// workout from the phone. (Messaging the watch to end itself was unreliable.)
    /// Best-effort; if it fails, watch-side end still works.
    private func mirror(_ session: HKWorkoutSession) {
        guard #available(watchOS 10.0, *) else { return }
        session.startMirroringToCompanionDevice { success, error in
            if let error = error {
                print("SchliftWatch: startMirroringToCompanionDevice failed: \(error)")
            } else {
                print("SchliftWatch: mirroring to companion success=\(success)")
            }
        }
    }

    /// The session still running from before a crash, taken back up. None there, or one
    /// started since: nothing changes, and the next snapshot starts one if it's wanted.
    /// `done` runs either way, on the main thread.
    func recoverSession(then done: @escaping () -> Void) {
        guard session == nil, builder == nil, !starting else {
            done()
            return
        }
        starting = true
        healthStore.recoverActiveWorkoutSession { [weak self] recovered, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                defer { done() }
                self.starting = false
                if let error = error {
                    print("SchliftWatch: Workout session not recovered: \(error)")
                }
                guard let recovered = recovered, self.session == nil else { return }
                let builder = recovered.associatedWorkoutBuilder()
                recovered.delegate = self
                builder.delegate = self
                builder.dataSource = HKLiveWorkoutDataSource(
                    healthStore: self.healthStore,
                    workoutConfiguration: recovered.workoutConfiguration
                )
                self.session = recovered
                self.builder = builder
                self.currentSessionState = recovered.state
                self.builderCollectionStarted = true
                print("SchliftWatch: Workout session recovered state=\(recovered.state.rawValue)")
                self.mirror(recovered)
            }
        }
    }

    func endSessionIfActive() {
        guard let currentSession = session else {
            // Builder without a session (rare) — just discard and reset.
            builder?.discardWorkout()
            resetSessionState()
            DispatchQueue.main.async { [weak self] in self?.onLatestHeartRateChanged?(nil) }
            return
        }
        DispatchQueue.main.async { [weak self] in self?.onLatestHeartRateChanged?(nil) }
        // Apple's documented end sequence for a LIVE-builder session:
        //   stopActivity → (.stopped) → stop+discard the builder → end() → (.ended) → cleanup.
        // Calling end() directly while the live data source is still collecting can leave the
        // session stuck in .stopped and never reach .ended, so the app keeps its
        // workout-processing background runtime (the persistent indicator) alive. We drive the
        // rest from the didChangeTo delegate.
        switch currentSessionState {
        case .running, .prepared, .paused:
            currentSession.stopActivity(with: Date())
        default:
            finalizeStoppedSession()
        }
    }

    /// After the session reaches .stopped: stop the live builder (discardWorkout — no save,
    /// no write auth needed, the phone persists the workout) and then end() the session so it
    /// transitions to .ended and releases the background runtime.
    private func finalizeStoppedSession() {
        guard !endingInProgress else { return }
        endingInProgress = true
        builder?.discardWorkout()
        session?.end()
    }

    private func resetSessionState() {
        session = nil
        builder = nil
        starting = false
        endingInProgress = false
        builderCollectionStarted = false
        currentSessionState = .notStarted
    }

    // MARK: - HKWorkoutSessionDelegate

    func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date _: Date
    ) {
        WatchLog.shared.add("workout session \(fromState.rawValue) → \(toState.rawValue)")
        // Only drive teardown for the session we currently own. The force path
        // (tearDownCurrentSession) nils `session` first, so its transitions fall through here.
        // An old session ending late says nothing about the one that replaced it.
        guard workoutSession === session else { return }
        currentSessionState = toState
        switch toState {
        case .stopped:
            // Reached .stopped (from stopActivity) — finalize the builder and end the session.
            finalizeStoppedSession()
        case .ended:
            // Fully ended — background runtime released. Drop references.
            resetSessionState()
        default:
            break
        }
    }

    func workoutSession(_: HKWorkoutSession, didFailWithError error: Error) {
        WatchLog.shared.add("workout session failed: \(error.localizedDescription)")
        starting = false
        tearDownCurrentSession(endUnderlyingSession: false)
        // Left clean for a retry: the watchdog's snapshot poll (every 10s) reaches
        // handleSnapshot, which calls ensureSessionActive.
    }

    /// The lowest and highest bpm a heart gives: the phone's own bounds.
    static let plausibleBpm: ClosedRange<Double> = 25 ... 250

    static func isPlausibleBpm(_ bpm: Double) -> Bool {
        plausibleBpm.contains(bpm)
    }

    // MARK: - HKLiveWorkoutBuilderDelegate

    func workoutBuilderDidCollectEvent(_: HKLiveWorkoutBuilder) {}

    func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder, didCollectDataOf collectedTypes: Set<HKSampleType>) {
        guard let heartRateType = HKQuantityType.quantityType(forIdentifier: .heartRate),
              collectedTypes.contains(heartRateType),
              let statistics = workoutBuilder.statistics(for: heartRateType),
              let quantity = statistics.mostRecentQuantity()
        else {
            return
        }
        let bpm = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        // 0 before the sensor has a reading, and nonsense off the wrist: never sent or shown.
        guard WorkoutSessionManager.isPlausibleBpm(bpm) else { return }

        let sampledAt = statistics.mostRecentQuantityDateInterval()?.start ?? Date()
        onHeartRateSample?(sampledAt, bpm)

        DispatchQueue.main.async { [weak self] in
            self?.onLatestHeartRateChanged?(bpm)
        }
    }

    /// Immediate, forced teardown — used for reset/error paths (NOT the user-initiated end,
    /// which uses the graceful stopActivity flow above). Order matters: discard the live builder
    /// FIRST (stops the data source) so the session can actually reach .ended when we end() it;
    /// ending before the source stops can strand the session in .stopped (a zombie that keeps
    /// the app's background runtime alive). References are nil'd up front, so this session's
    /// later delegate transitions fall through (workoutSession !== session).
    private func tearDownCurrentSession(endUnderlyingSession: Bool) {
        let existingSession = session
        let existingBuilder = builder

        session = nil
        builder = nil
        starting = false
        endingInProgress = false
        currentSessionState = .notStarted
        builderCollectionStarted = false

        existingBuilder?.discardWorkout()
        if endUnderlyingSession {
            existingSession?.end()
        }
    }
}
