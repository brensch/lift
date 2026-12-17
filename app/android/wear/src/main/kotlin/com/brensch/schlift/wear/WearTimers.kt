package com.brensch.schlift.wear

import workout.v1.Wearable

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
 * Rest on the dimmed face, in whole minutes: it is redrawn about once a
 * minute, so seconds would be wrong most of the time. [until] is when rest
 * ends, which stays right however late the redraw comes.
 */
internal data class AmbientRest(
    val minutes: String,
    val until: String,
)

internal fun ambientRest(snapshot: Wearable.WearWorkoutSnapshot): AmbientRest? {
    val restUntilMs = snapshot.restUntilMs
    if (restUntilMs <= 0L) return null
    val words = snapshot.ambientCopy
    val nowMs = PhoneClock.nowMs()
    val leftMs = restUntilMs - nowMs
    val minutes =
        when {
            leftMs > MINUTE_MS -> words.minLeft.replace("{n}", "${(leftMs + MINUTE_MS - 1) / MINUTE_MS}")
            leftMs > 0L -> words.underAMin
            else -> words.minOver.replace("{n}", "${maxOf(1L, (-leftMs + MINUTE_MS - 1) / MINUTE_MS)}")
        }
    // restUntilMs is the phone's clock; the end as this watch's clock reads it.
    val endsAt = PhoneClock.toWatch(restUntilMs)
    val time =
        java.text
            .SimpleDateFormat("H:mm", java.util.Locale.getDefault())
            .format(java.util.Date(endsAt))
    // Once rest is over its end is past: no "till".
    val until = if (leftMs > 0L) words.restUntil.replace("{time}", time) else ""
    return AmbientRest(minutes = minutes, until = until)
}

/**
 * How long the dimmed face waits before redrawing: to the next whole minute
 * of rest (so the count turns over on time) or of the clock, whichever is
 * first.
 */
internal fun ambientDelayMs(snapshot: Wearable.WearWorkoutSnapshot?): Long {
    val restUntilMs = snapshot?.restUntilMs ?: 0L
    val nowMs = PhoneClock.nowMs()
    // The clock on the face turns over on the minute too: whichever is first.
    val clock = MINUTE_MS - Math.floorMod(System.currentTimeMillis(), MINUTE_MS)
    val phase =
        if (restUntilMs > 0L) {
            minOf(Math.floorMod(restUntilMs - nowMs, MINUTE_MS), clock)
        } else {
            clock
        }
    // A moment past the turn, so the count has already changed.
    return phase + AMBIENT_SLACK_MS
}

private const val MINUTE_MS = 60_000L
private const val AMBIENT_SLACK_MS = 300L
