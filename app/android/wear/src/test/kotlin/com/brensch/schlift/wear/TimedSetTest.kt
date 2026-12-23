package com.brensch.schlift.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import workout.v1.Wearable.WearAfterTap
import workout.v1.Wearable.WearCircleState
import workout.v1.Wearable.WearSetCircle
import workout.v1.Wearable.WearWorkoutSnapshot
import workout.v1.WorkoutOuterClass.WorkoutState

/** A timed set's seconds, as the phone counts them (repsGot in session_state.dart). */
class TimedSetTest {
    private val start = 10_000_000L

    private fun lifting(
        target: Int,
        open: Boolean = false,
    ) = WearWorkoutSnapshot
        .newBuilder()
        .setLiftingStartedAtMs(start)
        .setLiftingTargetSeconds(target)
        .addCircles(
            WearSetCircle
                .newBuilder()
                .setSetId("a")
                .setState(WearCircleState.WEAR_CIRCLE_STATE_LIFTING)
                .setCountsUp(open),
        ).setAfterTap(
            WearAfterTap
                .newBuilder()
                .setSetId("a")
                .setState(WorkoutState.WORKOUT_STATE_RESTING)
                .setCircleState(WearCircleState.WEAR_CIRCLE_STATE_FULL)
                .setCircleText("30s"),
        ).build()

    private fun done(
        s: WearWorkoutSnapshot,
        ms: Long,
    ) = s.afterTap("a", start + ms)!!.getCircles(0).let { it.state to it.text }

    @Test
    fun `counts up and stops at its target`() {
        val s = lifting(30)
        assertEquals(12, timedSetGot(s, start + 12_400))
        assertEquals(30, timedSetGot(s, start + 95_000))
        assertEquals(WearCircleState.WEAR_CIRCLE_STATE_SHORT to "12s", done(s, 12_400))
        assertEquals(WearCircleState.WEAR_CIRCLE_STATE_FULL to "30s", done(s, 95_000))
    }

    @Test
    fun `as long as they can counts past it`() {
        val s = lifting(30, open = true)
        assertEquals(50, timedSetGot(s, start + 50_900))
        assertEquals(WearCircleState.WEAR_CIRCLE_STATE_FULL to "50s", done(s, 50_900))
    }

    @Test
    fun `a double tap on Start does nothing`() {
        assertTrue(tappedTooSoon(lifting(30), start + 300))
        assertFalse(tappedTooSoon(lifting(30), start + 1_000))
        assertFalse(tappedTooSoon(lifting(0), start + 300))
        // The watch's idea of the phone's clock behind it: the phone decides.
        assertFalse(tappedTooSoon(lifting(30), start - 5_000))
        assertNull(timedSetGot(lifting(0), start + 300))
    }
}
