import Foundation
import WatchConnectivity

/// This watch's workout session, begun and ended with the phone's workout.
extension PhoneConnector {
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
        // Nothing of it is still to come: no buzz, no answer to a tap.
        dropWaitingTap()
        restExpiryRequest?.cancel()
        followPace()
        reconcileRestCompletionAlert()
        // A session launched since the phone last spoke of this workout is the next one's.
        if let shown = snapshot, launchedAtMs > shown.emittedAtMs {
            requestSnapshotFromPhone()
        } else {
            endSession()
        }
    }

    func endSession() {
        stopHRWatchdog()
        followHeartRate(of: "")
        if !WCSession.default.isReachable {
            queueWhatIsLeft()
        }
        workoutSessionManager.endSessionIfActive()
    }

    /// Whether an end told by `snapshot` is about the session running now, not one the phone
    /// has launched this app for since. What it answers well after a launch is how it is now;
    /// straight after, it may not have pictured the new workout yet.
    func isOfSessionNow(_ snapshot: Workout_V1_WearWorkoutSnapshot, by way: String) -> Bool {
        snapshot.emittedAtMs > launchedAtMs ||
            (way == "reply" && phoneNowMs() - launchedAtMs > Self.launchSettledMs)
    }

    private static let launchSettledMs: Int64 = 8000

    /// `snapshot`, unless its workout is over.
    var live: Workout_V1_WearWorkoutSnapshot? {
        snapshot.flatMap { $0.saysEnded || $0.workoutID == endedWorkoutID ? nil : $0 }
    }

    func manageCompanionSession(for snapshot: Workout_V1_WearWorkoutSnapshot, by way: String) {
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
            followHeartRate(of: snapshot.workoutID)
            workoutSessionManager.ensureSessionActive(for: snapshot.workoutID)
            startHRWatchdog()
        } else {
            // If this snapshot says the workout is ENDED (all sets done AND no End action),
            // lock it as ended. Without this, a snapshot-driven end (e.g. ending on the phone)
            // left endedWorkoutID empty, so the very next snapshot could flip activeWorkout
            // back true and RESTART the HK session — the intermittent "hk: running after
            // finishing". (The watch-button/dedicated-command paths already set it.)
            if !snapshot.workoutID.isEmpty, snapshot.saysEnded {
                endedWorkoutID = snapshot.workoutID
            }
            // Said before the phone launched this app for the next one: not about its session.
            if isOfSessionNow(snapshot, by: way) {
                endSession()
            }
        }
    }
}
