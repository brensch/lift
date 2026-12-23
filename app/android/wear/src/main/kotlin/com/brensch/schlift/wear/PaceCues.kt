package com.brensch.schlift.wear

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.os.VibrationEffect
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import workout.v1.Wearable
import java.util.UUID

/**
 * The buzzes of a set done at a pace: the count-in, go, and each rep, with the
 * face lit or dimmed. The last rep asked for buzzes as a rest's end does
 * (WearDataRepository). The phone is told this watch buzzes the set, and told
 * again while it does, so only one of them does. Only while this app is sure
 * to run: with its workout service, or on screen. The watch is held awake from tick to tick, and let sleep
 * once the set is done or gone; the workout's foreground service keeps the app
 * running meanwhile.
 */
internal object PaceCues {
    private val handler = Handler(Looper.getMainLooper())
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** The set and its pace being cued. */
    private var cueing: Pair<String, Pace>? = null
    private var toldAtMs = 0L
    private var lock: PowerManager.WakeLock? = null

    /** The phone's latest picture: cue the paced set in it, or nothing. */
    @Synchronized
    fun follow(
        context: Context,
        snapshot: Wearable.WearWorkoutSnapshot?,
    ) {
        val setId =
            snapshot
                ?.circlesList
                ?.firstOrNull { it.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING }
                ?.setId
        val pace = snapshot?.let(Pace::of)
        val runs = WorkoutForegroundService.isRunning() || WearDataRepository.lit.value
        val next = if (setId == null || pace == null || !runs) null else setId to pace
        if (next == cueing) return
        stop()
        val vibrator = vibratorOf(context) ?: return
        if (next == null || snapshot == null) return
        cueing = next
        toldAtMs = 0L
        // From Start to past the first rep; then again at each tick.
        val lock = wakeLock(context, "schlift:pace").apply { setReferenceCounted(false) }
        this.lock = lock
        lock.acquire(next.second.leadMs + next.second.repMs + SPARE_MS)
        schedule(next.second, lock) { at ->
            if (at != null) vibrator.vibrate(if (at == next.second.goMs) GO else TICK)
            tellPhone(context.applicationContext, snapshot.workoutId, next)
        }
    }

    private fun stop() {
        handler.removeCallbacksAndMessages(null)
        lock?.let { if (it.isHeld) it.release() }
        lock = null
        cueing = null
    }

    /** Waits for the next moment. [cue] is run at each, and now: null for one with no buzz. */
    private fun schedule(
        pace: Pace,
        lock: PowerManager.WakeLock,
        cue: (at: Long?) -> Unit,
    ) {
        val now = PhoneClock.nowMs()
        val at = pace.nextMs(now)
        if (at == null) {
            // Every rep has been cued.
            if (lock.isHeld) lock.release()
            return
        }
        if (toldAtMs == 0L) cue(null)
        lock.acquire(at - now + SPARE_MS)
        handler.postDelayed({ tick(pace, at, lock, cue) }, at - now)
    }

    @Synchronized
    private fun tick(
        pace: Pace,
        at: Long,
        lock: PowerManager.WakeLock,
        cue: (at: Long?) -> Unit,
    ) {
        // Changed as this one came due.
        if (cueing?.second != pace) return
        val late = PhoneClock.nowMs() - at
        // One that missed its moment is skipped: the next is right.
        cue(at.takeIf { late in 0L..LATE_MS && pace.cues(at) })
        schedule(pace, lock, cue)
    }

    private fun tellPhone(
        context: Context,
        workoutId: String,
        set: Pair<String, Pace>,
    ) {
        val now = SystemClock.elapsedRealtime()
        if (toldAtMs != 0L && now - toldAtMs < TELL_MS) return
        toldAtMs = now
        val intent =
            Wearable.WearIntent
                .newBuilder()
                .setIntentId(UUID.randomUUID().toString())
                .setCueing(
                    Wearable.CueingIntent
                        .newBuilder()
                        .setWorkoutId(workoutId)
                        .setSetId(set.first)
                        .setStartedAtMs(set.second.startMs),
                ).build()
        scope.launch {
            runCatching {
                WearTransport.sendToPhone(context, WearTransport.WEAR_TO_PHONE_INTENT_PATH, intent.toByteArray())
            }.onFailure { Log.d("SchliftWear", "Cueing not delivered", it) }
        }
    }

    /** How often the phone is told: it takes a watch not heard for 25 s as gone. */
    private const val TELL_MS = 10_000L
    private const val SPARE_MS = 2_000L
    private const val LATE_MS = 200L
    private val TICK = VibrationEffect.createOneShot(45L, VibrationEffect.DEFAULT_AMPLITUDE)
    private val GO = VibrationEffect.createOneShot(160L, VibrationEffect.DEFAULT_AMPLITUDE)
}
