import Foundation
import WatchConnectivity

extension PhoneConnector {
    /// The system lets this app run on: its workout session is running, or it is on screen.
    private var isSureToRun: Bool {
        isFaceLit || workoutSessionManager.isRunning
    }

    /// Buzzes the reps of a paced set, while this app is sure to run: in its workout session,
    /// or on screen.
    func followPace() {
        let shown = snapshot.flatMap { WearProtocol.updateNeeded($0) == nil ? $0 : nil }
        let set = shown?.circles.first { $0.state == .lifting }
        guard let shown, let set, let pace = Pace(shown), isSureToRun else {
            paceCues.follow(nil, setID: "")
            return
        }
        paceCues.follow(pace, setID: set.setID)
    }

    /// Says this watch buzzes the set: only one of the two does. Now or not at all: late, it
    /// would quiet a phone nothing buzzes beside.
    func tellCueing(setID: String, startMs: Int64) -> Bool {
        guard let snapshot, WCSession.default.isReachable else { return false }
        var cueing = Workout_V1_CueingIntent()
        cueing.workoutID = snapshot.workoutID
        cueing.setID = setID
        cueing.startedAtMs = startMs
        var intent = Workout_V1_WearIntent()
        intent.intentID = UUID().uuidString
        intent.intent = .cueing(cueing)
        guard let data = try? intent.serializedData() else { return false }
        WCSession.default.sendMessage(
            ["path": WatchPaths.wearToPhoneIntent, "data": data], replyHandler: nil
        ) { error in
            print("SchliftWatch: cueing not delivered: \(error)")
        }
        return true
    }
}
