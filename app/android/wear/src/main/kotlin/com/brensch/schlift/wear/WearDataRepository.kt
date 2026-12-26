package com.brensch.schlift.wear

import android.content.Context
import android.os.Build
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import workout.v1.Wearable

object WearDataRepository {
    private const val REST_COMPLETION_CATCH_UP_WINDOW_MS = 15_000L

    /** How far the phone's clock and this one may be apart. */
    private const val CLOCK_SLACK_MS = 60_000L

    private val _snapshot = MutableStateFlow<Wearable.WearWorkoutSnapshot?>(null)
    val snapshot: StateFlow<Wearable.WearWorkoutSnapshot?> = _snapshot.asStateFlow()

    @Volatile
    private var latestBpm: Float? = null
    private val _lit = MutableStateFlow(false)

    /** Whether the face is on screen and lit: someone may be looking. */
    val lit: StateFlow<Boolean> = _lit.asStateFlow()

    @Volatile
    private var scheduledRestCompletionForRestUntilMs: Long = 0L

    @Volatile
    private var lastHapticForRestUntilMs: Long = 0L

    @Volatile
    private var heardAtMs = 0L

    /** How long since the phone last sent a snapshot; long, before any. */
    fun sinceHeardMs(): Long = if (heardAtMs == 0L) Long.MAX_VALUE else SystemClock.elapsedRealtime() - heardAtMs

    private var cancelRestAlarm: (() -> Unit)? = null

    /** False if [snapshot] is older than the one held, and passed over. */
    @Synchronized
    fun updateSnapshot(
        context: Context,
        snapshot: Wearable.WearWorkoutSnapshot,
        live: Boolean = true,
    ): Boolean {
        heardAtMs = SystemClock.elapsedRealtime()
        val previous = _snapshot.value
        // Drop-stale guard: out-of-order sends from the phone (unawaited
        // publishSnapshot + last-writer-wins native cache) could clobber newer
        // state with an older snapshot, whichever workout it is of. Not if the one held
        // is from ahead of this watch's clock: the phone's was wrong and has been put
        // right, and it would shut out everything since.
        val incomingEmittedAt = snapshot.emittedAtMs
        if (previous != null &&
            incomingEmittedAt > 0L &&
            incomingEmittedAt < previous.emittedAtMs &&
            previous.emittedAtMs < System.currentTimeMillis() + CLOCK_SLACK_MS
        ) {
            return false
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
        // One that waited in the data layer says little of the phone's clock.
        if (live) PhoneClock.heard(if (snapshot.sentAtMs > 0L) snapshot.sentAtMs else incomingEmittedAt)
        _snapshot.value = snapshot
        followPace(context)
        reconcileRestCompletionAlert(context, snapshot)
        return true
    }

    /** The paced set in the held snapshot is buzzed from now on, or not: asked again as the app starts or stops being sure to run. */
    @Synchronized
    fun followPace(context: Context) = PaceCues.follow(context, _snapshot.value?.takeIf { WearProtocol.updateNeeded(it) == null })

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

        // A timed or a paced set's end buzzes as a rest's does.
        val setEnd = setEndMs(snapshot)
        if (setEnd > 0L) {
            scheduleRestCompletionAlert(context.applicationContext, setEnd)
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

        // Booked anew each time: the phone's clock is better known with each snapshot.
        cancelRestCompletionAlert()
        scheduledRestCompletionForRestUntilMs = restUntilMs
        // An alarm, not a wait in the app: with the face dimmed the watch
        // sleeps, and a wait stops with it.
        cancelRestAlarm = wakeIn(context, restUntilMs - nowMs, "schlift:rest") { onRestAlarm(context, restUntilMs) }
    }

    /** Snapshots come on another thread: the rest may have been changed as its alarm went off. */
    @Synchronized
    private fun onRestAlarm(
        context: Context,
        restUntilMs: Long,
    ) {
        if (scheduledRestCompletionForRestUntilMs == restUntilMs) fireRestCompletionAlert(context, restUntilMs)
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
        cancelRestCompletionAlert()
        lastHapticForRestUntilMs = restUntilMs
        playRestFinishedHaptic(context)
    }

    private fun cancelRestCompletionAlert() {
        cancelRestAlarm?.invoke()
        cancelRestAlarm = null
        scheduledRestCompletionForRestUntilMs = 0L
    }

    private fun playRestFinishedHaptic(context: Context) {
        val vibrator = vibratorOf(context) ?: return
        val pattern = longArrayOf(0L, 120L, 180L, 120L, 180L, 120L, 180L, 120L, 180L, 120L)
        val effect = VibrationEffect.createWaveform(pattern, -1)
        vibrator.vibrate(effect)
    }

    fun setLit(
        context: Context,
        lit: Boolean,
    ) {
        _lit.value = lit
        followPace(context)
    }

    fun updateLatestBpm(bpm: Float?) {
        latestBpm = bpm
        bpmAtMs = SystemClock.elapsedRealtime()
    }

    @Volatile
    private var bpmAtMs = 0L

    /** The latest reading, unless it is old: off the wrist there are no more, and the last isn't the heart's. */
    fun bpmNow(): Float? = latestBpm?.takeIf { SystemClock.elapsedRealtime() - bpmAtMs < BPM_LASTS_MS }

    // Dimmed, readings come in bursts, well apart.
    private const val BPM_LASTS_MS = 120_000L

    private val _notSent = MutableStateFlow<String?>(null)

    /** The latest tap that couldn't be sent, by its intent's id: no answer to it will come. */
    val notSent: StateFlow<String?> = _notSent.asStateFlow()

    fun tapNotSent(intentId: String) {
        _notSent.value = intentId
    }
}

/** The watch's vibrator; null without one. */
internal fun vibratorOf(context: Context): Vibrator? {
    val vibrator =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    return vibrator?.takeIf { it.hasVibrator() }
}
