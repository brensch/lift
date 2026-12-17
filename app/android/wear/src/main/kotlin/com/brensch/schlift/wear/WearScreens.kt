package com.brensch.schlift.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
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
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Favorite
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.Text
import workout.v1.Wearable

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
    // How the rep circle looks: the set it stands for, as its circle does.
    val repState: Wearable.WearCircleState,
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
    // The rep circle is a set just done the phone's banner holds (asked
    // about, or a moment to tap reps off): drawn done, a tap a rep off.
    val held: Boolean = false,
    // Just done with no question: the share of the tap window left, which
    // the circle's orange ring counts down; null for no ring.
    val ring: (() -> Float)? = null,
)

// The face's rows, top to bottom, as fractions of the face.
private const val TOP_ROW = 0.10f
private const val SQUARE_TOP_ROW = 0.03f
private const val CIRCLES_ROW = 0.18f
private const val BAND_ROW = 0.18f
private const val LINE_ROW = 0.10f
private const val WEIGHT_ROW = 0.225f
private const val STATS_ROW = 0.11f

/**
 * The face: the set circles, the band (who, the stage, its clock), the
 * exercise, the weight × reps, then heart rate | workout length | time. A tap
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
        val top = if (round) TOP_ROW else SQUARE_TOP_ROW
        val bandTop = top + CIRCLES_ROW
        val lineTop = bandTop + BAND_ROW
        val weightTop = lineTop + LINE_ROW
        val statsTop = weightTop + WEIGHT_ROW
        // Text rows keep at least the phone box's side margin.
        val side = d * 0.067f
        Column(modifier = Modifier.fillMaxSize()) {
            Spacer(modifier = Modifier.height(d * top))
            SetRow(
                face = face,
                d = d,
                inset = roundInset(d, round, top + 0.03f, top + CIRCLES_ROW - 0.03f),
                enabled = enabled && face.firstTimeText.isEmpty(),
                onTapSet = onTapSet,
            )
            Rule(c.hairline)
            Band(face = face, d = d, inset = roundInset(d, round, bandTop, bandTop + BAND_ROW))
            Rule(c.hairline)
            Box(
                modifier =
                    Modifier
                        .fillMaxWidth()
                        .height(d * LINE_ROW)
                        .background(c.panel)
                        .padding(horizontal = maxOf(roundInset(d, round, lineTop, lineTop + LINE_ROW), side)),
                contentAlignment = Alignment.CenterStart,
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    FitText(
                        text = listOf(face.exercise, face.position).filter { it.isNotEmpty() }.joinToString(" · "),
                        size = (d * 0.047f).asSp(),
                        color = c.muted,
                        weight = FontWeight.Medium,
                        family = WearBodyFontFamily,
                        align = TextAlign.Start,
                        modifier = Modifier.weight(1f),
                    )
                    // In a session: who lifts next, hard right. "Next" and
                    // their emoji.
                    if (face.upNext.isNotEmpty()) {
                        Text(
                            text = face.upNext,
                            color = c.text,
                            fontSize = (d * 0.047f).asSp(),
                            fontWeight = FontWeight.Bold,
                            fontFamily = WearBodyFontFamily,
                            maxLines = 1,
                            modifier = Modifier.padding(start = 4.dp),
                        )
                        // Their emoji, a little bigger than the word.
                        if (face.upNextEmoji.isNotEmpty()) {
                            Text(
                                text = face.upNextEmoji,
                                fontSize = (d * 0.062f).asSp(),
                                maxLines = 1,
                                modifier = Modifier.padding(start = 3.dp),
                            )
                        }
                    }
                }
            }
            Rule(c.hairline)
            val weightInset = maxOf(roundInset(d, round, weightTop, weightTop + WEIGHT_ROW), side)
            if (face.firstTimeText.isNotEmpty()) {
                FirstTimeRow(text = face.firstTimeText, d = d, inset = weightInset)
            } else {
                WeightRow(
                    face = face,
                    d = d,
                    inset = weightInset,
                    enabled = enabled,
                    onRep = onRep,
                    onWeight = onWeight,
                    onAnswer = onAnswer,
                )
            }
            Rule(c.hairline)
            Stats(face = face, d = d, inset = roundInset(d, round, statsTop + 0.02f, statsTop + STATS_ROW - 0.02f))
            Rule(c.hairline)
        }
    }
}

/**
 * The face's colours: the app's, or dimmed for always-on, where the same face
 * is drawn as grey lines and text on black.
 */
internal data class FaceColors(
    val ground: Color,
    val panel: Color,
    val hairline: Color,
    val rule: Color,
    val text: Color,
    val muted: Color,
    val dim: Boolean,
)

internal val LitColors =
    FaceColors(
        ground = WearPalette.Ground,
        panel = WearPalette.Panel,
        hairline = WearPalette.Hairline,
        rule = WearPalette.Rule,
        text = WearPalette.Text,
        muted = WearPalette.Muted,
        dim = false,
    )

internal val DimColors =
    FaceColors(
        ground = WearPalette.Ambient,
        panel = WearPalette.Ambient,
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

private fun circleLook(
    state: Wearable.WearCircleState,
    stage: Color,
    c: FaceColors,
): CircleLook =
    if (c.dim) {
        // Dimmed, every circle is an outline: no lit discs.
        CircleLook(Color.Transparent, c.rule, c.text)
    } else {
        when (state) {
            Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT -> CircleLook(Color.Transparent, stage, stage)
            Wearable.WearCircleState.WEAR_CIRCLE_STATE_LIFTING -> CircleLook(WearPalette.Lifting, WearPalette.Lifting, c.text)
            Wearable.WearCircleState.WEAR_CIRCLE_STATE_FULL -> CircleLook(c.text, c.text, c.ground)
            Wearable.WearCircleState.WEAR_CIRCLE_STATE_SHORT -> CircleLook(WearPalette.Effort, WearPalette.Effort, c.text)
            Wearable.WearCircleState.WEAR_CIRCLE_STATE_ZERO -> CircleLook(Color.Transparent, WearPalette.Effort, WearPalette.Effort)
            Wearable.WearCircleState.WEAR_CIRCLE_STATE_SKIPPED -> CircleLook(Color.Transparent, c.hairline, c.muted)
            else -> CircleLook(Color.Transparent, c.rule, c.muted)
        }
    }

/** The exercise's sets, tappable unless a first time waits, scrolled to the one in hand. */
@Composable
private fun SetRow(
    face: WearFace,
    d: Dp,
    inset: Dp,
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
    LazyRow(
        state = list,
        modifier =
            Modifier
                .fillMaxWidth()
                .height(d * CIRCLES_ROW),
        contentPadding = PaddingValues(horizontal = inset),
        horizontalArrangement = Arrangement.spacedBy(d * 0.02f, Alignment.CenterHorizontally),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        items(face.circles, key = { it.setId }) { circle ->
            val size = if (circle.warmup) d * 0.10f else d * 0.12f
            val look = circleLook(circle.state, face.stageColor, c)
            Box(
                modifier =
                    Modifier
                        .size(size)
                        .clip(CircleShape)
                        .background(look.fill)
                        .border(
                            width = if (circle.state == Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT) 2.5.dp else 1.5.dp,
                            color = look.ring,
                            shape = CircleShape,
                        ).clickable(enabled = enabled) { onTapSet(circle) },
                contentAlignment = Alignment.Center,
            ) {
                FitText(text = circle.text, size = (size * 0.45f).asSp(), color = look.ink, align = TextAlign.Center)
            }
        }
    }
}

/**
 * The phone's status band: the stage, up next when it's you, its clock.
 * While resting the stage colour drains off it.
 */
@Composable
private fun Band(
    face: WearFace,
    d: Dp,
    inset: Dp,
) {
    val c = LocalFaceColors.current
    Box(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(d * BAND_ROW)
                .background(face.trackColor)
                .drawBehind {
                    val width = size.width * face.bandFill().coerceIn(0f, 1f)
                    val left = if (layoutDirection == LayoutDirection.Rtl) size.width - width else 0f
                    drawRect(face.stageColor, topLeft = Offset(left, 0f), size = Size(width, size.height))
                },
    ) {
        Row(modifier = Modifier.fillMaxSize(), verticalAlignment = Alignment.CenterVertically) {
            FitText(
                text = face.label,
                size = (d * 0.064f).asSp(),
                color = face.bandInk,
                family = WearBodyFontFamily,
                align = TextAlign.Start,
                modifier = Modifier.weight(1f).padding(start = inset + d * 0.02f),
            )
            if (face.timer.isNotEmpty()) {
                FitText(
                    text = face.timer,
                    size = (d * 0.107f).asSp(),
                    color = face.bandInk,
                    modifier = Modifier.padding(start = 4.dp, end = inset),
                )
            }
        }
    }
}

/** A first-time set's weight row: the answer is on the phone. Not tappable. */
@Composable
private fun FirstTimeRow(
    text: String,
    d: Dp,
    inset: Dp,
) {
    val c = LocalFaceColors.current
    Box(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(d * WEIGHT_ROW)
                .background(c.panel)
                .padding(horizontal = inset),
        contentAlignment = Alignment.CenterStart,
    ) {
        FitText(
            text = text,
            size = (d * 0.107f).asSp(),
            color = c.text,
            family = WearBodyFontFamily,
            align = TextAlign.Start,
        )
    }
}

/** The weight (tap it for the plates) × the reps, in the set's circle. */
@Composable
private fun WeightRow(
    face: WearFace,
    d: Dp,
    inset: Dp,
    enabled: Boolean,
    onRep: () -> Unit,
    onWeight: () -> Unit,
    onAnswer: (Wearable.QuickAnswer) -> Unit,
) {
    val c = LocalFaceColors.current
    // The weight's touch lights the panel orange from the face's edge to the ×.
    val press = remember { MutableInteractionSource() }
    val pressed by press.collectIsPressedAsState()
    Row(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(d * WEIGHT_ROW)
                .background(c.panel)
                .padding(end = inset),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // Asking how the set went: its Easy and Hard where the weight is.
        val easyHard =
            face.answers.filter {
                it.answer == Wearable.QuickAnswer.QUICK_ANSWER_EASY ||
                    it.answer == Wearable.QuickAnswer.QUICK_ANSWER_HARD
            }
        if (easyHard.isNotEmpty()) {
            Row(
                modifier =
                    Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .padding(start = inset, end = d * 0.03f, top = d * 0.03f, bottom = d * 0.03f),
                horizontalArrangement = Arrangement.spacedBy(d * 0.025f),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                for (answer in easyHard) {
                    Box(
                        modifier =
                            Modifier
                                .weight(1f)
                                .fillMaxHeight()
                                .clip(RoundedCornerShape(d * 0.03f))
                                .background(WearPalette.Ready)
                                .clickable(enabled = enabled) { onAnswer(answer.answer) },
                        contentAlignment = Alignment.Center,
                    ) {
                        FitText(
                            text = answer.label,
                            size = (d * 0.07f).asSp(),
                            color = WearPalette.OnDark,
                            family = WearBodyFontFamily,
                            align = TextAlign.Center,
                        )
                    }
                }
            }
        } else {
            Row(
                modifier =
                    Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .background(if (pressed) WearPalette.Lifting else Color.Transparent)
                        .clickable(
                            interactionSource = press,
                            indication = null,
                            enabled = face.hasPlates,
                            onClick = onWeight,
                        ).padding(start = if (face.plates.isEmpty()) inset else 0.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                // The end of the bar as it is loaded, as the phone draws it: the
                // bar comes in from the face's edge, the plates step down from
                // the heaviest, then the weight they add up to.
                if (face.plates.isNotEmpty()) {
                    HalfBar(plates = face.plates, height = d * 0.15f, lead = inset)
                    Spacer(modifier = Modifier.width(d * 0.02f))
                }
                // The number and its unit share a baseline, in a row of their
                // own: that row is what sits in the middle of the panel, beside
                // the plates.
                Row(modifier = Modifier.weight(1f, fill = false)) {
                    FitText(
                        text = face.weight,
                        size = (d * 0.147f).asSp(),
                        color = c.text,
                        align = TextAlign.Start,
                        modifier = Modifier.weight(1f, fill = false).alignByBaseline(),
                    )
                    if (face.unit.isNotEmpty()) {
                        Text(
                            text = " ${face.unit}",
                            color = c.text,
                            fontSize = (d * 0.05f).asSp(),
                            fontWeight = FontWeight.Bold,
                            fontFamily = WearMonoFontFamily,
                            maxLines = 1,
                            modifier = Modifier.alignByBaseline(),
                        )
                    }
                }
            }
            Text(
                text = "×",
                color = c.text,
                fontSize = (d * 0.067f).asSp(),
                fontWeight = FontWeight.Bold,
                fontFamily = WearMonoFontFamily,
                modifier = Modifier.padding(horizontal = d * 0.02f),
            )
        }
        // Held: the set just done, as the phone's banner circle draws it,
        // and a tap on it a rep off.
        val look =
            if (face.held && !c.dim) {
                CircleLook(c.text, c.text, c.ground)
            } else {
                circleLook(face.repState, face.stageColor, c)
            }
        val outer = d * 0.187f
        Box(
            modifier =
                Modifier
                    .size(outer)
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
                    .background(look.ring)
                    .clickable(enabled = enabled, onClick = onRep),
            contentAlignment = Alignment.Center,
        ) {
            Box(
                modifier =
                    Modifier
                        .size(outer * 0.86f)
                        .clip(CircleShape)
                        .background(if (look.fill == Color.Transparent) c.panel else look.fill),
                contentAlignment = Alignment.Center,
            ) {
                FitText(text = face.reps, size = (d * 0.087f).asSp(), color = look.ink, align = TextAlign.Center)
            }
        }
    }
}

/** Heart rate | workout length | the time. */
@Composable
private fun Stats(
    face: WearFace,
    d: Dp,
    inset: Dp,
) {
    val c = LocalFaceColors.current
    val size = (d * 0.047f).asSp()

    @Composable
    fun Divider() {
        Box(
            modifier =
                Modifier
                    .width(1.dp)
                    .fillMaxHeight()
                    .background(c.hairline),
        )
    }
    Row(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(d * STATS_ROW)
                .padding(horizontal = inset),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // A drawn heart: a "♥" character falls back to the emoji font.
        Row(
            modifier = Modifier.weight(1f),
            horizontalArrangement = Arrangement.Center,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(
                imageVector = Icons.Filled.Favorite,
                contentDescription = null,
                tint = if (c.dim) c.muted else heartRateColor(face.bpm),
                modifier = Modifier.size(d * 0.042f),
            )
            FitText(text = face.bpm?.let { "${it.toInt()}" } ?: "--", size = size, color = if (c.dim) c.muted else heartRateColor(face.bpm))
        }
        Divider()
        FitText(text = face.elapsed, size = size, color = c.muted, align = TextAlign.Center, modifier = Modifier.weight(1f))
        Divider()
        FitText(text = face.clock, size = size, color = c.muted, align = TextAlign.Center, modifier = Modifier.weight(1f))
    }
}

/** Heart rate in the app's colours: easy green, working ochre, hard orange, max magenta. */
private fun heartRateColor(bpm: Float?): Color {
    if (bpm == null || bpm <= 0f) return WearPalette.Muted
    return when {
        bpm < 110f -> WearPalette.ReadyInk
        bpm < 140f -> Color(0xFF8D5A00)
        bpm < 165f -> WearPalette.LiftingInk
        else -> Color(0xFFC2185B)
    }
}
