import Foundation
import SwiftUI

/// A set just done: until its window is over, a tap on its circle takes a rep off (or, on
/// a set of as many as you can, adds one), shown at once and sent to the phone, whose
/// banner holds the set as long. As Wear's (`FaceTaps.kt`).
struct JustDone {
    /// As long as the phone's banner holds a set: `WorkoutProvider.oneLessWindow`.
    static let window: TimeInterval = 1.25

    let setID: String
    /// Its reps and look as it was done.
    let doneText: String
    let doneState: Workout_V1_WearCircleState
    let countsUp: Bool
    /// Its reps as tapped so far.
    var reps: String
    var until: Date
    /// The last rep tap the phone hasn't counted yet.
    var repTap: String?

    init(_ circle: Workout_V1_WearSetCircle) {
        setID = circle.setID
        doneText = circle.text
        doneState = circle.state
        countsUp = circle.countsUp
        reps = circle.text
        until = Date().addingTimeInterval(Self.window)
    }

    /// As it was done, or, a rep tapped off, short of it (none left, zero), as the phone
    /// will say.
    var state: Workout_V1_WearCircleState {
        if countsUp || reps == doneText {
            return doneState
        }
        return reps == "0" ? .zero : .short
    }

    /// One tap, sent as `intentID`: a rep off, or on, and the window starts again.
    mutating func tapped(_ intentID: String) {
        if let count = Int(reps) {
            reps = String(countsUp ? min(count + 1, 99) : max(count - 1, 0))
        }
        repTap = intentID
        until = Date().addingTimeInterval(Self.window)
    }

    /// `snapshot` with this set drawn as tapped.
    func drawn(on snapshot: Workout_V1_WearWorkoutSnapshot) -> Workout_V1_WearWorkoutSnapshot {
        var next = snapshot
        for index in next.circles.indices where next.circles[index].setID == setID {
            next.circles[index].text = reps
            next.circles[index].state = state
        }
        return next
    }
}

extension Workout_V1_WearCircleState {
    var isDone: Bool {
        self == .full || self == .short || self == .zero
    }
}

extension PhoneConnector {
    /// What a picture of the phone's means for a set just done: a set started or a question
    /// ends it; a set done on the phone starts one; the phone's count, once it has every
    /// tap, is the count.
    func heard(_ snapshot: Workout_V1_WearWorkoutSnapshot, before: Workout_V1_WearWorkoutSnapshot?) {
        if snapshot.circles.contains(where: { $0.state == .lifting }) || snapshot.hasQuestion {
            endJustDone()
            return
        }
        if let lifted = before?.circles.first(where: { $0.state == .lifting }),
           before?.workoutID == snapshot.workoutID,
           let done = snapshot.circles.first(where: { $0.setID == lifted.setID && $0.state.isDone }),
           justDone?.setID != done.setID
        {
            hold(done)
        }
        guard var held = justDone else { return }
        if held.repTap == snapshot.lastIntentID {
            held.repTap = nil
        }
        if held.repTap == nil, let count = snapshot.circles.first(where: { $0.setID == held.setID })?.text {
            held.reps = count
        }
        justDone = held
    }

    /// `circle`, just done, held for its window.
    func hold(_ circle: Workout_V1_WearSetCircle) {
        justDone = JustDone(circle)
        endJustDone(at: JustDone.window)
    }

    /// A tap on the set just done, sent as `intentID`.
    func tookRep(_ intentID: String) {
        justDone?.tapped(intentID)
        endJustDone(at: JustDone.window)
    }

    /// The window over, now or after `delay`.
    func endJustDone(at delay: TimeInterval? = nil) {
        justDoneEnd?.cancel()
        justDoneEnd = nil
        guard let delay else {
            justDone = nil
            return
        }
        let end = DispatchWorkItem { [weak self] in
            self?.justDone = nil
        }
        justDoneEnd = end
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: end)
    }
}

/// The tap window, an orange ring over the circle's edge running down, as the phone's.
struct WindowRing: View {
    let held: JustDone
    let width: CGFloat

    var body: some View {
        TimelineView(.animation) { context in
            let left = min(max(held.until.timeIntervalSince(context.date) / JustDone.window, 0), 1)
            Circle()
                .trim(from: 0, to: left)
                .stroke(WatchPalette.ready, lineWidth: width)
                .rotationEffect(.degrees(-90))
                .padding(width / 2)
        }
    }
}
