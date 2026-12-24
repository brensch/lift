package com.brensch.schlift.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import workout.v1.Wearable.WearWorkoutSnapshot

/** The same numbers as the phone's `pace_test.dart`: change one, change both. */
class PaceTest {
    private val start = 1_700_000_000_000L

    private fun lifting(open: Boolean = false) =
        WearWorkoutSnapshot
            .newBuilder()
            .setLiftingStartedAtMs(start)
            .setLiftingRepMs(4000)
            .setLiftingLeadMs(3000)
            .setLiftingTargetReps(5)
            .setLiftingOpenEnded(open)
            .build()

    @Test
    fun `reps come due from the start`() {
        val pace = Pace.of(lifting())!!
        listOf(0 to 0, 2999 to 0, 3000 to 0, 6999 to 0, 7000 to 1, 9000 to 1, 19000 to 4, 21000 to 4, 23000 to 5, 60000 to 5)
            .forEach { (ms, reps) -> assertEquals("$ms", reps, pace.repsDue(start + ms)) }
        assertEquals(start + 23_000, setEndMs(lifting()))
    }

    @Test
    fun `each moment is the next one due`() {
        val pace = Pace.of(lifting())!!
        val moments = generateSequence(start) { pace.nextMs(it) }.map { it - start }.toList()
        assertEquals(listOf(0L, 1000, 2000, 3000, 7000, 11000, 15000, 19000, 23000), moments)
        assertEquals(start + 11_000, pace.nextMs(start + 7350))
        assertEquals(start + 31_000, Pace.of(lifting(open = true))!!.nextMs(start + 27_000))
        assertNull(Pace.of(lifting(open = true))!!.nextMs(start + 600_000))
    }

    @Test
    fun `the circle fills through each rep`() {
        val pace = Pace.of(lifting())!!
        listOf(
            0 to 0f,
            2999 to 0f,
            3000 to 0.25f,
            3999 to 0.25f,
            4000 to 0.5f,
            6000 to 1f,
            7000 to 0.25f,
            21_999 to 0.75f,
            22_000 to 1f,
            23_000 to 1f,
            60_000 to 1f,
        ).forEach { (ms, fill) -> assertEquals("$ms", fill, pace.fill(start + ms), 0f) }
        // As many as they can: on past the ones asked for.
        assertEquals(0.75f, Pace.of(lifting(open = true))!!.fill(start + 25_000), 0f)
        // A rep of a part of a second: on the clock's seconds, and at each rep.
        val part = Pace.of(lifting().toBuilder().setLiftingRepMs(2500).build())!!
        assertEquals(
            listOf(0.4f, 0.8f, 1f, 0.2f, 0.6f, 1f),
            listOf(3000, 4000, 5000, 5500, 6000, 7000).map { part.fill(start + it) },
        )
    }

    @Test
    fun `buzzes, not at Start, nor over the end's`() {
        fun buzzes(pace: Pace) = generateSequence(pace.nextMs(start - 1)) { pace.nextMs(it) }.filter(pace::cues).map { it - start }

        assertEquals(listOf(1000L, 2000, 3000, 7000, 11000, 15000, 19000), buzzes(Pace.of(lifting())!!).toList())
        // 5 reps at 1 s: done at 8 s, and the end's buzz goes on to 9.5 s.
        val quick = Pace.of(lifting(open = true).toBuilder().setLiftingRepMs(1000).build())!!
        assertEquals(listOf(1000L, 2000, 3000, 4000, 5000, 6000, 7000, 10000, 11000), buzzes(quick).take(9).toList())
    }

    @Test
    fun `the circle counts in, then the reps`() {
        val s = lifting()
        assertEquals(listOf("3", "2", "1", "0", "1", "5"), listOf(0, 1500, 2999, 3000, 7000, 90_000).map { countText(s, start + it) })
        // This watch's clock behind the start: nothing to show yet.
        assertNull(countText(s, start - 40))
        assertEquals("0:23", deriveLiftingTimer(s, start))
    }

    @Test
    fun `a double tap on Start does nothing`() {
        assertTrue(tappedTooSoon(lifting(), start + 999))
        assertFalse(tappedTooSoon(lifting(), start + 1000))
        assertFalse(tappedTooSoon(lifting(), start - 40))
    }
}
