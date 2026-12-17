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

/** The phone app's tokens. */
internal object WearPalette {
    val Ground = Color(0xFFDBDAD2)
    val Panel = Color(0xFFEDECE5)
    val Hairline = Color(0xFFA8A79F)
    val Rule = Color(0xFF74746E)
    val Text = Color(0xFF111111)
    val Muted = Color(0xFF4A4A44)
    val OnDark = Color(0xFFFFFFFF)

    // As on the phone: ready is the signal orange (start the set), lifting
    // is green (under way). The two inks are the heart-rate zones' and the
    // done line's text colours, green then orange, whatever the bands are.
    val Ready = Color(0xFFFF4F00)
    val ReadyInk = Color(0xFF2F6E3A)
    val Lifting = Color(0xFF3D8B4A)
    val LiftingInk = Color(0xFFC23C00)
    val Resting = Color(0xFF3C5FB0)
    val Yapping = Color(0xFFD94F8C)

    // Done short of the target (the phone's effort colour).
    val Effort = Color(0xFFD99A00)
    val Ambient = Color.Black
    val AmbientText = Color(0xFFB7B6AC)
    val AmbientLine = Color(0xFF4A4A44)
}

/**
 * How far in from the left a line between [top] and [bottom] (fractions of
 * the face, 0 at the top) must start to stay inside a round face: the chord
 * at whichever edge is nearer the rim. Nothing on a square face.
 */
internal fun roundInset(
    face: Dp,
    round: Boolean,
    top: Float,
    bottom: Float,
): Dp {
    if (!round) return 6.dp
    val off = maxOf(abs(top - 0.5f), abs(bottom - 0.5f)).coerceAtMost(0.5f)
    val chord = sqrt(1f - (2f * off) * (2f * off))
    return face * (0.5f * (1f - chord)) + 6.dp
}

@Composable
internal fun Dp.asSp(): TextUnit = with(LocalDensity.current) { this@asSp.toSp() }

/**
 * On one line, as big as [size] or as fits. Measured and fitted in the one
 * layout, so it never blanks or steps through sizes on the screen.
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
) {
    val measurer = rememberTextMeasurer()
    val style = LocalTextStyle.current.merge(TextStyle(fontWeight = weight, fontFamily = family))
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
        fun at(fontSize: TextUnit) = measurer.measure(text, style.copy(fontSize = fontSize), softWrap = false, maxLines = 1)
        var fontSize = size
        var line = at(fontSize)
        while (constraints.hasBoundedWidth && line.size.width > constraints.maxWidth && fontSize.value > 7f) {
            // Straight to what fits; again only if rounding left it a hair over.
            val fits = fontSize.value * constraints.maxWidth / line.size.width
            fontSize = fits.coerceAtMost(fontSize.value - 0.25f).coerceAtLeast(7f).sp
            line = at(fontSize)
        }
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
