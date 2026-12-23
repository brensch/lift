package com.brensch.schlift.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Test
import workout.v1.Wearable.WearWorkoutSnapshot

/** The dimmed face shows only minutes, so it is redrawn just as one changes. */
class DimmedMinutesTest {
    private val start = 10_000_000L

    private fun snapshot(
        lifting: Long = 0L,
        target: Int = 0,
        restUntil: Long = 0L,
        workout: Long = 0L,
    ) = WearWorkoutSnapshot
        .newBuilder()
        .setLiftingStartedAtMs(lifting)
        .setLiftingTargetSeconds(target)
        .setRestUntilMs(restUntil)
        .setWorkoutStartedAtMs(workout)
        .build()

    private fun minute(timer: String) = timer.substringBeforeLast(':')

    private fun turnsOnTime(
        s: WearWorkoutSnapshot,
        shown: (Long) -> String,
    ) {
        for (now in start..start + 200_000L step 777L) {
            val turn = msToNextMinute(s, now)!!
            assertEquals("just before the turn, from $now", minute(shown(now)), minute(shown(now + turn - 1)))
            // The end of a rest turns 0:01 to 0:00, the same minute.
            if (now + turn != s.restUntilMs) {
                assertNotEquals("at the turn, from $now", minute(shown(now)), minute(shown(now + turn)))
            }
        }
    }

    @Test
    fun `a set's timer`() = snapshot(lifting = start - 5_300L).let { s -> turnsOnTime(s) { deriveLiftingTimer(s, it) } }

    @Test
    fun `a rest's timer, down to its end and up from it`() =
        snapshot(restUntil = start + 101_250L).let { s -> turnsOnTime(s) { deriveRestTimer(s, it).text } }

    @Test
    fun `the workout's length`() = snapshot(workout = start - 1_621_500L).let { s -> turnsOnTime(s) { deriveElapsedText(s, it) } }

    @Test
    fun `whichever comes first`() {
        val s = snapshot(lifting = start - 10_000L, workout = start - 40_000L)
        assertEquals(20_000L, msToNextMinute(s, start))
    }

    @Test
    fun `nothing running`() = assertNull(msToNextMinute(snapshot(), start))
}
