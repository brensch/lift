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
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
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
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val nowTick by produceState(
        initialValue = System.currentTimeMillis(),
        isAmbientMode,
        snapshot?.workoutStartedAtMs,
        snapshot?.restUntilMs,
        snapshot?.liftingStartedAtMs,
        ambientUpdates,
    ) {
        // Only while on screen: behind another app nothing is drawn, and
        // nothing should wake the watch for it.
        lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            while (true) {
                value = System.currentTimeMillis()
                val turn = if (isAmbientMode) snapshot?.let { msToNextMinute(it, PhoneClock.nowMs()) } else null
                // A moment past the turn, so the timer has already changed.
                if (turn != null) waitAwake(context, turn + TURN_SLACK_MS) else delay(msToClockMinute() + TURN_SLACK_MS)
            }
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
// phone answers it or it is given up on. Meanwhile the face shows what the phone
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
    val notSent by WearDataRepository.notSent.collectAsState()
    LaunchedEffect(waitingFor, notSent == waitingFor) {
        val id = waitingFor ?: return@LaunchedEffect
        // Sent, it will be answered; and if that is lost, asked for. Going back
        // sooner drew the old face and then, the answer in, the new one again.
        if (notSent != id) {
            var waited = 0L
            // With nothing new shown the buttons only wait: not for long.
            val giveUpAt = if (taps.showsAhead) SHOWN_TIMEOUT_MS else PENDING_TIMEOUT_MS
            for (at in ASK_AFTER_MS.filter { it < giveUpAt }) {
                delay(at - waited)
                waited = at
                runCatching { WearTransport.requestSnapshot(view.context.applicationContext) }
            }
            delay(giveUpAt - waited)
        }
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
        val atMs = PhoneClock.nowMs()
        if (action.type != Wearable.WearActionType.WEAR_ACTION_TYPE_COMPLETE_SET || !tappedTooSoon(data, atMs)) {
            take(confirmed.afterTap(action.setId, atMs)) { onAction(action) }
        }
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
            circle.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING && tappedTooSoon(data, PhoneClock.nowMs()) -> Unit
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
    val now = rememberSecond(origin, !isAmbientMode, nowTick, Pace.of(data))
    val latestBpm = remember(now) { WearDataRepository.bpmNow() }
    val restTimer = deriveRestTimer(data, now)
    // Of the tick, not of whenever this is drawn again between two.
    val turn = remember(now, origin, isAmbientMode) { if (origin > 0L && !isAmbientMode) PhoneClock.turnMs(origin) else now }
    val elapsedText = deriveElapsedText(data, turn)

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
            enabled = !isActionPending && !isAmbientMode,
            dim = isAmbientMode,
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
    // restUntilMs, and as a timed or a paced set does, from its start to its
    // end: a step each second, in the frame its clock's figures turn.
    val setEnd = if (lifting) setEndMs(data) else 0L
    val pace = if (lifting) Pace.of(data) else null
    val (drainFromMs, drainToMs) =
        when {
            resting && !yapping -> data.lastSetEndedAtMs to data.restUntilMs
            setEnd > 0L -> data.liftingStartedAtMs to setEnd
            else -> 0L to 0L
        }
    val draining = drainFromMs in 1 until drainToMs
    val left = if (draining) ((drainToMs - now).toFloat() / (drainToMs - drainFromMs)).coerceIn(0f, 1f) else 1f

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
    // Dimmed (always-on), the same face, all but the band and the circles in
    // grey on black. It is redrawn about
    // once a minute, so its timers show their minutes and no seconds (27:--).
    val dim = isAmbientMode
    val shown = { timer: String -> if (dim) dimmedTimer(timer) else timer }
    // A timed set's circle counts up the seconds got, a paced one's its count-in
    // and then its reps; dimmed, it can't keep count, and says the target.
    val got = if (dim || !lifting) null else countText(data, now)
    // Not a rep yet: its circle is an outline until the first.
    val countingIn = !dim && pace != null && pace.countIn(now) > 0
    // It fills through each rep, a step in the frame its clock turns.
    val repFill = if (dim) null else pace?.fill(now)
    val face =
        WearFace(
            circles =
                if (got == null) {
                    data.circlesList
                } else {
                    data.circlesList.map {
                        if (it.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING) it.toBuilder().setText(got).build() else it
                    }
                },
            upNext = data.upNextText,
            upNextEmoji = data.upNextEmoji,
            label =
                when {
                    question != null -> question.title
                    pace != null -> if (countingIn) WearCopy.GET_READY else WearCopy.LIFTING
                    yapping -> card.yappingLabel.ifEmpty { card.stateLabel }
                    else -> card.stateLabel
                },
            timer =
                when {
                    lifting -> shown(deriveLiftingTimer(data, now))
                    resting -> shown(restTimer.text)
                    else -> ""
                },
            stageColor = stageColor,
            // A rest or a timed set drains to the stage colour, darkened.
            trackColor = if (draining) lerp(stageColor, WearPalette.Ground, 0.6f) else stageColor,
            bandInk = WearPalette.OnDark,
            bandFill = if (draining) ({ left }) else FULL_BAND,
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
                        ?.label ?: got ?: card.repsText,
            repsAction = primary?.label.orEmpty(),
            repFill = repFill,
            // A set held for its reps is drawn as it was done: short of
            // them, in the effort colour.
            repState =
                (justDone?.set?.setId ?: question?.setId)
                    ?.let { held -> data.circlesList.firstOrNull { it.setId == held }?.state }
                    ?: Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT.takeIf { countingIn }
                    ?: inHand?.state
                    ?: Wearable.WearCircleState.WEAR_CIRCLE_STATE_PENDING,
            bpm = latestBpm,
            // Dimmed, when rest ends in place of a ticking length.
            elapsed = shown(elapsedText),
            clock =
                remember(nowTick) {
                    // 12 or 24 hours, as the watch's own clock.
                    val pattern =
                        if (android.text.format.DateFormat
                                .is24HourFormat(view.context)
                        ) {
                            "H:mm"
                        } else {
                            "h:mm"
                        }
                    java.text.SimpleDateFormat(pattern, java.util.Locale.getDefault()).format(java.util.Date(nowTick))
                },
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
private const val PENDING_TIMEOUT_MS = 2_000L

/** One whose face is already shown waits longer. */
private const val SHOWN_TIMEOUT_MS = 15_000L

/** When the phone is asked for a tap's answer that hasn't come, after the tap. */
private val ASK_AFTER_MS = listOf(1_000L, 2_500L, 5_000L, 9_000L)

/**
 * Now on the phone's clock, updated each time a readout counted from
 * [originMs] turns over a second (see [PhoneClock.msToNextSecond]); while
 * not [ticking] (dimmed, or no origin), only when [redraw] changes. At a
 * [pace], at each rep too.
 */
@Composable
private fun rememberSecond(
    originMs: Long,
    ticking: Boolean,
    redraw: Long,
    pace: Pace? = null,
): Long {
    // Now from the first frame of a new origin, not the last one's last turn.
    var now by remember(originMs, ticking, redraw) { mutableLongStateOf(PhoneClock.nowMs()) }
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    LaunchedEffect(originMs, ticking, redraw, pace) {
        if (!ticking || originMs <= 0L) return@LaunchedEffect
        lifecycle.repeatOnLifecycle(Lifecycle.State.STARTED) {
            now = PhoneClock.nowMs()
            while (true) {
                // A moment past the turn, so the count has already changed.
                val turn = PhoneClock.msToNextSecond(originMs)
                val rep = pace?.nextMs(now)?.let { it - PhoneClock.nowMs() }
                delay((if (rep == null) turn else minOf(turn, rep)).coerceAtLeast(0L) + TURN_SLACK_MS)
                now = PhoneClock.nowMs()
            }
        }
    }
    return now
}

private const val TURN_SLACK_MS = 5L

/**
 * Keeps the face lit while there is something to look at or tap: a while
 * after each step of the workout, the end of a rest, a timed set, a question.
 * Otherwise the watch dims it as it does any app (the same face, always on),
 * and a turn of the wrist lights it again for as long as the watch gives any
 * app: an arm moved by a lift costs no more than that.
 * A lit screen is most of what a workout costs the battery.
 */
@Composable
private fun KeepLit(
    snapshot: Wearable.WearWorkoutSnapshot?,
    isAmbientMode: Boolean,
    set: (Boolean) -> Unit,
) {
    val timed =
        snapshot?.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_LIFTING &&
            snapshot.liftingStartedAtMs > 0L &&
            snapshot.liftingTargetSeconds > 0
    val asking = snapshot?.hasQuestion() == true
    val step = listOf(snapshot?.workoutId, snapshot?.state, snapshot?.liftingStartedAtMs, snapshot?.restUntilMs, asking)
    // The step it was last lit for: the next look at it is only a look.
    var litFor by remember { mutableStateOf<List<Any?>?>(null) }
    LaunchedEffect(step, isAmbientMode) {
        if (snapshot == null || isAmbientMode) {
            set(false)
            return@LaunchedEffect
        }
        if (timed) {
            set(true)
            delay(snapshot.liftingStartedAtMs + snapshot.liftingTargetSeconds * 1000L - PhoneClock.nowMs())
        }
        if (timed || litFor != step) {
            litFor = step
            set(true)
            delay(if (asking) ASKING_LIT_MS else LOOK_MS)
        }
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
