import Foundation
import WatchConnectivity
import WatchKit

extension PhoneConnector {
    /// Schedule a snapshot request to fire exactly when the rest timer expires so the
    /// button re-enables at the precise phase boundary rather than waiting up to 3 s
    /// for the next heartbeat.
    func scheduleRestExpiryRequest(for snapshot: Workout_V1_WearWorkoutSnapshot) {
        restExpiryRequest?.cancel()
        restExpiryRequest = nil
        guard WearProtocol.updateNeeded(snapshot) == nil,
              snapshot.state == .resting, snapshot.restUntilMs > 0
        else { return }
        let delayMs = max(0, snapshot.restUntilMs - phoneNowMs())
        let workItem = DispatchWorkItem { [weak self] in
            self?.requestSnapshotFromPhone()
        }
        restExpiryRequest = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(Int(delayMs)), execute: workItem)
    }

    /// The watch owns the rest-end alert locally once it has a `restUntilMs`.
    /// If the exact deadline was missed while the UI was dimmed or suspended, fire
    /// once immediately on wake / next snapshot rather than depending on a new push
    /// from the phone to tell us the timer already expired.
    func reconcileRestCompletionAlert() {
        // Another version's times aren't read: see WearProtocol.
        guard let snapshot, WearProtocol.updateNeeded(snapshot) == nil else {
            cancelRestCompletionAlert()
            return
        }

        if snapshot.state == .resting, snapshot.restUntilMs > 0 {
            scheduleRestCompletionAlert(for: snapshot.restUntilMs)
            return
        }

        // A timed or a paced set's end buzzes as a rest's does.
        if snapshot.state == .lifting, let end = setEndMs(snapshot) {
            scheduleRestCompletionAlert(for: end)
            return
        }

        // The rest already ended before this snapshot landed (the watch was asleep and
        // the phone has moved on to ready). Fire the alert once if it is still recent.
        if snapshot.restUntilMs > 0 {
            maybeCatchUpRestCompletionAlert(restUntilMs: snapshot.restUntilMs)
        }
        cancelRestCompletionAlert()
    }

    private func scheduleRestCompletionAlert(for restUntilMs: Int64) {
        guard restUntilMs > 0 else {
            cancelRestCompletionAlert()
            return
        }
        if restUntilMs == lastHapticForRestUntil {
            cancelRestCompletionAlert()
            return
        }

        let nowMs = phoneNowMs()
        if nowMs >= restUntilMs {
            maybeCatchUpRestCompletionAlert(restUntilMs: restUntilMs)
            cancelRestCompletionAlert()
            return
        }

        if restUntilMs == scheduledRestCompletionForRestUntil, restCompletionHaptic != nil {
            return
        }

        restCompletionHaptic?.cancel()
        let delayMs = max(0, restUntilMs - nowMs)
        scheduledRestCompletionForRestUntil = restUntilMs
        restCompletionHaptic = StrictTimer(afterMs: delayMs) { [weak self] in
            self?.fireRestCompletionAlert(restUntilMs: restUntilMs)
        }
    }

    private func maybeCatchUpRestCompletionAlert(restUntilMs: Int64) {
        guard restUntilMs > 0, restUntilMs != lastHapticForRestUntil else { return }
        let nowMs = phoneNowMs()
        guard nowMs >= restUntilMs else { return }
        guard nowMs - restUntilMs <= PhoneConnector.restCompletionCatchUpWindowMs else {
            return
        }
        fireRestCompletionAlert(restUntilMs: restUntilMs)
    }

    private func fireRestCompletionAlert(restUntilMs: Int64) {
        guard restUntilMs > 0, restUntilMs != lastHapticForRestUntil else { return }
        restCompletionHaptic?.cancel()
        restCompletionHaptic = nil
        scheduledRestCompletionForRestUntil = 0
        lastHapticForRestUntil = restUntilMs
        playRestCompletionHaptic()
    }

    private func cancelRestCompletionAlert() {
        restCompletionHaptic?.cancel()
        restCompletionHaptic = nil
        scheduledRestCompletionForRestUntil = 0
    }

    private func playRestCompletionHaptic() {
        let device = WKInterfaceDevice.current()
        for index in 0 ..< 5 {
            DispatchQueue.main.asyncAfter(deadline: .now() + (Double(index) * 0.3)) {
                device.play(.notification)
            }
        }
    }
}
