package com.brensch.schlift.wear

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import workout.v1.Wearable.WearAfterTap
import workout.v1.Wearable.WearCircleState
import workout.v1.Wearable.WearSetCircle
import workout.v1.Wearable.WearWorkoutSnapshot
import workout.v1.WorkoutOuterClass.WorkoutState

/** What the face draws between a tap and the phone's answer, and after a set. */
class FaceTapsTest {
    private val pending = WearCircleState.WEAR_CIRCLE_STATE_PENDING
    private val next = WearCircleState.WEAR_CIRCLE_STATE_NEXT
    private val lifting = WearCircleState.WEAR_CIRCLE_STATE_LIFTING
    private val full = WearCircleState.WEAR_CIRCLE_STATE_FULL
    private var sentAtMs = 1_000L

    private fun picture(
        state: WorkoutState,
        a: WearCircleState,
        b: WearCircleState,
        reps: String = "5",
        answers: String = "before",
        countsUp: Boolean = false,
    ): WearWorkoutSnapshot {
        fun circle(
            id: String,
            s: WearCircleState,
            text: String,
        ) = WearSetCircle
            .newBuilder()
            .setSetId(id)
            .setState(s)
            .setText(text)
            .setCountsUp(countsUp)
        val after = WearAfterTap.newBuilder()
        if (state == WorkoutState.WORKOUT_STATE_LIFTING) {
            after
                .setSetId("a")
                .setState(WorkoutState.WORKOUT_STATE_RESTING)
                .setRestMs(90_000)
                .setCircleState(full)
                .setCircleText("5")
        } else {
            after
                .setSetId(if (a == next) "a" else "b")
                .setState(WorkoutState.WORKOUT_STATE_LIFTING)
                .setCircleState(lifting)
                .setCircleText("5")
        }
        return WearWorkoutSnapshot
            .newBuilder()
            .setWorkoutId("w")
            .setEmittedAtMs(sentAtMs++)
            .setLastIntentId(answers)
            .setState(state)
            .addCircles(circle("a", a, reps))
            .addCircles(circle("b", b, "5"))
            .setAfterTap(after)
            .build()
    }

    private val ready = picture(WorkoutState.WORKOUT_STATE_READY, next, pending)
    private val lifted = picture(WorkoutState.WORKOUT_STATE_LIFTING, lifting, pending)

    private fun resting(
        answers: String,
        reps: String = "5",
        countsUp: Boolean = false,
    ) = picture(WorkoutState.WORKOUT_STATE_RESTING, full, next, reps, answers, countsUp)

    private fun WearWorkoutSnapshot.states() = circlesList.map { it.state }

    @Test
    fun `a start shows at once, and the phone's picture replaces it`() {
        val taps = FaceTaps()
        taps.heard(ready, 0L)
        taps.took("t1", ready, ready.afterTap("a", 50_000))
        val drawn = taps.drawn(ready)
        assertEquals(WorkoutState.WORKOUT_STATE_LIFTING, drawn.state)
        assertEquals(50_000, drawn.liftingStartedAtMs)
        assertEquals("t1", taps.waitingFor(ready))
        // One from before the tap changes nothing.
        val stale = picture(WorkoutState.WORKOUT_STATE_READY, next, pending)
        taps.heard(stale, 0L)
        assertEquals(WorkoutState.WORKOUT_STATE_LIFTING, taps.drawn(stale).state)
        val answer = picture(WorkoutState.WORKOUT_STATE_LIFTING, lifting, pending, answers = "t1")
        taps.heard(answer, 0L)
        assertNull(taps.waitingFor(answer))
        assertEquals(answer, taps.drawn(answer))
    }

    @Test
    fun `a set just done stays until its ring is over, then the face changes once`() {
        val taps = FaceTaps()
        taps.heard(lifted, 0L)
        taps.took("t1", lifted, lifted.afterTap("a", 50_000))
        val done = taps.drawn(lifted)
        assertEquals(listOf(full, pending), done.states())
        assertEquals(140_000, done.restUntilMs)
        val answer = resting("t1")
        taps.heard(answer, 0L)
        assertNull(taps.waitingFor(answer))
        assertEquals("the next set waits for the ring", done, taps.drawn(answer))
        taps.ringOver()
        assertEquals(answer, taps.drawn(answer))
        // The same answer again starts no second ring.
        taps.heard(resting("t1"), 0L)
        assertNull(taps.justDone)
    }

    @Test
    fun `a rep off while Done is on its way shows at once and never flickers back`() {
        val taps = FaceTaps()
        taps.heard(lifted, 0L)
        taps.took("t1", lifted, lifted.afterTap("a", 50_000))
        taps.tookRep("t2")
        assertEquals("4", taps.justDone?.reps)
        assertEquals(
            "short of its reps at once",
            WearCircleState.WEAR_CIRCLE_STATE_SHORT,
            taps
                .drawn(lifted)
                .circlesList
                .first { it.setId == "a" }
                .state,
        )
        taps.heard(resting("t1", reps = "5"), 0L)
        assertEquals("the phone hasn't counted it", "4", taps.justDone?.reps)
        taps.heard(resting("t2", reps = "4"), 0L)
        assertEquals("4", taps.justDone?.reps)
    }

    @Test
    fun `an answer to the rep answers the Done before it`() {
        val taps = FaceTaps()
        taps.heard(lifted, 0L)
        taps.took("t1", lifted, lifted.afterTap("a", 50_000))
        taps.tookRep("t2")
        assertNull(taps.waitingFor(resting("t2", reps = "4")))
    }

    @Test
    fun `as many as you can counts up`() {
        val counted = picture(WorkoutState.WORKOUT_STATE_LIFTING, lifting, pending, countsUp = true)
        val taps = FaceTaps()
        taps.heard(counted, 0L)
        taps.took("t1", counted, counted.afterTap("a", 50_000))
        taps.tookRep("t2")
        assertEquals("6", taps.justDone?.reps)
    }

    @Test
    fun `with no answer the face goes back, and can be tapped again`() {
        val taps = FaceTaps()
        taps.heard(lifted, 0L)
        taps.took("t1", lifted, lifted.afterTap("a", 50_000))
        assertTrue(taps.gaveUp("t1", lifted))
        assertEquals(lifted, taps.drawn(lifted))
        assertNull(taps.waitingFor(lifted))
        assertNull(taps.justDone)
        // It lands late after all: the set has its moment then.
        taps.heard(resting("t1"), 0L)
        assertNotNull(taps.justDone)
    }

    @Test
    fun `a tap the phone said nothing of waits for it`() {
        val taps = FaceTaps()
        taps.heard(ready, 0L)
        taps.took("t1", ready, ready.afterTap("b", 50_000))
        assertEquals(ready, taps.drawn(ready))
        assertEquals("t1", taps.waitingFor(ready))
        assertFalse(taps.gaveUp("t1", ready))
    }

    @Test
    fun `a set done on the phone has its moment here too`() {
        val taps = FaceTaps()
        taps.heard(lifted, 0L)
        val answer = resting("before").toBuilder().setLastSetEndedAtMs(60_000).build()
        taps.heard(answer, 0L)
        assertEquals("a", taps.justDone?.set?.setId)
        assertEquals(listOf(full, pending), taps.drawn(answer).states())
        assertEquals(150_000, taps.drawn(answer).restUntilMs)
    }

    @Test
    fun `an older phone answers with its next picture`() {
        val old =
            ready
                .toBuilder()
                .clearAfterTap()
                .clearLastIntentId()
                .build()
        val taps = FaceTaps()
        taps.heard(old, 0L)
        taps.took("t1", old, old.afterTap("a", 50_000))
        assertEquals("t1", taps.waitingFor(old))
        assertNull(taps.waitingFor(old.toBuilder().setEmittedAtMs(9_999).build()))
    }

    @Test
    fun `the last set has its ring before End workout is there to tap`() {
        val last = lifted.toBuilder().clearAfterTap().build()
        val taps = FaceTaps()
        taps.heard(last, 0L)
        taps.took("t1", last, last.afterTap("a", 50_000))
        val over =
            WearWorkoutSnapshot
                .newBuilder()
                .setWorkoutId("w")
                .setEmittedAtMs(9_000)
                .setLastIntentId("t1")
                .setState(WorkoutState.WORKOUT_STATE_ALL_DONE)
                .build()
        taps.heard(over, 0L)
        assertEquals("a", taps.justDone?.set?.setId)
        assertEquals(listOf(full, pending), taps.drawn(over).states())
        taps.tookRep("t2")
        taps.heard(over.toBuilder().setLastIntentId("t2").build(), 0L)
        assertEquals("4", taps.justDone?.reps)
        taps.ringOver()
        assertEquals(over, taps.drawn(over))
    }

    @Test
    fun `a tap answered stays answered, whatever the phone answers next`() {
        val taps = FaceTaps()
        taps.heard(lifted, 0L)
        taps.took("done", lifted, resting("done").toBuilder().setLastIntentId("").build())
        taps.heard(resting("done"), 0L)
        taps.ringOver()
        // A rep off sent at once, outside the taps the face keeps: the
        // phone's answer to it draws as it is, short.
        val short = resting("rep", reps = "4").toBuilder()
        short.setCircles(0, short.getCircles(0).toBuilder().setState(WearCircleState.WEAR_CIRCLE_STATE_SHORT))
        val answer = short.build()
        taps.heard(answer, 0L)
        assertEquals(answer, taps.drawn(answer))
    }

    @Test
    fun `a set done a while ago, heard of only now, has no moment`() {
        val taps = FaceTaps()
        taps.heard(lifted, 0L)
        val answer = resting("before").toBuilder().setLastSetEndedAtMs(60_000).build()
        taps.heard(answer, 62_000L)
        assertNull(taps.justDone)
        assertEquals(answer, taps.drawn(answer))
    }

    @Test
    fun `the last set of an exercise is held on its own face, not the next one's`() {
        // The phone doesn't say what Done leads to for a paced one.
        val last = lifted.toBuilder().clearAfterTap().build()
        val taps = FaceTaps()
        taps.heard(last, 0L)
        val onward =
            WearWorkoutSnapshot
                .newBuilder()
                .setWorkoutId("w")
                .setEmittedAtMs(9_000)
                .setLastSetEndedAtMs(60_000)
                .setRestUntilMs(150_000)
                .setState(WorkoutState.WORKOUT_STATE_RESTING)
                .addCircles(WearSetCircle.newBuilder().setSetId("c").setState(next))
                .build()
        taps.heard(onward, 60_100L)
        val held = taps.drawn(onward)
        assertEquals(listOf(full, pending), held.states())
        assertEquals(150_000, held.restUntilMs)
        taps.ringOver()
        assertEquals(onward, taps.drawn(onward))
    }
}
