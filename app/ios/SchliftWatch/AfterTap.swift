import Foundation

extension Workout_V1_WearWorkoutSnapshot {
    /// The face after a tap on `setID` at `atMs` (the phone's clock), as the phone said it
    /// would be (`WearAfterTap`), shown until the phone's own picture comes. Nil when the
    /// phone didn't say: the face waits for it. Nothing more is offered to tap until then.
    func face(afterTapOn setID: String, atMs: Int64) -> Workout_V1_WearWorkoutSnapshot? {
        guard hasAfterTap, afterTap.setID == setID else { return nil }
        let after = afterTap
        var next = self
        next.clearAfterTap()
        next.actions = []
        next.state = after.state
        next.youCard.stateLabel = after.stateLabel
        if after.state == .resting {
            next.liftingStartedAtMs = 0
            next.lastSetEndedAtMs = atMs
            next.restUntilMs = atMs + after.restMs
        } else {
            next.restUntilMs = 0
            next.liftingStartedAtMs = atMs
            next.liftingTargetSeconds = after.liftingTargetSeconds
            next.liftingRepMs = after.liftingRepMs
            next.liftingLeadMs = after.liftingLeadMs
            next.liftingTargetReps = after.liftingTargetReps
            next.liftingOpenEnded = after.liftingOpenEnded
        }
        var circle = (state: after.circleState, text: after.circleText)
        // A timed set is done with the seconds got.
        if after.state == .resting, let got = timedSetGot(self, nowMs: atMs) {
            circle = (got < liftingTargetSeconds ? .short : after.circleState, "\(got)s")
        }
        for index in next.circles.indices where next.circles[index].setID == setID {
            next.circles[index].state = circle.state
            next.circles[index].text = circle.text
        }
        return next
    }

    /// Whether the workout is over: all done, and no End left to tap.
    var saysEnded: Bool {
        state == .allDone && !actions.contains { $0.type == .endWorkout }
    }

    /// This face with its set `setID` done, `got` what it came to if it counts, when `then`
    /// has left it for the next exercise or the workout's end. End workout is as big as half
    /// the face, right where a tap takes a rep off, so it waits for the set's window.
    func face(
        doneBy setID: String,
        got: String?,
        then: Workout_V1_WearWorkoutSnapshot
    ) -> Workout_V1_WearWorkoutSnapshot {
        var next = self
        next.clearAfterTap()
        next.actions = []
        next.state = then.state
        next.youCard.stateLabel = then.state == .allDone ? WatchCopy.allDone : then.youCard.stateLabel
        next.liftingStartedAtMs = 0
        next.lastSetEndedAtMs = then.lastSetEndedAtMs
        next.restUntilMs = then.restUntilMs
        for index in next.circles.indices where next.circles[index].setID == setID {
            next.circles[index].state = .full
            if let got {
                next.circles[index].text = got
            }
        }
        return next
    }
}
