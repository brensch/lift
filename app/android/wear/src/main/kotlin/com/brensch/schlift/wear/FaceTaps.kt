package com.brensch.schlift.wear

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import workout.v1.Wearable
import workout.v1.Wearable.WearCircleState
import workout.v1.Wearable.WearWorkoutSnapshot

/**
 * What the face shows between a tap and the phone's answer, and while a set
 * just done has its moment on the rep circle. The phone's pictures are heard
 * as they come ([heard]); the one to draw is [drawn].
 */
@Stable
internal class FaceTaps {
    private var pending by mutableStateOf<PendingTap?>(null)

    /** A set just done, while its ring runs. */
    var justDone by mutableStateOf<JustDone?>(null)
        private set

    /** The phone's last picture of a set being lifted: its Done is seen against it. */
    private var lifting: WearWorkoutSnapshot? = null

    /** The last rep taken off (or added), until the phone has counted it. */
    private var repTap: String? = null

    /** The tap waiting for the phone, by its intent's id; null for none. */
    fun waitingFor(confirmed: WearWorkoutSnapshot): String? = pending?.takeIf { !it.answeredBy(confirmed) }?.intentId

    /** Whether the face already shows what the waiting tap leads to. */
    val showsAhead: Boolean get() = pending?.shown != null

    /**
     * The picture to draw: the set just done until its ring has run down,
     * whatever comes meanwhile, so the face changes once and not twice; then
     * what the phone said the tap leads to; then the phone's own.
     */
    fun drawn(confirmed: WearWorkoutSnapshot): WearWorkoutSnapshot =
        justDone?.drawn() ?: pending?.takeIf { !it.answeredBy(confirmed) }?.shown ?: confirmed

    /** The phone's next picture. */
    fun heard(
        confirmed: WearWorkoutSnapshot,
        nowMs: Long = PhoneClock.nowMs(),
    ) {
        // From before it took the tap: nothing in it is news to the face.
        if (waitingFor(confirmed) != null) return
        // Answered: done with, so a later picture, the answer to a tap not
        // counted in it (a rep off sent at once), can't bring back what it
        // showed.
        pending = null
        val up = confirmed.circlesList.firstOrNull { it.state == WearCircleState.WEAR_CIRCLE_STATE_LIFTING }
        val before = lifting
        lifting = confirmed.takeIf { up != null }
        if (up != null || confirmed.hasQuestion()) {
            justDone = null
            return
        }
        // Done on the phone: the same moment, from when it was done.
        before?.circlesList?.firstOrNull { it.state == WearCircleState.WEAR_CIRCLE_STATE_LIFTING }?.let { set ->
            val done = confirmed.circlesList.firstOrNull { it.setId == set.setId }
            // Not one done a while ago, that this watch hears of only now, waking.
            val newly = nowMs - confirmed.lastSetEndedAtMs < NEWLY_DONE_MS
            if (newly && (done == null || done.state in DONE)) {
                val face =
                    before.afterTap(set.setId, confirmed.lastSetEndedAtMs)
                        ?: before.takeIf { done == null || confirmed.state == ALL_DONE }?.withDone(set.setId, confirmed)
                justDone = JustDone(set, done?.text ?: set.text, face)
            }
        }
        // The phone's count, once it has ours.
        if (repTap == confirmed.lastIntentId) repTap = null
        if (repTap == null) {
            justDone?.let { d ->
                val count = confirmed.circlesList.firstOrNull { it.setId == d.set.setId }?.text
                if (count != null && count != d.reps) justDone = d.copy(reps = count)
            }
        }
    }

    /** A tap sent as [intentId], on [confirmed], leading to [shown] if the phone had said. */
    fun took(
        intentId: String,
        confirmed: WearWorkoutSnapshot,
        shown: WearWorkoutSnapshot?,
    ) {
        pending = PendingTap(intentId, confirmed.emittedAtMs, shown)
        // With nothing said of it, the answer is what shows the set was done.
        if (shown != null) lifting = null
        val done = shown?.circlesList?.firstOrNull { it.setId == confirmed.afterTap.setId && it.state in DONE }
        justDone = done?.let { JustDone(it, it.text, shown) }
    }

    /**
     * A tap on the set just done, sent as [intentId]: a rep off, or one more on
     * a set of as many as you can, and its moment starts again. Shown at once;
     * the phone's count replaces it.
     */
    fun tookRep(intentId: String) {
        val done = justDone ?: return
        repTap = intentId
        pending = pending?.let { it.copy(after = it.after + intentId) }
        val step = if (done.set.countsUp) 1 else -1
        val reps = done.reps.toIntOrNull()?.let { (it + step).coerceAtLeast(0).toString() }
        justDone = done.copy(reps = reps ?: done.reps, untilMs = System.currentTimeMillis() + JUST_DONE_MS)
    }

    /** The ring has run down. */
    fun ringOver() {
        justDone = null
        repTap = null
    }

    /**
     * No answer to [intentId] in time: the face goes back to [confirmed]. True
     * if it had moved on from it.
     */
    fun gaveUp(
        intentId: String,
        confirmed: WearWorkoutSnapshot,
    ): Boolean {
        val tap = pending?.takeIf { it.intentId == intentId } ?: return false
        pending = null
        if (tap.answeredBy(confirmed)) return false
        ringOver()
        heard(confirmed)
        return tap.shown != null
    }
}

/**
 * A set just done: its [reps] as tapped so far, the [face] it was done on (null
 * when the phone hadn't said what Done leads to: its own picture is drawn),
 * until [untilMs].
 */
internal data class JustDone(
    val set: Wearable.WearSetCircle,
    val reps: String,
    val face: WearWorkoutSnapshot?,
    val untilMs: Long = System.currentTimeMillis() + JUST_DONE_MS,
) {
    /** Short of its reps once one is tapped off (none left, zero), as the phone will say; else null. */
    val tappedDown: WearCircleState?
        get() =
            when {
                reps == set.text || set.countsUp -> null
                reps == "0" -> WearCircleState.WEAR_CIRCLE_STATE_ZERO
                else -> WearCircleState.WEAR_CIRCLE_STATE_SHORT
            }

    fun drawn(): WearWorkoutSnapshot? {
        val i = face?.circlesList?.indexOfFirst { it.setId == set.setId } ?: return null
        if (i < 0) return face
        val state = tappedDown ?: face.getCircles(i).state
        if (face.getCircles(i).text == reps && face.getCircles(i).state == state) return face
        return face
            .toBuilder()
            .apply { setCircles(i, getCircles(i).toBuilder().setText(reps).setState(state)) }
            .build()
    }
}

/**
 * A tap the phone hasn't answered: its intent's id, the picture it was made
 * on, the one [shown] meanwhile, if the phone had said what it leads to, and
 * the taps sent [after] it: an answer to one of those answers it too.
 */
private data class PendingTap(
    val intentId: String,
    val onEmittedAtMs: Long,
    val shown: WearWorkoutSnapshot?,
    val after: Set<String> = emptySet(),
) {
    /** A phone from before `last_intent_id` answers with its next picture. */
    fun answeredBy(snapshot: WearWorkoutSnapshot): Boolean =
        snapshot.lastIntentId == intentId ||
            snapshot.lastIntentId in after ||
            (snapshot.lastIntentId.isEmpty() && snapshot.emittedAtMs != onEmittedAtMs)
}

/**
 * This face with its set [setId] done, when the phone's own ([then]) has left
 * it for the next exercise or the workout's end. End workout is as big as half
 * the face, right where a tap takes a rep off, so it waits for the ring.
 */
private fun WearWorkoutSnapshot.withDone(
    setId: String,
    then: WearWorkoutSnapshot,
): WearWorkoutSnapshot {
    val got = countText(this, then.lastSetEndedAtMs)
    val label = if (then.state == ALL_DONE) WearCopy.ALL_DONE else then.youCard.stateLabel
    return toBuilder()
        .clearAfterTap()
        .clearActions()
        .setState(then.state)
        .setLiftingStartedAtMs(0L)
        .setLastSetEndedAtMs(then.lastSetEndedAtMs)
        .setRestUntilMs(then.restUntilMs)
        .setYouCard(youCard.toBuilder().setStateLabel(label))
        .apply {
            circlesList.forEachIndexed { i, circle ->
                if (circle.setId == setId) {
                    val done = circle.toBuilder().setState(WearCircleState.WEAR_CIRCLE_STATE_FULL)
                    setCircles(i, if (got == null) done else done.setText(got))
                }
            }
        }.build()
}

private val ALL_DONE = workout.v1.WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE

private val DONE =
    setOf(
        WearCircleState.WEAR_CIRCLE_STATE_FULL,
        WearCircleState.WEAR_CIRCLE_STATE_SHORT,
        WearCircleState.WEAR_CIRCLE_STATE_ZERO,
    )

/** How long a set just done keeps the rep circle for a tap, as the phone's window. */
internal const val JUST_DONE_MS = 1250L

/** A set done longer ago than this has had its moment. */
private const val NEWLY_DONE_MS = 2000L
