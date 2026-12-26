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
    /// The face it was done on, drawn until the window is over whatever comes meanwhile, so
    /// the face changes once and not twice. Nil when the phone hadn't said what Done leads
    /// to: its own picture is drawn.
    let face: Workout_V1_WearWorkoutSnapshot?
    /// Its reps as tapped so far.
    var reps: String
    var until: Date
    /// The last rep tap the phone hasn't counted yet.
    var repTap: String?

    init(_ circle: Workout_V1_WearSetCircle, face: Workout_V1_WearWorkoutSnapshot?) {
        self.face = face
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

    /// What to draw while the window runs, the phone's latest being `snapshot`: the face the
    /// set was done on, with the set as tapped.
    func drawn(on snapshot: Workout_V1_WearWorkoutSnapshot) -> Workout_V1_WearWorkoutSnapshot {
        counted(on: face ?? snapshot)
    }

    /// `snapshot` with the set as tapped.
    func counted(on snapshot: Workout_V1_WearWorkoutSnapshot) -> Workout_V1_WearWorkoutSnapshot {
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
    /// A set done longer ago than this has had its moment.
    private static let newlyDoneMs: Int64 = 2000
    /// A tap not counted by now never reached the phone: its count is the count.
    private static let uncountedSeconds: TimeInterval = 15

    /// What a picture of the phone's means for a set just done: a set started or a question
    /// ends it; a set done on the phone starts one; the phone's count, once it has every
    /// tap, is the count.
    func heard(_ snapshot: Workout_V1_WearWorkoutSnapshot, before: Workout_V1_WearWorkoutSnapshot?) {
        if let held = uncounted,
           held.repTap == snapshot.lastIntentID || before?.workoutID != snapshot.workoutID
           || Date().timeIntervalSince(held.until) > Self.uncountedSeconds
        {
            uncounted = nil
        }
        if snapshot.circles.contains(where: { $0.state == .lifting }) || snapshot.hasQuestion {
            endJustDone()
            return
        }
        if let before {
            guard before.workoutID == snapshot.workoutID else {
                endJustDone()
                return
            }
            holdIfDone(on: snapshot, before: before)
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

    /// The set being lifted `before`, held if `snapshot` has it done. The last of an exercise
    /// is not on the next one's face: it is done if its circle is gone. Not one done a while
    /// ago, that this watch hears of only now, waking: its moment is past.
    private func holdIfDone(
        on snapshot: Workout_V1_WearWorkoutSnapshot,
        before: Workout_V1_WearWorkoutSnapshot
    ) {
        guard var lifted = before.circles.first(where: { $0.state == .lifting }),
              justDone?.setID != lifted.setID,
              phoneNowMs() - snapshot.lastSetEndedAtMs < Self.newlyDoneMs
        else { return }
        let done = snapshot.circles.first { $0.setID == lifted.setID }
        guard done?.state.isDone ?? true else { return }
        // The phone's own face has moved on from it: the one before, with it done.
        let left = done == nil || snapshot.state == .allDone
        let got = gotSoFar(before, nowMs: snapshot.lastSetEndedAtMs, dim: false)
        let face = before.face(afterTapOn: lifted.setID, atMs: snapshot.lastSetEndedAtMs)
            ?? (left ? before.face(doneBy: lifted.setID, got: got, then: snapshot) : nil)
        lifted.state = .full
        hold(done ?? face?.circles.first { $0.setID == lifted.setID } ?? lifted, face: face)
    }

    /// `circle`, just done, held on `face` for its window.
    func hold(_ circle: Workout_V1_WearSetCircle, face: Workout_V1_WearWorkoutSnapshot?) {
        justDone = JustDone(circle, face: face)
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
            // Its last tap not counted yet: the count stays, not back to the one before it.
            if self?.justDone?.repTap != nil {
                self?.uncounted = self?.justDone
            }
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
