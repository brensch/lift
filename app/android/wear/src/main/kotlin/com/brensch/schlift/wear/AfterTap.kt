package com.brensch.schlift.wear

import workout.v1.Wearable
import workout.v1.Wearable.WearCircleState
import workout.v1.WorkoutOuterClass.WorkoutState

/**
 * The face after a tap on [setId] at [atMs] (the phone's clock), as the phone
 * said it would be (`WearAfterTap`), shown until the phone's own picture
 * comes. Null when the phone didn't say: the face waits for it. Nothing more
 * is offered to tap until then.
 */
fun Wearable.WearWorkoutSnapshot.afterTap(
    setId: String,
    atMs: Long,
): Wearable.WearWorkoutSnapshot? {
    val after = afterTap
    if (!hasAfterTap() || after.setId != setId) return null
    val next =
        toBuilder()
            .clearAfterTap()
            .clearActions()
            .setState(after.state)
            .setYouCard(youCard.toBuilder().setStateLabel(after.stateLabel))
    if (after.state == WorkoutState.WORKOUT_STATE_RESTING) {
        next
            .setLiftingStartedAtMs(0L)
            .setLastSetEndedAtMs(atMs)
            .setRestUntilMs(atMs + after.restMs)
    } else {
        next
            .setRestUntilMs(0L)
            .setLiftingStartedAtMs(atMs)
            .setLiftingTargetSeconds(after.liftingTargetSeconds)
            .setLiftingRepMs(after.liftingRepMs)
            .setLiftingLeadMs(after.liftingLeadMs)
            .setLiftingTargetReps(after.liftingTargetReps)
            .setLiftingOpenEnded(after.liftingOpenEnded)
    }
    // A timed set is done with the seconds got.
    val got = if (after.state == WorkoutState.WORKOUT_STATE_RESTING) timedSetGot(this, atMs) else null
    val (state, text) =
        when {
            got == null -> after.circleState to after.circleText
            got >= liftingTargetSeconds -> after.circleState to "${got}s"
            else -> WearCircleState.WEAR_CIRCLE_STATE_SHORT to "${got}s"
        }
    circlesList.forEachIndexed { i, circle ->
        if (circle.setId == setId) {
            next.setCircles(i, circle.toBuilder().setState(state).setText(text))
        }
    }
    return next.build()
}
