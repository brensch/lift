package com.brensch.schlift.wear

import android.app.AlarmManager
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import kotlinx.coroutines.suspendCancellableCoroutine
import workout.v1.Wearable
import workout.v1.Wearable.WearCircleState
import workout.v1.WorkoutOuterClass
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
 * The seconds got of a timed set being lifted, as its circle counts them:
 * up to its target as the clock counts down, and past it when it is as long
 * as they can. Null for any other set. At [nowMs] on the phone's clock.
 */
internal fun timedSetGot(
    snapshot: Wearable.WearWorkoutSnapshot,
    nowMs: Long,
): Int? {
    val target = snapshot.liftingTargetSeconds
    if (snapshot.liftingStartedAtMs <= 0L || target <= 0) return null
    val got = ((nowMs - snapshot.liftingStartedAtMs) / 1000L).coerceAtLeast(0L).toInt()
    val open = snapshot.circlesList.any { it.state == WearCircleState.WEAR_CIRCLE_STATE_LIFTING && it.countsUp }
    return got.coerceAtMost(if (open) 3600 else target)
}

/** Whether a tap at [atMs] is the second of a double tap on a timed set's Start: with not a second got, it does nothing. */
internal fun tappedTooSoon(
    snapshot: Wearable.WearWorkoutSnapshot,
    atMs: Long,
): Boolean = timedSetGot(snapshot, atMs) == 0 && atMs >= snapshot.liftingStartedAtMs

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
 * A timer on the dimmed face, which is redrawn once a minute: its minutes,
 * the seconds dashes (27:--), and under a minute only that (<1).
 */
internal fun dimmedTimer(timer: String): String = if (timer.startsWith("0:")) "<1" else timer.replaceAfterLast(':', "--")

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
    // The end screen has no timers.
    if (snapshot.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE) return null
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
) = suspendCancellableCoroutine { waiting ->
    val cancel =
        wakeIn(context, ms, "schlift:minute") {
            wakeLock(context, "schlift:minute").acquire(DRAW_MS)
            waiting.resume(Unit)
        }
    waiting.invokeOnCancellation { cancel() }
}

/**
 * Runs [then] on the main thread in [ms], waking the watch for it; what it
 * returns calls that off. An alarm, but for a moment so near that Android
 * would put the alarm off (it sets none sooner than 5 s): the watch is kept
 * awake until then.
 */
internal fun wakeIn(
    context: Context,
    ms: Long,
    tag: String,
    then: () -> Unit,
): () -> Unit {
    val handler = Handler(Looper.getMainLooper())
    if (ms < SOONEST_ALARM_MS) {
        val lock = wakeLock(context, tag)
        lock.acquire(ms.coerceAtLeast(0L) + DRAW_MS)
        val run = Runnable(then)
        handler.postDelayed(run, ms)
        return {
            handler.removeCallbacks(run)
            if (lock.isHeld) lock.release()
        }
    }
    val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    val alarm = AlarmManager.OnAlarmListener(then)
    val atMs = SystemClock.elapsedRealtime() + ms
    // On Wear OS 4 the person can turn exact alarms off for an app.
    val exact =
        Build.VERSION.SDK_INT !in Build.VERSION_CODES.S..Build.VERSION_CODES.TIRAMISU || alarms.canScheduleExactAlarms()
    if (exact) {
        alarms.setExact(AlarmManager.ELAPSED_REALTIME_WAKEUP, atMs, tag, alarm, handler)
    } else {
        alarms.set(AlarmManager.ELAPSED_REALTIME_WAKEUP, atMs, tag, alarm, handler)
    }
    return { alarms.cancel(alarm) }
}

private fun wakeLock(
    context: Context,
    tag: String,
): PowerManager.WakeLock =
    (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
        .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, tag)

private const val SOONEST_ALARM_MS = 5_000L
private const val MINUTE_MS = 60_000L
private const val DRAW_MS = 500L
