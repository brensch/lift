package com.brensch.schlift.wear

import android.util.Log
import android.view.HapticFeedbackConstants
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameMillis
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.wear.compose.material.LocalTextStyle
import kotlinx.coroutines.delay
import workout.v1.Wearable
import workout.v1.WorkoutOuterClass

@Composable
internal fun WearApp(
    onAction: (Wearable.WearAction) -> String?,
    onTapSet: (Wearable.WearSetCircle) -> String?,
    onAnswer: (String, Wearable.QuickAnswer) -> String?,
    setWorkoutKeepScreenOn: (Boolean) -> Unit,
    isAmbientMode: Boolean,
    ambientUpdates: Int,
) {
    val snapshot by WearDataRepository.snapshot.collectAsState()
    // The face's clock, each minute; dimmed, also on the minute rest turns
    // over. The lit face's timers tick on their own seconds (rememberSecond).
    val nowTick by produceState(
        initialValue = System.currentTimeMillis(),
        isAmbientMode,
        snapshot?.restUntilMs,
        ambientUpdates,
    ) {
        while (true) {
            value = System.currentTimeMillis()
            delay(ambientDelayMs(if (isAmbientMode) snapshot else null))
        }
    }
    // Live when lit; dimmed, read on the tick, so a reading does not redraw
    // the always-on face between its ticks.
    val latestBpm =
        if (isAmbientMode) {
            remember(nowTick) { WearDataRepository.latestBpm.value }
        } else {
            WearDataRepository.latestBpm.collectAsState().value
        }
    LaunchedEffect(snapshot) {
        Log.d(
            SCHLIFT_WEAR_TAG,
            "WearApp snapshot update present=${snapshot != null} " +
                "workoutId=${snapshot?.workoutId ?: ""} state=${snapshot?.state} actions=${snapshot?.actionsList?.size ?: 0}",
        )
    }
    val endWorkoutAction =
        snapshot?.actionsList?.firstOrNull {
            it.type == Wearable.WearActionType.WEAR_ACTION_TYPE_END_WORKOUT
        }
    // A workout is on screen until ALL_DONE has been ended on either device;
    // after that the watch is idle again.
    val showsWorkout =
        snapshot?.let {
            it.workoutId.isNotBlank() &&
                (it.state != WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE || endWorkoutAction != null)
        } ?: false
    LaunchedEffect(showsWorkout, snapshot?.workoutId) {
        Log.d(
            SCHLIFT_WEAR_TAG,
            "WearApp keep-screen-on effect keepOn=$showsWorkout workoutId=${snapshot?.workoutId ?: ""} " +
                "state=${snapshot?.state} hasEndAction=${endWorkoutAction != null}",
        )
        setWorkoutKeepScreenOn(showsWorkout)
    }
    DisposableEffect(Unit) {
        onDispose { setWorkoutKeepScreenOn(false) }
    }

    CompositionLocalProvider(
        LocalTextStyle provides
            TextStyle(
                fontFamily = WearBodyFontFamily,
                fontWeight = FontWeight.Medium,
            ),
    ) {
        val data = snapshot
        if (data == null || !showsWorkout) {
            IdleScreen()
            return@CompositionLocalProvider
        }
        val updateNeeded = WearProtocol.updateNeeded(data)
        if (updateNeeded != null) {
            UpdateScreen(updateNeeded)
            return@CompositionLocalProvider
        }
        WorkoutScreens(
            confirmed = data,
            latestBpm = latestBpm,
            nowTick = nowTick,
            isAmbientMode = isAmbientMode,
            onAction = onAction,
            onTapSet = onTapSet,
            onAnswer = onAnswer,
        )
    }
}

// Picks the screen for a snapshot and gates taps: one at a time, until the
// phone answers it or 2 s have gone. Meanwhile the face shows what the phone
// said the tap leads to ([afterTap]), if it did: [confirmed] is the phone's
// picture, data the one drawn.
@Composable
private fun WorkoutScreens(
    confirmed: Wearable.WearWorkoutSnapshot,
    latestBpm: Float?,
    nowTick: Long,
    isAmbientMode: Boolean,
    onAction: (Wearable.WearAction) -> String?,
    onTapSet: (Wearable.WearSetCircle) -> String?,
    onAnswer: (String, Wearable.QuickAnswer) -> String?,
) {
    var pending by remember(confirmed.workoutId) { mutableStateOf<PendingTap?>(null) }
    val waiting = pending?.takeIf { !it.answeredBy(confirmed) }
    val data = waiting?.shown ?: confirmed
    val isActionPending = waiting != null
    val view = LocalView.current
    // No answer (the phone out of reach, the tap lost): the face goes back to
    // what the phone last said, with a buzz if it had moved on from it.
    val answered by rememberUpdatedState(waiting == null)
    LaunchedEffect(pending?.intentId) {
        val tap = pending ?: return@LaunchedEffect
        delay(PENDING_TIMEOUT_MS)
        if (!answered && tap.shown != null) {
            view.performHapticFeedback(HapticFeedbackConstants.REJECT)
        }
        pending = null
    }
    // Felt at once: the tap was taken. [send] returns its intent's id, null
    // if none went.
    val take: (Wearable.WearWorkoutSnapshot?, () -> String?) -> Unit = { shown, send ->
        if (!isActionPending) {
            send()?.let { id ->
                view.performHapticFeedback(HapticFeedbackConstants.CONFIRM)
                pending = PendingTap(id, confirmed.emittedAtMs, shown)
            }
        }
    }
    val fire: (Wearable.WearAction) -> Unit = { action ->
        take(confirmed.afterTap(action.setId, PhoneClock.nowMs())) { onAction(action) }
    }
    // A first-time set waits on the phone: no tap on the face touches a set.
    val tapSet: (Wearable.WearSetCircle) -> Unit = { circle ->
        if (!data.youCard.firstTime) {
            take(confirmed.afterTap(circle.setId, PhoneClock.nowMs())) { onTapSet(circle) }
        }
    }

    // Each readout turns over on its own second: the workout's from its
    // start, rest's from its end, lifting's from the set's start. Dimmed,
    // none ticks: the face is redrawn on nowTick.
    val lit = !isAmbientMode
    val restNow = rememberSecond(data.restUntilMs, lit, nowTick)
    val elapsedNow = rememberSecond(data.workoutStartedAtMs, lit, nowTick)
    val liftingNow = rememberSecond(data.liftingStartedAtMs, lit, nowTick)
    val restTimer = deriveRestTimer(data, restNow)
    val elapsedText = deriveElapsedText(data, elapsedNow)

    // When the local rest countdown expires, request a fresh snapshot, so
    // the screen moves on the moment the timer hits 0:00.
    val restRequestContext = LocalContext.current
    LaunchedEffect(data.workoutId, data.restUntilMs) {
        val restUntilMs = data.restUntilMs
        if (restUntilMs <= 0L) return@LaunchedEffect
        val delayMs = restUntilMs - PhoneClock.nowMs()
        if (delayMs > 0L) delay(delayMs)
        runCatching {
            WearTransport.sendToPhone(
                restRequestContext,
                WearTransport.WEAR_TO_PHONE_SNAPSHOT_REQUEST_PATH,
                ByteArray(0),
            )
        }.onFailure {
            Log.d(SCHLIFT_WEAR_TAG, "Rest-expiry snapshot request not delivered", it)
        }
    }

    val card = data.youCard

    fun action(type: Wearable.WearActionType): Wearable.WearAction? = data.actionsList.firstOrNull { it.type == type }

    // A set just done that asks how it went: the face asks it in place,
    // the band saying the question, Easy and Hard where the weight is, and
    // a tap on the rep circle a rep off. No skip: the next set waits on it.
    val question = if (data.hasQuestion() && !isAmbientMode) data.question else null
    val answer: (Wearable.QuickAnswer) -> Unit = { a ->
        question?.let { take(null) { onAnswer(it.setId, a) } }
    }
    // A set just done lingers a moment on the rep circle, as on the phone's
    // banner: an orange ring counts the window down and each tap on the
    // circle takes a rep off and starts it again. The watch keeps it on its
    // own, from the set it saw go from lifting to done; nothing is asked
    // (a question's circle has no ring).
    var lifted by remember(data.workoutId) { mutableStateOf<Wearable.WearSetCircle?>(null) }
    var linger by remember(data.workoutId) { mutableStateOf<Linger?>(null) }
    // The last tap on it, until the phone has counted it.
    var repTap by remember(data.workoutId) { mutableStateOf<String?>(null) }
    LaunchedEffect(data) {
        val nowLifting = data.circlesList.firstOrNull { it.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING }
        val before = lifted
        if (before != null && nowLifting?.setId != before.setId) {
            val done = data.circlesList.firstOrNull { it.setId == before.setId }
            val finished =
                done == null ||
                    done.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_FULL ||
                    done.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_SHORT ||
                    done.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_ZERO
            if (finished && !data.hasQuestion()) {
                linger = Linger(before.setId, done?.text ?: before.text, System.currentTimeMillis() + LINGER_MS)
            }
        }
        lifted = nowLifting
        // The phone's count, once it has ours.
        if (repTap != null && confirmed.lastIntentId == repTap) repTap = null
        linger?.takeIf { repTap == null }?.let { l ->
            data.circlesList.firstOrNull { it.setId == l.setId }?.let { c ->
                if (c.text != l.reps) linger = l.copy(reps = c.text)
            }
        }
        if (data.hasQuestion() || nowLifting != null) linger = null
    }
    val justDone = if (question == null && !isAmbientMode) linger else null
    val ringLeft = remember(data.workoutId) { mutableFloatStateOf(0f) }
    val ringFill = remember(ringLeft) { { ringLeft.floatValue } }
    LaunchedEffect(justDone?.setId, justDone?.untilMs) {
        val until = justDone?.untilMs ?: return@LaunchedEffect
        while (true) {
            val left = until - System.currentTimeMillis()
            ringLeft.floatValue = (left.toFloat() / LINGER_MS).coerceIn(0f, 1f)
            if (left <= 0L) break
            withFrameMillis { }
        }
        linger = null
        repTap = null
    }
    val repHere: () -> Unit = {
        justDone?.let { l ->
            view.performHapticFeedback(HapticFeedbackConstants.CONFIRM)
            val id = onAnswer(l.setId, Wearable.QuickAnswer.QUICK_ANSWER_ONE_LESS)
            repTap = id
            if (id != null) pending = pending?.let { it.copy(after = it.after + id) }
            // At once here; the phone's count replaces it when it lands. A
            // rep off, or one more on a set of as many as you can.
            val step = if (data.circlesList.any { it.setId == l.setId && it.countsUp }) 1 else -1
            val reps = l.reps.toIntOrNull()?.let { (it + step).coerceAtLeast(0).toString() } ?: l.reps
            linger = l.copy(reps = reps, untilMs = System.currentTimeMillis() + LINGER_MS)
        }
    }

    if (data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE && question == null) {
        DoneScreen(
            summary = if (data.hasCompletionSummary()) data.completionSummary else null,
            label = WearCopy.ALL_DONE,
            endWorkout = action(Wearable.WearActionType.WEAR_ACTION_TYPE_END_WORKOUT),
            enabled = !isActionPending,
            onAction = fire,
        )
        return
    }

    var showPlates by remember(data.workoutId) { mutableStateOf(false) }

    val lifting = data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_LIFTING
    val resting =
        data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_RESTING ||
            data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_YAPPING
    val yapping = resting && restTimer.countingUp
    val primary =
        action(Wearable.WearActionType.WEAR_ACTION_TYPE_COMPLETE_SET)
            ?: action(Wearable.WearActionType.WEAR_ACTION_TYPE_START_SET)

    // The rest drains the band from the end of the last set to restUntilMs,
    // a step each second as the rest's clock turns, the same moment its
    // figures change: one redraw a second, nothing between. Each step waits
    // for a frame, so the loop parks while the face is off screen.
    val restStartMs = data.lastSetEndedAtMs
    val restUntilMs = data.restUntilMs
    val draining = resting && !yapping && restStartMs in 1 until restUntilMs
    val bandFill = remember(data.workoutId) { mutableFloatStateOf(1f) }
    val drainingFill = remember(bandFill) { { bandFill.floatValue } }
    // Dimmed, the band is never drawn draining: nothing to update.
    LaunchedEffect(draining, restStartMs, restUntilMs, isAmbientMode) {
        if (isAmbientMode) return@LaunchedEffect
        if (!draining) {
            bandFill.floatValue = 1f
            return@LaunchedEffect
        }
        val spanMs = restUntilMs - restStartMs
        while (true) {
            val leftMs = restUntilMs - PhoneClock.nowMs()
            bandFill.floatValue = (leftMs.toFloat() / spanMs).coerceIn(0f, 1f)
            if (leftMs <= 0L) break
            // A moment past the turn, as the clock's figures (rememberSecond).
            delay(PhoneClock.msToNextSecond(restUntilMs) + TURN_SLACK_MS)
            withFrameMillis { }
        }
    }

    val stageColor =
        when {
            lifting -> WearPalette.Lifting
            yapping -> WearPalette.Yapping
            resting -> WearPalette.Resting
            else -> WearPalette.Ready
        }
    // The set the rep circle stands for: the one in hand.
    val inHand =
        data.circlesList.firstOrNull { it.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING }
            ?: data.circlesList.firstOrNull { it.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT }
    // Dimmed (always-on), the same face in grey on black. It is redrawn about
    // once a minute, so rest is counted in minutes and nothing ticks seconds.
    val dim = isAmbientMode
    val rest = if (dim && resting) ambientRest(data) else null
    val face =
        WearFace(
            circles = data.circlesList,
            upNext = data.upNextText,
            upNextEmoji = data.upNextEmoji,
            label =
                when {
                    question != null -> question.title
                    yapping -> card.yappingLabel.ifEmpty { card.stateLabel }
                    else -> card.stateLabel
                },
            timer =
                when {
                    dim -> rest?.minutes ?: ""
                    lifting -> deriveLiftingTimer(data, liftingNow)
                    resting -> restTimer.text
                    else -> ""
                },
            stageColor = if (dim) WearPalette.Ambient else stageColor,
            // Resting drains to the stage colour washed toward the panel.
            trackColor =
                when {
                    dim -> WearPalette.Ambient
                    draining -> lerp(stageColor, WearPalette.Panel, 0.6f)
                    else -> stageColor
                },
            bandInk =
                when {
                    dim -> WearPalette.AmbientText
                    lifting -> WearPalette.OnDark
                    else -> WearPalette.OnDark
                },
            bandFill = if (draining && !dim) drainingFill else FULL_BAND,
            exercise = card.exerciseName,
            position = card.setLine,
            weight = card.weightText.ifEmpty { card.setText },
            unit = card.unitText,
            // Asking: the reps the asked set logs, which a tap on the circle
            // takes one off, as the phone's banner circle does.
            reps =
                justDone?.reps
                    ?: question
                        ?.answersList
                        ?.firstOrNull { it.answer == Wearable.QuickAnswer.QUICK_ANSWER_ONE_LESS }
                        ?.label ?: card.repsText,
            repState = inHand?.state ?: Wearable.WearCircleState.WEAR_CIRCLE_STATE_PENDING,
            bpm = latestBpm,
            // Dimmed, when rest ends in place of a ticking length.
            elapsed = if (dim) rest?.until ?: "" else elapsedText,
            clock = java.text.SimpleDateFormat("H:mm", java.util.Locale.getDefault()).format(java.util.Date(nowTick)),
            hasPlates = card.platesText.isNotEmpty(),
            plates = card.platesList,
            // A question about the set just done comes first: its answers
            // in the weight row, even when the set up next waits on the
            // phone (an older phone sends that one's card).
            firstTimeText = if (question != null) "" else card.firstTimeText,
            answers = question?.answersList ?: emptyList(),
            held = question != null || justDone != null,
            ring = if (justDone != null) ringFill else null,
        )

    PlateDialog(card = card, show = showPlates && !isAmbientMode, onDismiss = { showPlates = false })
    FaceScreen(
        face = face,
        colors = if (dim) DimColors else LitColors,
        // A set just done takes its reps while its Done is on its way: the
        // phone takes the taps in order.
        enabled = !dim && (!isActionPending || justDone != null),
        onTapSet = tapSet,
        onRep = {
            val oneLess =
                question?.answersList?.firstOrNull {
                    it.answer == Wearable.QuickAnswer.QUICK_ANSWER_ONE_LESS
                }
            when {
                question != null -> oneLess?.let { answer(it.answer) }
                justDone != null -> repHere()
                card.firstTime -> Unit
                inHand != null -> tapSet(inHand)
                else -> primary?.let(fire)
            }
        },
        onWeight = { showPlates = true },
        onAnswer = answer,
    )
}

private val FULL_BAND: () -> Float = { 1f }

/**
 * A tap the phone hasn't answered: its intent's id, the picture it was made
 * on, the one [shown] meanwhile, if the phone had said what it leads to, and
 * the taps sent [after] it: an answer to one of those answers it too.
 */
private data class PendingTap(
    val intentId: String,
    val onEmittedAtMs: Long,
    val shown: Wearable.WearWorkoutSnapshot?,
    val after: Set<String> = emptySet(),
) {
    /** A phone from before `last_intent_id` answers with its next picture. */
    fun answeredBy(snapshot: Wearable.WearWorkoutSnapshot): Boolean =
        snapshot.lastIntentId == intentId ||
            snapshot.lastIntentId in after ||
            (snapshot.lastIntentId.isEmpty() && snapshot.emittedAtMs != onEmittedAtMs)
}

/** A set just done, lingering on the rep circle until [untilMs]. */
private data class Linger(
    val setId: String,
    val reps: String,
    val untilMs: Long,
)

/** How long a set just done lingers for a tap, as the phone's window. */
private const val LINGER_MS = 1250L

/** A tap the phone hasn't answered in this long is given up on. */
private const val PENDING_TIMEOUT_MS = 2000L

/**
 * Now on the phone's clock, updated each time a readout counted from
 * [originMs] turns over a second (see [PhoneClock.msToNextSecond]); while
 * not [ticking] (dimmed, or no origin), only when [redraw] changes.
 */
@Composable
private fun rememberSecond(
    originMs: Long,
    ticking: Boolean,
    redraw: Long,
): Long {
    val now by produceState(PhoneClock.nowMs(), originMs, ticking, redraw) {
        value = PhoneClock.nowMs()
        while (ticking && originMs > 0L) {
            // A moment past the turn, so the count has already changed.
            delay(PhoneClock.msToNextSecond(originMs) + TURN_SLACK_MS)
            value = PhoneClock.nowMs()
        }
    }
    return now
}

private const val TURN_SLACK_MS = 5L
