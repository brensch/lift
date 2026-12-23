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
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameMillis
import androidx.compose.ui.graphics.lerp
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.wear.compose.material.LocalTextStyle
import com.brensch.schlift.feel.DoubleKnock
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
    // When the face is redrawn, but for the lit one's timers, which tick on
    // their own seconds (rememberSecond): each minute of the time of day;
    // dimmed, when the watch does so ([ambientUpdates]) and as each timer
    // comes to another minute.
    val context = LocalContext.current
    val nowTick by produceState(
        initialValue = System.currentTimeMillis(),
        isAmbientMode,
        snapshot?.workoutStartedAtMs,
        snapshot?.restUntilMs,
        snapshot?.liftingStartedAtMs,
        ambientUpdates,
    ) {
        while (true) {
            value = System.currentTimeMillis()
            val turn = if (isAmbientMode) snapshot?.let { msToNextMinute(it, PhoneClock.nowMs()) } else null
            // A moment past the turn, so the timer has already changed.
            if (turn != null) waitAwake(context, turn + TURN_SLACK_MS) else delay(msToClockMinute() + TURN_SLACK_MS)
        }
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
    KeepLit(if (showsWorkout) snapshot else null, isAmbientMode, setWorkoutKeepScreenOn)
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
            IdleScreen(phoneHeard = data != null)
            return@CompositionLocalProvider
        }
        val updateNeeded = WearProtocol.updateNeeded(data)
        if (updateNeeded != null) {
            UpdateScreen(updateNeeded)
            return@CompositionLocalProvider
        }
        WorkoutScreens(
            confirmed = data,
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
    nowTick: Long,
    isAmbientMode: Boolean,
    onAction: (Wearable.WearAction) -> String?,
    onTapSet: (Wearable.WearSetCircle) -> String?,
    onAnswer: (String, Wearable.QuickAnswer) -> String?,
) {
    val taps = remember(confirmed.workoutId) { FaceTaps() }
    // Heard before anything is drawn from it: no frame shows half of it.
    remember(confirmed) { taps.heard(confirmed) }
    val data = taps.drawn(confirmed)
    val waitingFor = taps.waitingFor(confirmed)
    val isActionPending = waitingFor != null
    val view = LocalView.current
    // No answer (the phone out of reach, the tap lost): the face goes back to
    // what the phone last said, with a buzz if it had moved on from it.
    val latest by rememberUpdatedState(confirmed)
    LaunchedEffect(waitingFor) {
        val id = waitingFor ?: return@LaunchedEffect
        delay(PENDING_TIMEOUT_MS)
        if (taps.gaveUp(id, latest)) view.performHapticFeedback(HapticFeedbackConstants.REJECT)
    }
    // Felt at once: the tap was taken. [send] returns its intent's id, null
    // if none went.
    val take: (Wearable.WearWorkoutSnapshot?, () -> String?) -> Unit = { shown, send ->
        if (!isActionPending) {
            send()?.let { id ->
                DoubleKnock.play(view.context)
                taps.took(id, confirmed, shown)
            }
        }
    }
    val fire: (Wearable.WearAction) -> Unit = { action ->
        take(confirmed.afterTap(action.setId, PhoneClock.nowMs())) { onAction(action) }
    }
    // A set just done: a tap on its circle is a rep, until its ring is over.
    val justDone = if (isAmbientMode) null else taps.justDone
    val tapRep: (JustDone) -> Unit = { done ->
        onAnswer(done.set.setId, Wearable.QuickAnswer.QUICK_ANSWER_ONE_LESS)?.let { id ->
            DoubleKnock.play(view.context)
            taps.tookRep(id)
        }
    }
    // A first-time set waits on the phone: no tap on the face touches a set.
    val tapSet: (Wearable.WearSetCircle) -> Unit = { circle ->
        when {
            circle.setId == justDone?.set?.setId -> tapRep(justDone)
            data.youCard.firstTime -> Unit
            else -> take(confirmed.afterTap(circle.setId, PhoneClock.nowMs())) { onTapSet(circle) }
        }
    }

    // The face is redrawn once a second, on the second of the clock in its
    // band: the set's from its start, rest's from its end, else the
    // workout's. The rest of what ticks goes with it, so the watch draws one
    // frame a second, not one for each. Dimmed, nothing ticks: the face is
    // redrawn on nowTick.
    val origin =
        when (data.state) {
            WorkoutOuterClass.WorkoutState.WORKOUT_STATE_LIFTING -> data.liftingStartedAtMs

            WorkoutOuterClass.WorkoutState.WORKOUT_STATE_RESTING,
            WorkoutOuterClass.WorkoutState.WORKOUT_STATE_YAPPING,
            -> data.restUntilMs

            else -> 0L
        }.takeIf { it > 0L } ?: data.workoutStartedAtMs
    val now = rememberSecond(origin, !isAmbientMode, nowTick)
    val latestBpm = remember(now) { WearDataRepository.latestBpm.value }
    val restTimer = deriveRestTimer(data, now)
    val elapsedText = deriveElapsedText(data, if (origin > 0L && !isAmbientMode) PhoneClock.turnMs(origin) else now)

    // When the local rest countdown expires, request a fresh snapshot, so
    // the screen moves on the moment the timer hits 0:00.
    val restRequestContext = LocalContext.current
    LaunchedEffect(data.workoutId, data.restUntilMs) {
        val restUntilMs = data.restUntilMs
        if (restUntilMs <= 0L) return@LaunchedEffect
        val delayMs = restUntilMs - PhoneClock.nowMs()
        if (delayMs > 0L) delay(delayMs)
        runCatching {
            WearTransport.requestSnapshot(restRequestContext)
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
    // The ring round a set just done runs down its window. When it is over
    // the face goes on to the phone's picture, which is here by then.
    val ringLeft = remember(justDone?.untilMs) { mutableFloatStateOf(1f) }
    val ringFill = remember(ringLeft) { { ringLeft.floatValue } }
    LaunchedEffect(taps.justDone?.untilMs, isAmbientMode) {
        val until = taps.justDone?.untilMs ?: return@LaunchedEffect
        // Dimmed there are no frames to run it down on, and no taps.
        while (!isAmbientMode) {
            val left = until - System.currentTimeMillis()
            if (left <= 0L) break
            ringLeft.floatValue = (left.toFloat() / JUST_DONE_MS).coerceAtMost(1f)
            withFrameMillis { }
        }
        taps.ringOver()
    }

    // What the last answer made next time, in the weight's place until its
    // time is up.
    var toldOver by remember(data.told.untilMs) { mutableStateOf(data.told.untilMs <= PhoneClock.nowMs()) }
    LaunchedEffect(data.told.untilMs) {
        delay((data.told.untilMs - PhoneClock.nowMs()).coerceAtLeast(0L))
        toldOver = true
    }
    val told = if (data.hasTold() && !toldOver && !isAmbientMode && question == null) data.told else null

    val allDone = data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE
    if (allDone && question == null && justDone == null && told == null) {
        DoneScreen(
            summary = if (data.hasCompletionSummary()) data.completionSummary else null,
            label = WearCopy.ALL_DONE,
            endWorkout = action(Wearable.WearActionType.WEAR_ACTION_TYPE_END_WORKOUT),
            enabled = !isActionPending,
            onAction = fire,
        )
        return
    }

    var showPlates by rememberSaveable(data.workoutId) { mutableStateOf(false) }

    val lifting = data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_LIFTING
    val resting =
        data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_RESTING ||
            data.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_YAPPING
    val yapping = resting && restTimer.countingUp
    val primary =
        action(Wearable.WearActionType.WEAR_ACTION_TYPE_COMPLETE_SET)
            ?: action(Wearable.WearActionType.WEAR_ACTION_TYPE_START_SET)

    // The band drains as a rest runs out, from the end of the last set to
    // restUntilMs, and as a timed set does, from its start to its seconds'
    // end: a step each second as its clock turns, the same moment its
    // figures change. One redraw a second, nothing between. Each step waits
    // for a frame, so the loop parks while the face is off screen.
    val timedSetMs = data.liftingTargetSeconds * 1000L
    val (drainFromMs, drainToMs) =
        when {
            resting && !yapping -> data.lastSetEndedAtMs to data.restUntilMs
            lifting && timedSetMs > 0L -> data.liftingStartedAtMs to data.liftingStartedAtMs + timedSetMs
            else -> 0L to 0L
        }
    val draining = drainFromMs in 1 until drainToMs
    val fillNow = {
        val leftMs = drainToMs - PhoneClock.nowMs()
        if (draining) (leftMs.toFloat() / (drainToMs - drainFromMs)).coerceIn(0f, 1f) else 1f
    }
    val bandFill = remember(draining, drainFromMs, drainToMs) { mutableFloatStateOf(fillNow()) }
    val drainingFill = remember(bandFill) { { bandFill.floatValue } }
    // Dimmed, the band is never drawn draining: nothing to update.
    LaunchedEffect(draining, drainFromMs, drainToMs, isAmbientMode) {
        if (isAmbientMode || !draining) return@LaunchedEffect
        while (drainToMs > PhoneClock.nowMs()) {
            bandFill.floatValue = fillNow()
            // A moment past the turn, as the clock's figures (rememberSecond).
            delay(PhoneClock.msToNextSecond(drainToMs) + TURN_SLACK_MS)
            withFrameMillis { }
        }
        bandFill.floatValue = 0f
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
    // once a minute, so its timers show their minutes and no seconds (27:--).
    val dim = isAmbientMode
    val shown = { timer: String -> if (dim) timer.replaceAfterLast(':', "--") else timer }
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
                    lifting -> shown(deriveLiftingTimer(data, now))
                    resting -> shown(restTimer.text)
                    else -> ""
                },
            stageColor = if (dim) WearPalette.Ground else stageColor,
            // A rest or a timed set drains to the stage colour, darkened.
            trackColor =
                when {
                    dim -> WearPalette.Ground
                    draining -> lerp(stageColor, WearPalette.Ground, 0.6f)
                    else -> stageColor
                },
            bandInk =
                when {
                    dim -> WearPalette.AmbientText
                    lifting -> WearPalette.OnDark
                    else -> WearPalette.OnDark
                },
            bandFill = if (draining && !dim) drainingFill else FULL_BAND,
            exercise = told?.title ?: card.exerciseName,
            position = if (told != null) "" else card.setLine,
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
            // A set held for its reps is drawn as it was done: short of
            // them, in the effort colour.
            repState =
                (justDone?.set?.setId ?: question?.setId)
                    ?.let { held -> data.circlesList.firstOrNull { it.setId == held }?.state }
                    ?: inHand?.state
                    ?: Wearable.WearCircleState.WEAR_CIRCLE_STATE_PENDING,
            bpm = latestBpm,
            // Dimmed, when rest ends in place of a ticking length.
            elapsed = shown(elapsedText),
            clock = java.text.SimpleDateFormat("H:mm", java.util.Locale.getDefault()).format(java.util.Date(nowTick)),
            hasPlates = card.platesText.isNotEmpty(),
            plates = card.platesList,
            // A question about the set just done comes first: its answers
            // in the weight row's place, even when the set up next waits on the
            // phone (an older phone sends that one's card).
            firstTimeText = told?.text ?: if (question != null) "" else card.firstTimeText,
            answers = question?.answersList?.filter { it.answer in WORDED } ?: emptyList(),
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
                // A rep off at each tap, as fast as they come: not held for
                // the phone's answer to the last, as the phone's own aren't.
                question != null -> {
                    oneLess?.let { onAnswer(question.setId, it.answer)?.let { DoubleKnock.play(view.context) } }
                }

                justDone != null -> {
                    tapRep(justDone)
                }

                card.firstTime -> {
                    Unit
                }

                inHand != null -> {
                    tapSet(inHand)
                }

                else -> {
                    primary?.let(fire)
                }
            }
        },
        onWeight = { showPlates = true },
        onAnswer = answer,
    )
}

/** The answers that are words, buttons of their own; one less is the rep circle's. */
private val WORDED =
    setOf(
        Wearable.QuickAnswer.QUICK_ANSWER_EASY,
        Wearable.QuickAnswer.QUICK_ANSWER_PERFECT,
        Wearable.QuickAnswer.QUICK_ANSWER_HARD,
    )

private val FULL_BAND: () -> Float = { 1f }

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
    // Now from the first frame of a new origin, not the last one's last turn.
    var now by remember(originMs, ticking, redraw) { mutableLongStateOf(PhoneClock.nowMs()) }
    LaunchedEffect(originMs, ticking, redraw) {
        while (ticking && originMs > 0L) {
            // A moment past the turn, so the count has already changed.
            delay(PhoneClock.msToNextSecond(originMs) + TURN_SLACK_MS)
            now = PhoneClock.nowMs()
        }
    }
    return now
}

private const val TURN_SLACK_MS = 5L

/**
 * Keeps the face lit while there is something to look at or tap: a while
 * after each step of the workout and each look at the watch, the end of a
 * rest, a timed set, a question. Otherwise the watch dims it as it does any
 * app (the same face, always on), and a turn of the wrist lights it again.
 * A lit screen is most of what a workout costs the battery.
 */
@Composable
private fun KeepLit(
    snapshot: Wearable.WearWorkoutSnapshot?,
    isAmbientMode: Boolean,
    set: (Boolean) -> Unit,
) {
    val timed = snapshot != null && snapshot.liftingStartedAtMs > 0L && snapshot.liftingTargetSeconds > 0
    val asking = snapshot?.hasQuestion() == true
    LaunchedEffect(
        snapshot?.workoutId,
        snapshot?.state,
        snapshot?.liftingStartedAtMs,
        snapshot?.restUntilMs,
        asking,
        isAmbientMode,
    ) {
        if (snapshot == null || isAmbientMode) {
            set(false)
            return@LaunchedEffect
        }
        set(true)
        if (snapshot.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_LIFTING && timed) {
            delay(snapshot.liftingStartedAtMs + snapshot.liftingTargetSeconds * 1000L - PhoneClock.nowMs())
        }
        delay(if (asking) ASKING_LIT_MS else LOOK_MS)
        val restLeftMs = snapshot.restUntilMs - PhoneClock.nowMs()
        if (restLeftMs > 0L) {
            if (restLeftMs > REST_END_MS) {
                set(false)
                delay(restLeftMs - REST_END_MS)
                set(true)
            }
            delay(REST_END_MS + LOOK_MS)
        }
        set(false)
    }
}

private const val LOOK_MS = 15_000L
private const val ASKING_LIT_MS = 45_000L
private const val REST_END_MS = 10_000L
