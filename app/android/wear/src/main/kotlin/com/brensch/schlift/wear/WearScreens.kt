package com.brensch.schlift.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.snapping.SnapPosition
import androidx.compose.foundation.gestures.snapping.rememberSnapFlingBehavior
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.Text
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import workout.v1.Wearable
import kotlin.math.sqrt

// The watch face, one layout for every state: the phone's status box stacked
// for the wrist, panels split by thin lines. Colours and fonts are the phone app's
// (app/lib/theme/schlift_spec.dart). The watch lays out strings the phone
// rendered; it never derives text from the workout.

/** Everything the face prints: the phone's status box, stacked for the wrist. */
internal data class WearFace(
    // The exercise in hand's sets, as the phone's circles; a tap on one taps it.
    val circles: List<Wearable.WearSetCircle>,
    val label: String,
    // The phone's "up next" chip, when you lift next in a session; else empty.
    val upNext: String,
    // Whose turn it is, as their emoji.
    val upNextEmoji: String = "",
    // Empty: no timer (ready).
    val timer: String,
    // The band is [stageColor] over [trackColor], filled to [bandFill]: rest
    // drains it. Read only while drawing, so the drain redraws the band alone.
    val stageColor: Color,
    val trackColor: Color,
    val bandInk: Color,
    val bandFill: () -> Float,
    val exercise: String,
    val position: String,
    val weight: String,
    val unit: String,
    val reps: String,
    /** What a tap on the reps does, for the screen reader: Start, Done. */
    val repsAction: String,
    // How the rep circle looks: the set it stands for, as its circle does.
    val repState: Wearable.WearCircleState,
    // A paced set's: how far up the circle of the set being lifted is full,
    // through each rep; null for one just full.
    val repFill: Float? = null,
    val bpm: Float?,
    val elapsed: String,
    val clock: String,
    val hasPlates: Boolean,
    // The plates for one side, heaviest first: drawn beside the weight.
    val plates: List<Wearable.WearPlate> = emptyList(),
    // A first-time set: this in place of weight × reps, and no set taps.
    val firstTimeText: String,
    // A set just done that asks how it went: its Easy and Hard in place of
    // the weight (the band says the question; the rep circle stays).
    val answers: List<Wearable.WearAnswer> = emptyList(),
    // Just done with no question: the share of the tap window left, which
    // the circle's orange ring counts down; null for no ring.
    val ring: (() -> Float)? = null,
)

// The face's rows, top to bottom, as fractions of the face. The sets sit as
// high, and the bottom line as low, as what is in them fits on the face; the
// rows between share what is left.
private const val BAND_ROW = 0.165f
private const val LINE_ROW = 0.085f
private const val WEIGHT_ROW = 0.28f

/** How far down their line digits reach: they have no tails. */
private const val DIGITS_REACH = 0.79f

/** Kept between what is drawn and a round face's rim. */
internal val RIM = 3.dp

/**
 * Where each row starts and how tall it is, on a face [d] across: [sets]
 * circles in the top row, the times [timesWidth] wide and the heart rate under
 * them [beatWidth], each a line [statsLine] tall, a line of text elsewhere
 * [line] tall.
 */
private class FaceRows(
    d: Dp,
    round: Boolean,
    sets: Int,
    line: Dp,
    statsLine: Dp,
    timesWidth: Dp,
    beatWidth: Dp,
) {
    val circlesHeight: Dp
    val bandTop: Dp
    val bandHeight: Dp
    val lineTop: Dp
    val lineHeight: Dp
    val weightTop: Dp
    val weightHeight: Dp
    val statsTop: Dp
    val statsHeight = statsLine * 0.94f

    /** Whether every row has the room it wants, the bottom lines this big. */
    val roomy: Boolean

    init {
        val r = d / 2
        // The outermost circle just clears the rim.
        val circle = d * CIRCLE / 2
        val aside = d * CIRCLES_PITCH * (minOf(sets, CIRCLES_SHOWN) - 1).coerceAtLeast(0) / 2
        val middle = if (round) r - chord(r - circle - RIM, aside) else circle + RIM
        circlesHeight = middle + circle + RIM
        bandTop = circlesHeight + RULE
        // The digits of the heart rate, and of the times above it, just clear
        // the rim.
        val lowest = { width: Dp -> (if (round) r + chord(r - RIM, width / 2) else d - RIM) - statsLine * DIGITS_REACH }
        val timesTop = minOf(lowest(timesWidth), lowest(beatWidth) - RULE - statsHeight)
        val leastBand = d * BAND_ROW
        val leastLine = maxOf(d * LINE_ROW, line)
        val above = bandTop + leastBand + leastLine + RULE * 2
        statsTop = maxOf(timesTop, above + TouchTarget + RULE)
        // The weight row is as tall as the rep circle wants; past that the
        // band and the exercise's line share the rest.
        val between = statsTop - RULE - above
        weightHeight = minOf(between, maxOf(d * WEIGHT_ROW, TouchTarget))
        val spare = between - weightHeight
        roomy = between >= d * WEIGHT_ROW
        bandHeight = leastBand + spare * 0.6f
        lineHeight = leastLine + spare * 0.4f
        lineTop = bandTop + bandHeight + RULE
        weightTop = lineTop + lineHeight + RULE
    }
}

/** How far from the middle of a circle of [radius] its edge is, [aside] from the middle. */
internal fun chord(
    radius: Dp,
    aside: Dp,
): Dp = sqrt((radius.value * radius.value - aside.value * aside.value).coerceAtLeast(0f)).dp

private val RULE = 1.dp

/**
 * The face: the set circles, the band (who, the stage, its clock), the
 * exercise, the weight × reps (asked how a set went, its answers × reps),
 * workout length | time, then the heart rate. A tap
 * on a circle runs [onTapSet] with its set; on the rep circle, [onRep]; on the
 * weight, with plates to show, [onWeight]. On a first-time set the weight row
 * says to open the phone and no circle can be tapped. Rows sit from the top
 * down, each kept inside a round face's chord.
 */
@Composable
internal fun FaceScreen(
    face: WearFace,
    colors: FaceColors,
    enabled: Boolean,
    onTapSet: (Wearable.WearSetCircle) -> Unit,
    onRep: () -> Unit,
    onWeight: () -> Unit,
    onAnswer: (Wearable.QuickAnswer) -> Unit = {},
) {
    CompositionLocalProvider(LocalFaceColors provides colors) {
        Face(face, enabled, onTapSet, onRep, onWeight, onAnswer)
    }
}

@Composable
private fun Face(
    face: WearFace,
    enabled: Boolean,
    onTapSet: (Wearable.WearSetCircle) -> Unit,
    onRep: () -> Unit,
    onWeight: () -> Unit,
    onAnswer: (Wearable.QuickAnswer) -> Unit,
) {
    val c = LocalFaceColors.current
    val round = LocalConfiguration.current.isScreenRound
    BoxWithConstraints(
        modifier =
            Modifier
                .fillMaxSize()
                .background(c.ground),
    ) {
        val d = minOf(maxWidth, maxHeight)
        val density = LocalDensity.current
        val timesChars = face.elapsed.length + face.clock.length
        // The bottom lines' text is as big as leaves the other rows their
        // room: bigger, it is wider too, so it sits higher on a round face.
        val (stats, rows) =
            remember(d, round, face.circles.size, timesChars, density) {
                fun rowsAt(sp: Float) =
                    with(density) { sp.sp.toDp() * MONO_ADVANCE }.let { digit ->
                        FaceRows(
                            d = d,
                            round = round,
                            sets = face.circles.size,
                            line = MIN_SP.sp.lineHeight(density),
                            statsLine = sp.sp.lineHeight(density),
                            timesWidth = digit * timesChars + TIMES_GAP,
                            beatWidth = digit * (BPM_CHARS + HEART),
                        )
                    }
                var sp = MIN_ASIDE_SP
                while (sp < MAX_STATS_SP && rowsAt(sp + STATS_STEP).roomy) sp += STATS_STEP
                sp.sp to rowsAt(sp)
            }
        // Inside the circle, a line of [size] text in the middle of a row.
        val textInset: @Composable (Dp, Dp, TextUnit) -> Dp = { top, height, size ->
            val half = size.lineHeight() * 0.4f
            roundInset(d, round, top + height / 2 - half, top + height / 2 + half)
        }
        Column(modifier = Modifier.fillMaxSize()) {
            SetRow(
                face = face,
                d = d,
                height = rows.circlesHeight,
                enabled = enabled && face.firstTimeText.isEmpty(),
                onTapSet = onTapSet,
            )
            Rule(c.hairline)
            Band(face = face, d = d, height = rows.bandHeight, inset = textInset(rows.bandTop, rows.bandHeight, (d * 0.107f).asText()))
            Rule(c.hairline)
            ExerciseLine(
                face = face,
                d = d,
                height = rows.lineHeight,
                inset = maxOf(textInset(rows.lineTop, rows.lineHeight, MIN_SP.sp), d * 0.045f),
            )
            Rule(c.hairline)
            if (face.answers.isNotEmpty()) {
                QuestionRow(
                    face = face,
                    d = d,
                    height = rows.weightHeight,
                    inset = roundInset(d, round, rows.weightTop + ANSWER_PAD, rows.weightTop + rows.weightHeight - ANSWER_PAD, 2.dp),
                    end = circleInset(d, round, rows.weightTop + rows.weightHeight / 2, rows.weightHeight),
                    enabled = enabled,
                    onRep = onRep,
                    onAnswer = onAnswer,
                )
            } else if (face.firstTimeText.isNotEmpty()) {
                FirstTimeRow(
                    text = face.firstTimeText,
                    d = d,
                    height = rows.weightHeight,
                    inset = textInset(rows.weightTop, rows.weightHeight, (d * 0.107f).asText()),
                )
            } else {
                WeightRow(
                    face = face,
                    d = d,
                    height = rows.weightHeight,
                    inset = textInset(rows.weightTop, rows.weightHeight, (d * 0.107f).asText()),
                    end = circleInset(d, round, rows.weightTop + rows.weightHeight / 2, rows.weightHeight),
                    enabled = enabled,
                    onRep = onRep,
                    onWeight = onWeight,
                )
            }
            Rule(c.hairline)
            Times(face = face, size = stats, height = rows.statsHeight)
            Rule(c.hairline)
            HeartRate(bpm = face.bpm, size = stats, height = rows.statsHeight)
        }
    }
}

/**
 * How far in from the right the rep circle's touch target starts, so that
 * the circle, its middle [middle] down the face, clears the rim.
 */
private fun circleInset(
    d: Dp,
    round: Boolean,
    middle: Dp,
    height: Dp,
): Dp {
    if (!round) return 4.dp
    val reach = (d / 2 - repCircle(d, height) / 2 - 4.dp).value
    val off = (middle - d / 2).value
    return d / 2 - sqrt((reach * reach - off * off).coerceAtLeast(0f)).dp - repCircle(d, height) / 2 - 2.dp
}

/**
 * The face's colours: the app's, or dimmed for always-on, where lines and text
 * are grey on black. The band is an outline in its colour; the sets' circles keep
 * theirs.
 */
internal data class FaceColors(
    val ground: Color,
    val hairline: Color,
    val rule: Color,
    val text: Color,
    val muted: Color,
    val dim: Boolean,
)

internal val LitColors =
    FaceColors(
        ground = WearPalette.Ground,
        hairline = WearPalette.Hairline,
        rule = WearPalette.Rule,
        text = WearPalette.Text,
        muted = WearPalette.Muted,
        dim = false,
    )

internal val DimColors =
    FaceColors(
        ground = WearPalette.Ground,
        hairline = WearPalette.AmbientLine,
        rule = WearPalette.AmbientLine,
        text = WearPalette.AmbientText,
        muted = WearPalette.AmbientText,
        dim = true,
    )

private val LocalFaceColors = staticCompositionLocalOf { LitColors }

/** How a set circle is drawn: the phone's SetCircle colours. */
private data class CircleLook(
    val fill: Color,
    val ring: Color,
    val ink: Color,
)

/** How far a circle's fill goes under its ring. */
private val SEAM = 1.dp

/**
 * What [content] draws of a circle, full in the look [full]; or, filling, in
 * the look [empty] and over it [full] as far up as [fill] says.
 */
@Composable
private fun Filling(
    fill: Float?,
    full: CircleLook,
    empty: CircleLook,
    content: @Composable (CircleLook) -> Unit,
) {
    if (fill == null) return content(full)
    content(empty)
    Box(
        modifier =
            Modifier.clearAndSetSemantics {}.drawWithContent {
                val seam = SEAM.toPx()
                clipRect(
                    left = -seam,
                    top = size.height * (1f - fill),
                    right = size.width + seam,
                    bottom = size.height + seam,
                ) { this@drawWithContent.drawContent() }
            },
    ) { content(full) }
}

/** How full a circle in [state] is: only the one being lifted fills. */
private fun WearFace.fillOf(state: Wearable.WearCircleState) =
    repFill.takeIf { state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING }

private fun circleLook(
    state: Wearable.WearCircleState,
    stage: Color,
    c: FaceColors,
): CircleLook =
    when (state) {
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT -> stageInk(stage).let { CircleLook(Color.Transparent, it, it) }
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING -> CircleLook(WearPalette.Lifting, WearPalette.Lifting, WearPalette.Ink)
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_FULL -> CircleLook(WearPalette.Text, WearPalette.Text, c.ground)
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_SHORT -> CircleLook(WearPalette.Effort, WearPalette.Effort, WearPalette.Ink)
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_ZERO -> CircleLook(Color.Transparent, WearPalette.Effort, WearPalette.Effort)
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_SKIPPED -> CircleLook(Color.Transparent, c.hairline, c.muted)
        else -> CircleLook(Color.Transparent, c.rule, c.muted)
    }

/** A circle with nothing in it but its number, in the [stage]'s colour. */
private fun outlined(
    stage: Color,
    c: FaceColors,
): CircleLook = circleLook(Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT, stage, c)

/** A set circle's state, which the face shows by its colour, in words. */
private fun saidState(state: Wearable.WearCircleState): String =
    when (state) {
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT -> WearCopy.SET_NEXT

        Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING -> WearCopy.SET_LIFTING

        Wearable.WearCircleState.WEAR_CIRCLE_STATE_FULL,
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_SHORT,
        Wearable.WearCircleState.WEAR_CIRCLE_STATE_ZERO,
        -> WearCopy.SET_DONE

        Wearable.WearCircleState.WEAR_CIRCLE_STATE_SKIPPED -> WearCopy.SET_SKIPPED

        else -> WearCopy.SET_TO_DO
    }

/** A stage's colour as a line or text on black: the resting blue is lifted to read. */
private fun stageInk(stage: Color): Color = if (stage == WearPalette.Resting) WearPalette.RestingInk else stage

// How many sets' circles show at once, close together as on the phone: as
// many as the top of a round face has room for.
private const val CIRCLES_SHOWN = 4
private const val CIRCLE = 0.134f
private const val CIRCLES_PITCH = 0.15f
private const val SCROLLED_MS = 800L
private val BAND_OUTLINE = 2.dp

/**
 * The exercise's sets, tappable unless a first time waits, scrolled to the
 * one in hand. While the row moves a bar over it says where in the sets it is.
 */
@Composable
private fun SetRow(
    face: WearFace,
    d: Dp,
    height: Dp,
    enabled: Boolean,
    onTapSet: (Wearable.WearSetCircle) -> Unit,
) {
    val c = LocalFaceColors.current
    val current =
        face.circles.indexOfFirst {
            it.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING ||
                it.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT
        }
    // One done set stays in view to the left of the one in hand. Another
    // lift's row starts there, and the row goes there in one step.
    val lift = face.circles.firstOrNull()?.setId
    val list = remember(lift) { LazyListState(firstVisibleItemIndex = (current - 1).coerceAtLeast(0)) }
    LaunchedEffect(list, current, face.circles.size) {
        if (current > 0) list.scrollToItem(current - 1)
    }
    val scrolls = face.circles.size > CIRCLES_SHOWN
    var moving by remember(list) { mutableStateOf(false) }
    LaunchedEffect(list) {
        snapshotFlow { list.isScrollInProgress }.collectLatest { now ->
            if (!now) delay(SCROLLED_MS)
            moving = now
        }
    }
    Box(modifier = Modifier.fillMaxWidth().height(height), contentAlignment = Alignment.TopCenter) {
        LazyRow(
            state = list,
            flingBehavior = rememberSnapFlingBehavior(list, SnapPosition.Start),
            modifier = Modifier.width(d * CIRCLES_PITCH * minOf(face.circles.size, CIRCLES_SHOWN)).fillMaxHeight(),
        ) {
            itemsIndexed(face.circles, key = { _, circle -> circle.setId }) { index, circle ->
                val said = WearCopy.SET_SAID.replace("{n}", "${index + 1}").replace("{reps}", circle.text)
                val look = circleLook(circle.state, face.stageColor, c)
                Box(
                    modifier =
                        Modifier
                            .size(width = d * CIRCLES_PITCH, height = height)
                            .clickable(enabled = enabled) { onTapSet(circle) }
                            .semantics(mergeDescendants = true) {
                                contentDescription = said
                                stateDescription = saidState(circle.state)
                            }
                            // Low in its target, where a round face is wider.
                            .padding(bottom = d * 0.013f),
                    contentAlignment = Alignment.BottomCenter,
                ) {
                    Filling(face.fillOf(circle.state), full = look, empty = outlined(face.stageColor, c)) { shown ->
                        Box(
                            modifier =
                                Modifier
                                    .size(d * CIRCLE * if (circle.warmup) 0.87f else 1f)
                                    .background(shown.fill, CircleShape)
                                    .border(
                                        width = if (circle.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT) 2.5.dp else 1.5.dp,
                                        color = shown.ring,
                                        shape = CircleShape,
                                    ).padding(horizontal = 2.dp),
                            contentAlignment = Alignment.Center,
                        ) {
                            FitText(text = circle.text, size = MIN_SP.sp, color = shown.ink, align = TextAlign.Center, min = MIN_ASIDE_SP)
                        }
                    }
                }
            }
        }
        if (scrolls && moving && !c.dim) {
            Box(
                modifier =
                    Modifier
                        .padding(top = d * 0.03f)
                        .size(width = d * 0.2f, height = 4.dp)
                        .background(c.hairline, CircleShape)
                        .drawBehind {
                            val shown = CIRCLES_SHOWN / face.circles.size.toFloat()
                            val past =
                                (list.firstVisibleItemIndex + list.firstVisibleItemScrollOffset / (d * CIRCLES_PITCH).toPx()) /
                                    face.circles.size
                            drawRoundRect(
                                c.text,
                                topLeft = Offset(size.width * past.coerceIn(0f, 1f - shown), 0f),
                                size = Size(size.width * shown, size.height),
                                cornerRadius = CornerRadius(size.height / 2),
                            )
                        },
            )
        }
    }
}

/**
 * The phone's status band: the stage, up next when it's you, its clock.
 * While resting the stage colour drains off it. Dimmed it is an outline and
 * its words in the stage's colour: a filled one lights too much of the screen.
 */
@Composable
private fun Band(
    face: WearFace,
    d: Dp,
    height: Dp,
    inset: Dp,
) {
    val dim = LocalFaceColors.current.dim
    val outline = stageInk(face.stageColor)
    val ink = if (dim) outline else face.bandInk
    Box(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(height)
                .background(if (dim) WearPalette.Ground else face.trackColor)
                .drawBehind {
                    if (dim) {
                        val line = BAND_OUTLINE.toPx()
                        drawRect(
                            color = outline,
                            topLeft = Offset(line / 2, line / 2),
                            size = Size(size.width - line, size.height - line),
                            style = Stroke(line),
                        )
                        return@drawBehind
                    }
                    val width = size.width * face.bandFill().coerceIn(0f, 1f)
                    val left = if (layoutDirection == LayoutDirection.Rtl) size.width - width else 0f
                    drawRect(face.stageColor, topLeft = Offset(left, 0f), size = Size(width, size.height))
                },
    ) {
        Row(modifier = Modifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            FitText(
                text = face.label,
                size = (height * 0.46f).asText(),
                color = ink,
                family = WearBodyFontFamily,
                align = TextAlign.Start,
                modifier = Modifier.weight(1f).padding(start = inset),
            )
            if (face.timer.isNotEmpty()) {
                FitText(
                    text = face.timer,
                    // The question's words come first.
                    size = (height * if (face.answers.isEmpty()) 0.72f else 0.5f).asText(),
                    color = ink,
                    modifier = Modifier.padding(start = 4.dp, end = inset),
                )
            }
        }
    }
}

/** The exercise and which set, and who lifts next in a session. */
@Composable
private fun ExerciseLine(
    face: WearFace,
    d: Dp,
    height: Dp,
    inset: Dp,
) {
    val c = LocalFaceColors.current
    Row(
        modifier = Modifier.fillMaxWidth().height(height).padding(horizontal = inset),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // The set goes before the lift's name is cut to a few letters: the
        // circles say which it is.
        val em = with(LocalDensity.current) { MIN_SP.sp.toDp() } * BODY_ADVANCE
        val next = if (face.upNext.isEmpty()) 0.dp else em * (face.upNext.length + 5)
        val left = d - inset * 2 - next - em * (face.position.length + 3)
        val showsPosition = face.position.isNotEmpty() && left >= em * minOf(face.exercise.length, NAME_LETTERS)
        Row(modifier = Modifier.weight(1f)) {
            FitText(
                text = face.exercise,
                size = MIN_SP.sp,
                color = c.muted,
                weight = FontWeight.Medium,
                family = WearBodyFontFamily,
                align = TextAlign.Start,
                modifier = Modifier.weight(1f, fill = false),
            )
            if (showsPosition) {
                Text(
                    text = if (face.exercise.isEmpty()) face.position else " · ${face.position}",
                    color = c.muted,
                    fontSize = MIN_SP.sp,
                    maxLines = 1,
                )
            }
        }
        // In a session: who lifts next, hard right. "Next" and their emoji.
        if (face.upNext.isNotEmpty()) {
            Text(
                text = face.upNext,
                color = c.text,
                fontSize = MIN_SP.sp,
                fontWeight = FontWeight.Bold,
                fontFamily = WearBodyFontFamily,
                maxLines = 1,
                modifier = Modifier.padding(start = 4.dp),
            )
            if (face.upNextEmoji.isNotEmpty()) {
                Text(
                    text = face.upNextEmoji,
                    fontSize = MIN_SP.sp,
                    maxLines = 1,
                    modifier = Modifier.padding(start = 3.dp),
                )
            }
        }
    }
}

// How wide a letter is, in text sizes: DM Sans's on average, DM Mono's each.
private const val BODY_ADVANCE = 0.48f
internal const val MONO_ADVANCE = 0.6f

// A lift's name keeps this many letters beside which set it is.
private const val NAME_LETTERS = 9

/** A first-time set's weight row: the answer is on the phone. Not tappable. */
@Composable
private fun FirstTimeRow(
    text: String,
    d: Dp,
    height: Dp,
    inset: Dp,
) {
    val c = LocalFaceColors.current
    Box(
        modifier = Modifier.fillMaxWidth().height(height).padding(horizontal = inset),
        contentAlignment = Alignment.CenterStart,
    ) {
        FitText(
            text = text,
            size = (d * 0.107f).asText(),
            color = c.text,
            family = WearBodyFontFamily,
            align = TextAlign.Start,
            lines = 2,
            wrapLast = true,
        )
    }
}

private val ANSWER_PAD = 5.dp

/**
 * Asking how the set went: Easy, Perfect and Hard where the weight is, then
 * the rep circle (a tap is a rep off). Each answer is tapped anywhere in its
 * share of the row, the gaps round it too.
 */
@Composable
private fun QuestionRow(
    face: WearFace,
    d: Dp,
    height: Dp,
    inset: Dp,
    end: Dp,
    enabled: Boolean,
    onRep: () -> Unit,
    onAnswer: (Wearable.QuickAnswer) -> Unit,
) {
    Row(
        modifier = Modifier.fillMaxWidth().height(height).padding(start = inset, end = end),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        for (answer in face.answers) {
            Box(
                modifier =
                    Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .clickable(enabled = enabled) { onAnswer(answer.answer) }
                        .padding(horizontal = 1.5.dp, vertical = ANSWER_PAD)
                        .clip(RoundedCornerShape(d * 0.03f))
                        .background(WearPalette.Ready),
                contentAlignment = Alignment.Center,
            ) {
                FitText(
                    text = answer.label,
                    size = (d * 0.1f).asText(),
                    color = WearPalette.OnDark,
                    family = WearBodyFontFamily,
                    align = TextAlign.Center,
                )
            }
        }
        RepCircle(face, repCircle(d, height), enabled, onRep)
    }
}

/** The weight (tap it for the plates) × the reps, in the set's circle. */
@Composable
private fun WeightRow(
    face: WearFace,
    d: Dp,
    height: Dp,
    inset: Dp,
    end: Dp,
    enabled: Boolean,
    onRep: () -> Unit,
    onWeight: () -> Unit,
) {
    val c = LocalFaceColors.current
    // The weight's touch lights the panel green from the face's edge to the ×.
    val press = remember { MutableInteractionSource() }
    val pressed by press.collectIsPressedAsState()
    // The bar is drawn when the weight keeps a size to be read at beside it.
    val density = LocalDensity.current
    val bar = height * 0.55f
    val unit = d * 0.06f
    val words =
        with(density) {
            WEIGHT_MIN_SP.sp.toDp() * MONO_ADVANCE * face.weight.length +
                unit.asText().toDp() * MONO_ADVANCE * (face.unit.length + 0.4f)
        }
    val times = with(density) { (d * 0.067f).asText().toDp() } * MONO_ADVANCE + d * 0.02f
    val showsBar =
        face.plates.isNotEmpty() &&
            inset + halfBarWidth(face.plates, bar) + d * 0.02f + words + times + repCircle(d, height) + 4.dp + end <= d
    Row(
        modifier = Modifier.fillMaxWidth().height(height).padding(end = end),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Row(
            modifier =
                Modifier
                    .weight(1f)
                    .fillMaxHeight()
                    .background(if (pressed) WearPalette.Lifting else Color.Transparent)
                    .clickable(
                        interactionSource = press,
                        indication = null,
                        enabled = face.hasPlates && !c.dim,
                        onClickLabel = WearCopy.SHOW_PLATES,
                        onClick = onWeight,
                    ).padding(start = if (showsBar) 0.dp else inset),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            // The end of the bar as it is loaded, as the phone draws it: the
            // bar comes in from the face's edge, the plates step down from
            // the heaviest, then the weight they add up to.
            if (showsBar) {
                HalfBar(plates = face.plates, height = bar, lead = inset)
                Spacer(modifier = Modifier.width(d * 0.02f))
            }
            // The number and its unit share a baseline, in a row of their
            // own: that row is what sits in the middle of the panel, beside
            // the plates.
            Row(modifier = Modifier.weight(1f, fill = false)) {
                FitText(
                    text = face.weight,
                    size = (height * 0.7f).asText(),
                    color = c.text,
                    align = TextAlign.Start,
                    modifier = Modifier.weight(1f, fill = false).alignByBaseline(),
                )
                if (face.unit.isNotEmpty()) {
                    Text(
                        text = face.unit,
                        color = c.text,
                        fontSize = unit.asText(),
                        fontWeight = FontWeight.Bold,
                        fontFamily = WearMonoFontFamily,
                        maxLines = 1,
                        modifier = Modifier.padding(start = 3.dp).alignByBaseline(),
                    )
                }
            }
        }
        Text(
            text = "×",
            color = c.text,
            fontSize = (d * 0.067f).asText(),
            fontWeight = FontWeight.Bold,
            fontFamily = WearMonoFontFamily,
            modifier = Modifier.padding(horizontal = d * 0.01f),
        )
        RepCircle(face, repCircle(d, height), enabled, onRep)
    }
}

// What the weight shrinks to before the bar beside it goes.
private const val WEIGHT_MIN_SP = 16f

/** The rep circle in a row [height] tall: as big as the row, less a rim, up to where the weight needs the room. */
private fun repCircle(
    d: Dp,
    height: Dp,
): Dp = minOf(height - 4.dp, d * 0.26f)

/**
 * The reps in the circle of the set in hand. Held, the set just done, as the
 * phone's banner circle draws it: full, or short of its reps once one is
 * tapped off.
 */
@Composable
private fun RepCircle(
    face: WearFace,
    across: Dp,
    enabled: Boolean,
    onRep: () -> Unit,
) {
    val c = LocalFaceColors.current
    val look = circleLook(face.repState, face.stageColor, c)
    Box(
        modifier =
            Modifier
                .size(across + 4.dp)
                .clip(CircleShape)
                .clickable(enabled = enabled, onClickLabel = face.repsAction.ifEmpty { null }, onClick = onRep),
        contentAlignment = Alignment.Center,
    ) {
        Box(
            modifier =
                Modifier
                    .size(across)
                    .drawWithContent {
                        drawContent()
                        // The tap window, an orange ring over the circle's
                        // edge running down, as the phone's.
                        val left = face.ring?.invoke() ?: 0f
                        if (left > 0f) {
                            val stroke = size.minDimension * 0.08f
                            drawArc(
                                color = WearPalette.Ready,
                                startAngle = -90f,
                                sweepAngle = 360f * left.coerceIn(0f, 1f),
                                useCenter = false,
                                topLeft = Offset(stroke / 2, stroke / 2),
                                size = Size(size.width - stroke, size.height - stroke),
                                style = Stroke(width = stroke),
                            )
                        }
                    }.clip(CircleShape)
                    .background(look.ring),
            contentAlignment = Alignment.Center,
        ) {
            Filling(face.fillOf(face.repState), full = look, empty = outlined(face.stageColor, c)) { shown ->
                Box(
                    modifier =
                        Modifier
                            .size(across * 0.86f)
                            .drawBehind {
                                val filled = shown.fill != Color.Transparent
                                // A little onto the ring, so no line shows between them.
                                val over = if (filled) SEAM.toPx() else 0f
                                drawCircle(if (filled) shown.fill else c.ground, radius = size.minDimension / 2 + over)
                            },
                    contentAlignment = Alignment.Center,
                ) {
                    FitText(text = face.reps, size = (across * 0.6f).asText(), color = shown.ink, align = TextAlign.Center)
                }
            }
        }
    }
}

// The heart and the space after it, in digits.
private const val HEART = 1.2f
private const val BPM_CHARS = 3
private const val STATS_STEP = 0.25f

/** More than any watch has room for: only so the search for a size ends. */
private const val MAX_STATS_SP = 24f

// Between the workout's length and the time, for the line there.
private val TIMES_GAP = 9.dp

/** Workout length | the time. */
@Composable
private fun Times(
    face: WearFace,
    size: TextUnit,
    height: Dp,
) {
    val c = LocalFaceColors.current
    Row(
        modifier = Modifier.fillMaxWidth().height(height),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        FitText(text = face.elapsed, size = size, color = c.muted, min = size.value)
        if (face.elapsed.isNotEmpty()) {
            Box(
                modifier =
                    Modifier
                        .padding(horizontal = TIMES_GAP / 2)
                        .width(1.dp)
                        .fillMaxHeight()
                        .background(c.hairline),
            )
        }
        FitText(text = face.clock, size = size, color = c.muted, min = size.value)
    }
}

/** The heart rate, in the middle of the narrow foot of a round face. */
@Composable
private fun HeartRate(
    bpm: Float?,
    size: TextUnit,
    height: Dp,
) {
    val c = LocalFaceColors.current
    val ink = if (c.dim) c.muted else heartRateColor(bpm)
    val digit = with(LocalDensity.current) { size.toDp() } * MONO_ADVANCE
    Row(
        modifier = Modifier.fillMaxWidth().height(height),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // A drawn heart: a "♥" character falls back to the emoji font.
        Icon(
            imageVector = Icons.Filled.Favorite,
            contentDescription = WearCopy.HEART_RATE,
            tint = ink,
            modifier = Modifier.size(digit * HEART),
        )
        FitText(text = bpm?.let { "${it.toInt()}" } ?: "--", size = size, color = ink, min = size.value)
    }
}

/** Heart rate in the app's colours: easy green, working amber, hard orange, max magenta. */
private fun heartRateColor(bpm: Float?): Color {
    if (bpm == null || bpm <= 0f) return WearPalette.Muted
    return when {
        bpm < 110f -> WearPalette.ReadyInk
        bpm < 140f -> WearPalette.Effort
        bpm < 165f -> WearPalette.LiftingInk
        else -> WearPalette.MaxInk
    }
}
