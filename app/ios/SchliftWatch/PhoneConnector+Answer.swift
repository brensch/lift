import Foundation
import WatchKit

/// A tap's wait for the phone's answer, and what the face shows meanwhile.
extension PhoneConnector {
    /// The face goes on to what the phone said the tap leads to, until it answers
    /// `intentID` or `answerSeconds` are up.
    func foretell(_ shown: Workout_V1_WearWorkoutSnapshot, intentID: String) {
        confirmedSnapshot = snapshot
        foretoldIntentIDs = [intentID]
        snapshot = shown
        followPace()
        reconcileRestCompletionAlert()
    }

    /// When the phone is asked for a tap's answer, in seconds after it.
    private static let askAfter: [TimeInterval] = [1, 2.5, 5, 9]

    /// The phone pushes its answer to `intentID`, but iOS can refuse every push (it does while
    /// it believes this app isn't installed). An answer to an ask always gets through, so one
    /// that is slow to come is asked for, and not left to the next 10 s ask.
    func askForAnswer(to intentID: String) {
        unansweredIntentID = intentID
        for seconds in Self.askAfter {
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
                guard let self = self, self.unansweredIntentID == intentID else { return }
                WatchLog.shared.add("no answer pushed in \(seconds)s, asking")
                self.requestSnapshotFromPhone()
            }
        }
    }

    /// `intentID` was sent after the tap waiting for its answer, if one is.
    func sentSince(_ intentID: String) {
        if !foretoldIntentIDs.isEmpty {
            foretoldIntentIDs.insert(intentID)
        }
    }

    /// How long a tap waits for the phone's answer. One whose face is already shown can
    /// wait longer: it is always delivered, if late (`sendToPhone`), so going back sooner
    /// only showed the old face until the answer came and moved it on again.
    private static let answerSeconds: TimeInterval = 2
    private static let shownAnswerSeconds: TimeInterval = 15

    func beginPendingAction(shown: Bool) {
        isActionPending = true
        pendingActionTimeout?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.giveUpOnAnswer()
        }
        pendingActionTimeout = workItem
        // Safety timeout: with nothing new shown, the button re-enables 2s after a tap even
        // if no fresh snapshot arrives. Normal reply is <500ms, so 2s is ample and avoids
        // the old 8s "stuck grey" window users complained about.
        let seconds = shown ? Self.shownAnswerSeconds : Self.answerSeconds
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: workItem)
    }

    /// No answer: the face goes back to what the phone last said, with a buzz if it had
    /// moved on from it. A tap still on its way shows when the phone has it.
    private func giveUpOnAnswer() {
        WatchLog.shared.add("no answer to a tap\(foretoldIntentIDs.isEmpty ? "" : ", gone back")")
        if !foretoldIntentIDs.isEmpty, let confirmed = confirmedSnapshot {
            foretoldIntentIDs = []
            confirmedSnapshot = nil
            snapshot = confirmed
            endJustDone()
            followPace()
            reconcileRestCompletionAlert()
            WKInterfaceDevice.current().play(.failure)
        }
        clearPendingAction()
    }

    func clearPendingAction() {
        pendingActionTimeout?.cancel()
        pendingActionTimeout = nil
        isActionPending = false
    }
}
