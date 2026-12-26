package com.brensch.schlift.wear

import kotlin.math.abs

/**
 * The phone's clock, as this watch estimates it. Every time the watch shows
 * or sends is on it: the snapshot's times are the phone's, and so are the
 * taps and heart-rate readings sent back.
 *
 * Each snapshot says when the phone sent it (`emitted_at_ms`); arriving here
 * later by its delivery, `emitted − received` is the phone's lead over this
 * clock less that delivery. So the largest of the recent samples is the
 * estimate: never ahead of the phone's clock, behind it by the quickest
 * delivery lately. Samples older than [WINDOW_MS] are let go, so a watch
 * clock that is set or drifts is followed.
 *
 * Only a message sent just now counts, never a snapshot the data layer kept.
 * One that still came long after it was sent, more than [STALE_MS] later than
 * the estimate allows, is passed over; once the samples it is measured
 * against have aged out (the phone's clock put back), it is taken.
 */
object PhoneClock {
    private const val WINDOW_MS = 10 * 60_000L
    private const val MAX_SAMPLES = 32
    private const val STALE_MS = 5_000L

    /** (when it arrived, watch ms; emitted − arrived). */
    private val samples = ArrayDeque<Pair<Long, Long>>()

    @Volatile
    private var offsetMs: Long = 0L

    /** A snapshot sent at [emittedAtMs] on the phone's clock arrived now. */
    @Synchronized
    fun heard(emittedAtMs: Long) {
        if (emittedAtMs <= 0L) return
        val arrived = System.currentTimeMillis()
        val sample = emittedAtMs - arrived
        samples.removeAll { abs(arrived - it.first) > WINDOW_MS }
        if (samples.isNotEmpty() && sample < offsetMs - STALE_MS) return
        samples.addLast(arrived to sample)
        while (samples.size > MAX_SAMPLES) samples.removeFirst()
        offsetMs = samples.maxOf { it.second }
    }

    /** Now, on the phone's clock (unix ms). */
    fun nowMs(): Long = System.currentTimeMillis() + offsetMs

    /**
     * The turn of a readout counted from [originMs] nearest to now: a second
     * readout shown from it, whatever it is counted from, goes up by one
     * each time, however late the redraw is.
     */
    fun turnMs(originMs: Long): Long = originMs + Math.floorDiv(nowMs() - originMs + 500L, 1000L) * 1000L

    /** A moment on the phone's clock, on this watch's. */
    fun toWatch(phoneMs: Long): Long = phoneMs - offsetMs

    /**
     * How long until a readout counted from [originMs] shows its next whole
     * second: a timer started mid-second turns over a whole second after its
     * start, not on the clock's second. A countdown to a moment turns over on
     * that moment's seconds, so it is counted from it too.
     */
    fun msToNextSecond(originMs: Long): Long = 1000L - Math.floorMod(nowMs() - originMs, 1000L)
}
