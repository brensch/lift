package com.brensch.schlift.wear

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import workout.v1.Wearable

object WearDataRepository {
    private const val REST_COMPLETION_CATCH_UP_WINDOW_MS = 15_000L

    private val _snapshot = MutableStateFlow<Wearable.WearWorkoutSnapshot?>(null)
    val snapshot: StateFlow<Wearable.WearWorkoutSnapshot?> = _snapshot.asStateFlow()
    private val _latestBpm = MutableStateFlow<Float?>(null)
    val latestBpm: StateFlow<Float?> = _latestBpm.asStateFlow()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    @Volatile
    private var scheduledRestCompletionForRestUntilMs: Long = 0L

    @Volatile
    private var lastHapticForRestUntilMs: Long = 0L
    private var restCompletionJob: kotlinx.coroutines.Job? = null

    fun updateSnapshot(
        context: Context,
        snapshot: Wearable.WearWorkoutSnapshot,
    ) {
        val previous = _snapshot.value
        // Drop-stale guard: out-of-order sends from the phone (unawaited
        // publishSnapshot + last-writer-wins native cache) could clobber newer
        // state with an older snapshot. `emittedAtMs` is monotonic per workout.
        val incomingEmittedAt = snapshot.emittedAtMs
        if (previous != null &&
            previous.workoutId == snapshot.workoutId &&
            incomingEmittedAt > 0L &&
            incomingEmittedAt < previous.emittedAtMs
        ) {
            return
        }
        if (previous == null ||
            previous.workoutId != snapshot.workoutId ||
            previous.state != snapshot.state ||
            previous.actionsList.size != snapshot.actionsList.size ||
            previous.youCard.stateLabel != snapshot.youCard.stateLabel
        ) {
            Log.d(
                "SchliftWear",
                "Snapshot update workoutId=${snapshot.workoutId} state=${snapshot.state} " +
                    "actions=${snapshot.actionsList.size} stateLabel=${snapshot.youCard.stateLabel}",
            )
        }
        // One held since long before (the data layer's, read at start) is
        // passed over: see PhoneClock.
        PhoneClock.heard(if (snapshot.sentAtMs > 0L) snapshot.sentAtMs else incomingEmittedAt)
        _snapshot.value = snapshot
        reconcileRestCompletionAlert(context, snapshot)
    }

    private fun reconcileRestCompletionAlert(
        context: Context,
        snapshot: Wearable.WearWorkoutSnapshot,
    ) {
        // Another version's times aren't read: see WearProtocol.
        if (WearProtocol.updateNeeded(snapshot) != null) {
            cancelRestCompletionAlert()
            return
        }
        if (snapshot.state == workout.v1.WorkoutOuterClass.WorkoutState.WORKOUT_STATE_RESTING &&
            snapshot.restUntilMs > 0L
        ) {
            scheduleRestCompletionAlert(context.applicationContext, snapshot.restUntilMs)
            return
        }

        // Not resting any more: if the rest that just ended was missed (watch asleep,
        // snapshot delayed), fire the haptic late within the catch-up window.
        if (snapshot.restUntilMs > 0L) {
            maybeCatchUpRestCompletionAlert(
                context = context.applicationContext,
                restUntilMs = snapshot.restUntilMs,
            )
        }
        cancelRestCompletionAlert()
    }

    private fun scheduleRestCompletionAlert(
        context: Context,
        restUntilMs: Long,
    ) {
        if (restUntilMs <= 0L) {
            cancelRestCompletionAlert()
            return
        }
        if (restUntilMs == lastHapticForRestUntilMs) {
            cancelRestCompletionAlert()
            return
        }

        val nowMs = PhoneClock.nowMs()
        if (nowMs >= restUntilMs) {
            maybeCatchUpRestCompletionAlert(context, restUntilMs)
            cancelRestCompletionAlert()
            return
        }

        if (restUntilMs == scheduledRestCompletionForRestUntilMs && restCompletionJob?.isActive == true) {
            return
        }

        restCompletionJob?.cancel()
        scheduledRestCompletionForRestUntilMs = restUntilMs
        restCompletionJob =
            scope.launch {
                val delayMs = (restUntilMs - PhoneClock.nowMs()).coerceAtLeast(0L)
                if (delayMs > 0L) {
                    delay(delayMs)
                }
                fireRestCompletionAlert(context, restUntilMs)
            }
    }

    private fun maybeCatchUpRestCompletionAlert(
        context: Context,
        restUntilMs: Long,
    ) {
        if (restUntilMs <= 0L || restUntilMs == lastHapticForRestUntilMs) return
        val nowMs = PhoneClock.nowMs()
        if (nowMs < restUntilMs) return
        if (nowMs - restUntilMs > REST_COMPLETION_CATCH_UP_WINDOW_MS) return
        fireRestCompletionAlert(context, restUntilMs)
    }

    private fun fireRestCompletionAlert(
        context: Context,
        restUntilMs: Long,
    ) {
        if (restUntilMs <= 0L || restUntilMs == lastHapticForRestUntilMs) return
        restCompletionJob?.cancel()
        restCompletionJob = null
        scheduledRestCompletionForRestUntilMs = 0L
        lastHapticForRestUntilMs = restUntilMs
        playRestFinishedHaptic(context)
    }

    private fun cancelRestCompletionAlert() {
        restCompletionJob?.cancel()
        restCompletionJob = null
        scheduledRestCompletionForRestUntilMs = 0L
    }

    private fun playRestFinishedHaptic(context: Context) {
        val vibrator =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = context.getSystemService(VibratorManager::class.java)
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        if (vibrator?.hasVibrator() != true) return

        val pattern = longArrayOf(0L, 120L, 180L, 120L, 180L, 120L, 180L, 120L, 180L, 120L)
        val effect = VibrationEffect.createWaveform(pattern, -1)
        vibrator.vibrate(effect)
    }

    fun updateLatestBpm(bpm: Float?) {
        _latestBpm.value = bpm
    }
}
