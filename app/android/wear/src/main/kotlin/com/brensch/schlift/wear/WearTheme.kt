package com.brensch.schlift.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.neverEqualPolicy
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.FirstBaseline
import androidx.compose.ui.layout.LastBaseline
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.text
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.TextUnit
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.constrainWidth
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.LocalTextStyle
import androidx.wear.compose.material.Text
import kotlin.math.abs
import kotlin.math.roundToInt
import kotlin.math.sqrt

internal val WearBodyFontFamily =
    FontFamily(
        Font(R.font.dm_sans_medium, weight = FontWeight.Medium),
        Font(R.font.dm_sans_bold, weight = FontWeight.Bold),
    )

// DM Mono stops at medium: what asks for bold is drawn in its medium, as on
// the phone, never a faked bold.
internal val WearMonoFontFamily =
    FontFamily(
        Font(R.font.dm_mono_regular, weight = FontWeight.Normal),
        Font(R.font.dm_mono_medium, weight = FontWeight.Bold),
    )

/**
 * The phone app's tokens, on black: Wear OS wants every app's background
 * black. The stage colours are the phone's; its greys are turned over.
 */
internal object WearPalette {
    val Ground = Color.Black
    val Hairline = Color(0xFF4A4A44)
    val Rule = Color(0xFF8A8981)
    val Text = Color(0xFFEDECE5)
    val Muted = Color(0xFFB7B6AC)
    val OnDark = Color(0xFFFFFFFF)

    // On a lit fill (lifting, short of the target): the phone's ink.
    val Ink = Color(0xFF111111)

    // As on the phone: ready is the signal orange (start the set), lifting
    // is green (under way). The inks are for text on black: the heart-rate
    // zones', the done line's and the resting ring's.
    val Ready = Color(0xFFFF4F00)
    val ReadyInk = Color(0xFF6FBF7C)
    val Lifting = Color(0xFF3D8B4A)
    val LiftingInk = Color(0xFFFF7A3D)
    val Resting = Color(0xFF3C5FB0)
    val RestingInk = Color(0xFF8FA8E6)
    val Yapping = Color(0xFFD94F8C)

    // Done short of the target (the phone's effort colour).
    val Effort = Color(0xFFD99A00)
    val MaxInk = Color(0xFFFF6FA3)
    val AmbientText = Color(0xFFB7B6AC)
    val AmbientLine = Color(0xFF4A4A44)
}

/** The smallest text that has to be read, and the smallest of any. */
internal const val MIN_SP = 12f
internal const val MIN_ASIDE_SP = 10f

/** The least a finger is given to tap. */
internal val TouchTarget = 48.dp

/**
 * How far in from the left something between [top] and [bottom] (from the
 * top of the face) must start to stay inside a round face: the chord at
 * whichever edge is nearer the rim, and [gap] more. The [gap] alone on a
 * square face.
 */
internal fun roundInset(
    face: Dp,
    round: Boolean,
    top: Dp,
    bottom: Dp,
    gap: Dp = 4.dp,
): Dp {
    if (!round) return gap
    val r = face / 2
    val off = maxOf(abs((top - r).value), abs((bottom - r).value)).coerceAtMost(r.value)
    return r - sqrt(r.value * r.value - off * off).dp + gap
}

/**
 * Text this big, never under [min], growing with the text size set on the
 * watch.
 */
internal fun Dp.asText(min: Float = MIN_SP): TextUnit = maxOf(value, min).sp

/** How tall a line of [this] size is, with the watch's text size. */
@Composable
internal fun TextUnit.lineHeight(): Dp = lineHeight(LocalDensity.current)

internal fun TextUnit.lineHeight(density: Density): Dp = with(density) { toDp() } * LINE_HEIGHT

// DM Sans's and DM Mono's line height, in text sizes.
private const val LINE_HEIGHT = 1.31f

/**
 * As big as [size], or as fits down to [min]; still too long there, it ends
 * in an ellipsis. With more than one of [lines] it wraps between words, once
 * one line won't do ([wrapLast]) or as soon as it is too long. All measured
 * in the one layout, so it never blanks or steps through sizes on the screen.
 */
@Composable
internal fun FitText(
    text: String,
    size: TextUnit,
    modifier: Modifier = Modifier,
    color: Color = WearPalette.Text,
    weight: FontWeight = FontWeight.Bold,
    family: FontFamily = WearMonoFontFamily,
    align: TextAlign = TextAlign.End,
    min: Float = MIN_SP,
    lines: Int = 1,
    wrapLast: Boolean = false,
) {
    val measurer = rememberTextMeasurer()
    val style = LocalTextStyle.current.merge(TextStyle(fontWeight = weight, fontFamily = family, textAlign = align))
    val laid = remember { mutableStateOf<TextLayoutResult?>(null, neverEqualPolicy()) }
    Layout(
        modifier =
            modifier
                .semantics { this.text = AnnotatedString(text) }
                .drawBehind {
                    val line = laid.value ?: return@drawBehind
                    val spare = this.size.width - line.size.width
                    val left =
                        when (align) {
                            TextAlign.Start -> 0f
                            TextAlign.Center -> spare / 2
                            else -> spare
                        }
                    drawText(line, color = color, topLeft = Offset(left, 0f))
                },
    ) { _, constraints ->
        val room = Constraints(maxWidth = constraints.maxWidth)

        var wraps = lines > 1 && !wrapLast

        fun at(
            fontSize: TextUnit,
            within: Constraints = if (wraps) room else Constraints(),
        ) = measurer.measure(
            text,
            style.copy(fontSize = fontSize),
            overflow = TextOverflow.Ellipsis,
            softWrap = wraps,
            maxLines = if (wraps) lines else 1,
            constraints = within,
        )

        // Whether it all shows: no word broken, no line lost.
        fun fits(line: TextLayoutResult) =
            !constraints.hasBoundedWidth ||
                if (wraps) {
                    line.multiParagraph.minIntrinsicWidth <= constraints.maxWidth &&
                        !line.hasVisualOverflow &&
                        line.size.height <= constraints.maxHeight
                } else {
                    line.size.width <= constraints.maxWidth
                }
        var fontSize = size
        var line = at(fontSize)
        while (!fits(line) && fontSize.value > min) {
            // One line goes straight to what fits; again only if rounding
            // left it a hair over.
            val next = if (wraps) fontSize.value - 1f else fontSize.value * constraints.maxWidth / line.size.width
            fontSize = next.coerceAtMost(fontSize.value - 0.25f).coerceAtLeast(min).sp
            line = at(fontSize)
        }
        if (!fits(line) && lines > 1) wraps = true
        if (!fits(line)) line = at(fontSize, room)
        laid.value = line
        layout(
            constraints.constrainWidth(line.size.width),
            constraints.constrainHeight(line.size.height),
            mapOf(
                FirstBaseline to line.firstBaseline.roundToInt(),
                LastBaseline to line.lastBaseline.roundToInt(),
            ),
        ) {}
    }
}

/** A full-width line. */
@Composable
internal fun Rule(color: Color = WearPalette.Hairline) {
    Box(
        modifier =
            Modifier
                .fillMaxWidth()
                .height(1.dp)
                .background(color),
    )
}

internal fun parseHex(hex: String): Color = runCatching { Color(android.graphics.Color.parseColor(hex)) }.getOrDefault(WearPalette.Muted)
