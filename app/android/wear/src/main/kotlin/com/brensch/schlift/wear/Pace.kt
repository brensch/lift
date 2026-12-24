package com.brensch.schlift.wear

import workout.v1.Wearable.WearWorkoutSnapshot

/**
 * A paced set being lifted: a count-in from Start, then a rep every so often.
 * Every moment is worked out from the start, never from the tick before, so a
 * late one is late alone. The phone does the same sums (`pace.dart`), tested
 * on the same numbers.
 */
internal data class Pace(
    val startMs: Long,
    val leadMs: Long,
    val repMs: Long,
    val target: Int,
    val openEnded: Boolean,
) {
    /** When the first rep starts. */
    val goMs = startMs + leadMs

    /** When the last rep asked for is due done. */
    val endMs = goMs + target * repMs

    /** The whole seconds of the count-in left at [nowMs]: 3, 2, 1, then 0. */
    fun countIn(nowMs: Long): Int = if (nowMs >= goMs) 0 else ((goMs - nowMs + 999L) / 1000L).toInt()

    /** The reps due by [nowMs]; at the target it stays, unless they are to do as many as they can. */
    fun repsDue(nowMs: Long): Int {
        if (nowMs < goMs) return 0
        val reps = ((nowMs - goMs) / repMs).toInt()
        return if (openEnded) reps else reps.coerceAtMost(target)
    }

    /**
     * How full the circle is at [nowMs], 0 to 1, by the rep being done: a step
     * each second of the set's clock, full in the rep's last. Empty through the
     * count-in, full once every rep is cued.
     */
    fun fill(nowMs: Long): Float {
        if (nowMs < goMs) return 0f
        if (nowMs >= lastMs) return 1f
        val into = nowMs - goMs
        val secondEnds = (into / 1000L + 1L) * 1000L
        return ((secondEnds - into / repMs * repMs) / repMs.toFloat()).coerceAtMost(1f)
    }

    /** When it stops being cued. */
    private val lastMs get() = if (openEnded) startMs + OPEN_ENDED_MS else endMs

    /**
     * The next moment after [nowMs] that it shows or cues something: a second of
     * the count-in, the first rep's start, or a rep done. Null once there are
     * no more.
     */
    fun nextMs(nowMs: Long): Long? {
        if (nowMs < startMs) return startMs
        if (nowMs < goMs) return goMs - (goMs - nowMs - 1L) / 1000L * 1000L
        val next = goMs + ((nowMs - goMs) / repMs + 1L) * repMs
        return next.takeIf { it <= lastMs }
    }

    /**
     * Whether a buzz is due at [atMs], one of [nextMs]'s moments. Not at the
     * tap on Start, and not at the last rep asked for, which buzzes as a
     * rest's end does; nor, going on past it, until that has played out.
     */
    fun cues(atMs: Long): Boolean = atMs > startMs && (atMs < endMs || (openEnded && atMs >= endMs + END_CUE_MS))

    companion object {
        /** As long as the buzz for the last rep asked for goes on. */
        private const val END_CUE_MS = 1_500L

        /** How long a paced set with no end goes on being cued. */
        private const val OPEN_ENDED_MS = 10 * 60_000L

        /** The pace of the set being lifted; null for one with none. */
        fun of(snapshot: WearWorkoutSnapshot): Pace? =
            if (snapshot.liftingStartedAtMs <= 0L || snapshot.liftingRepMs <= 0) {
                null
            } else {
                Pace(
                    startMs = snapshot.liftingStartedAtMs,
                    leadMs = snapshot.liftingLeadMs.toLong(),
                    repMs = snapshot.liftingRepMs.toLong(),
                    target = snapshot.liftingTargetReps,
                    openEnded = snapshot.liftingOpenEnded,
                )
            }
    }
}

/** When the set being lifted is due done, of a timed or a paced one; 0 for any other. On the phone's clock. */
internal fun setEndMs(snapshot: WearWorkoutSnapshot): Long =
    when {
        snapshot.liftingStartedAtMs <= 0L -> 0L
        snapshot.liftingTargetSeconds > 0 -> snapshot.liftingStartedAtMs + snapshot.liftingTargetSeconds * 1000L
        else -> Pace.of(snapshot)?.endMs ?: 0L
    }

/**
 * What the circle of the set being lifted counts at [nowMs]: the seconds got
 * of a timed one, or the count-in and then the reps due of a paced one. Null
 * for any other, and with this watch's clock behind the start.
 */
internal fun countText(
    snapshot: WearWorkoutSnapshot,
    nowMs: Long,
): String? {
    timedSetGot(snapshot, nowMs)?.let { return "${it}s" }
    val pace = Pace.of(snapshot)?.takeIf { nowMs >= it.startMs } ?: return null
    val countIn = pace.countIn(nowMs)
    return if (countIn > 0) "$countIn" else "${pace.repsDue(nowMs)}"
}
