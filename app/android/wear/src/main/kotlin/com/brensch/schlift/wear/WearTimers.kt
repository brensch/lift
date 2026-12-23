package com.brensch.schlift.wear

import android.app.AlarmManager
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import kotlinx.coroutines.suspendCancellableCoroutine
import workout.v1.Wearable
import kotlin.coroutines.resume

// ── Text the watch assembles: timers from timestamps. It never formats a
// weight. ──

/** Elapsed since the workout started, at [nowMs] on the phone's clock. */
internal fun deriveElapsedText(
    snapshot: Wearable.WearWorkoutSnapshot,
    nowMs: Long,
): String {
    val startedAtMs = snapshot.workoutStartedAtMs
    if (startedAtMs <= 0L) return ""
    return formatElapsedDuration(((nowMs - startedAtMs).coerceAtLeast(0L) / 1000L).toInt())
}

/** The rest timer: [countingUp] once rest has ended (yapping). */
internal data class RestTimer(
    val text: String,
    val countingUp: Boolean,
)

/**
 * Counts up from the set's start while it is lifted; a timed set counts
 * down from its seconds instead, as on the phone. At [nowMs] on the
 * phone's clock.
 */
internal fun deriveLiftingTimer(
    snapshot: Wearable.WearWorkoutSnapshot,
    nowMs: Long,
): String {
    val startedAtMs = snapshot.liftingStartedAtMs
    if (startedAtMs <= 0L) return ""
    val target = snapshot.liftingTargetSeconds
    if (target > 0) {
        // Round up so the countdown reads 0:01 until it is truly over.
        val leftMs = (startedAtMs + target * 1000L - nowMs).coerceAtLeast(0L)
        return formatDuration(((leftMs + 999L) / 1000L).toInt())
    }
    return formatElapsedDuration(((nowMs - startedAtMs).coerceAtLeast(0L) / 1000L).toInt())
}

/**
 * Counts down to the end of rest, then up from it until the next start.
 * Before the first rest of a workout there is no timer. At [nowMs] on the
 * phone's clock, so the watch flips to yapping the moment rest ends.
 */
internal fun deriveRestTimer(
    snapshot: Wearable.WearWorkoutSnapshot,
    nowMs: Long,
): RestTimer {
    val restUntilMs = snapshot.restUntilMs
    if (restUntilMs <= 0L) return RestTimer(text = "", countingUp = false)
    val deltaMs = nowMs - restUntilMs
    return if (deltaMs < 0L) {
        // Round up so the countdown reads 0:01 until it is truly over.
        RestTimer(text = formatDuration(((-deltaMs + 999L) / 1000L).toInt()), countingUp = false)
    } else {
        RestTimer(text = formatElapsedDuration((deltaMs / 1000L).toInt()), countingUp = true)
    }
}

private fun formatDuration(totalSeconds: Int): String {
    val minutes = totalSeconds / 60
    val seconds = totalSeconds % 60
    return "%d:%02d".format(minutes, seconds)
}

private fun formatElapsedDuration(totalSeconds: Int): String {
    val hours = totalSeconds / 3600
    val minutes = (totalSeconds % 3600) / 60
    val seconds = totalSeconds % 60
    return if (hours > 0) {
        "%d:%02d:%02d".format(hours, minutes, seconds)
    } else {
        "%d:%02d".format(minutes, seconds)
    }
}

/**
 * How long, from [nowMs] on the phone's clock, until a timer on the dimmed
 * face shows another minute: the workout's, or the set's or the rest's. Null
 * with none running. The time of day is not one of them: the watch redraws
 * the dimmed face on its minute by itself.
 */
internal fun msToNextMinute(
    snapshot: Wearable.WearWorkoutSnapshot,
    nowMs: Long,
): Long? {
    val lifting = snapshot.liftingStartedAtMs
    val target = snapshot.liftingTargetSeconds
    val stage =
        when {
            lifting > 0L && target > 0 -> countdownTurn(lifting + target * 1000L - nowMs)
            lifting > 0L -> countUpTurn(nowMs - lifting)
            snapshot.restUntilMs > 0L -> countdownTurn(snapshot.restUntilMs - nowMs) ?: countUpTurn(nowMs - snapshot.restUntilMs)
            else -> null
        }
    val workout = if (snapshot.workoutStartedAtMs > 0L) countUpTurn(nowMs - snapshot.workoutStartedAtMs) else null
    return listOfNotNull(stage, workout).minOrNull()
}

private fun countUpTurn(elapsedMs: Long): Long = MINUTE_MS - Math.floorMod(elapsedMs, MINUTE_MS)

/**
 * A countdown rounds its seconds up, so 1:00 becomes 0:59 (a minute less)
 * with 59 s left, not 60; and its end is a turn too. Null once it is over.
 */
private fun countdownTurn(leftMs: Long): Long? =
    if (leftMs <= 0L) null else minOf(leftMs, Math.floorMod(leftMs - 59_000L - 1L, MINUTE_MS) + 1L)

/** How long until the time of day shows another minute. */
internal fun msToClockMinute(): Long = MINUTE_MS - Math.floorMod(System.currentTimeMillis(), MINUTE_MS)

/**
 * Waits [ms], waking the watch for it: a plain delay stops while the watch
 * sleeps. Then holds it awake a moment, for what follows to be drawn.
 */
internal suspend fun waitAwake(
    context: Context,
    ms: Long,
) {
    val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    suspendCancellableCoroutine { waiting ->
        val alarm =
            AlarmManager.OnAlarmListener {
                (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
                    .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "schlift:minute")
                    .acquire(DRAW_MS)
                waiting.resume(Unit)
            }
        waiting.invokeOnCancellation { alarms.cancel(alarm) }
        alarms.setExact(
            AlarmManager.ELAPSED_REALTIME_WAKEUP,
            SystemClock.elapsedRealtime() + ms,
            "schlift:minute",
            alarm,
            Handler(Looper.getMainLooper()),
        )
    }
}

private const val MINUTE_MS = 60_000L
private const val DRAW_MS = 500L
