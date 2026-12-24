package com.brensch.schlift.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.Text
import androidx.wear.compose.material.dialog.Dialog
import workout.v1.Wearable

/**
 * The plates for the set's weight, as a Wear dialog over the face: the weight,
 * the end of the bar drawn loaded, coming in from the screen's edge, and
 * beside it each plate size on a row of its own with how many ("45×3"). All
 * as big as this load leaves room for ([PlateSizes]), so nothing scrolls. A
 * tap anywhere closes it, as swiping it away does.
 */
@Composable
internal fun PlateDialog(
    card: Wearable.WearStatusCard,
    show: Boolean,
    onDismiss: () -> Unit,
) {
    Dialog(showDialog = show, onDismissRequest = onDismiss) {
        val round = LocalConfiguration.current.isScreenRound
        BoxWithConstraints(
            modifier =
                Modifier
                    .fillMaxSize()
                    .background(WearPalette.Ground)
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        onClickLabel = WearCopy.CLOSE_PLATES,
                        onClick = onDismiss,
                    ),
            contentAlignment = Alignment.TopCenter,
        ) {
            val d = minOf(maxWidth, maxHeight)
            // An empty bar has no plates to count: it says so.
            val lines = plateCounts(card.platesList).ifEmpty { listOf(card.platesText) }
            val sizes = remember(card.platesList, lines, d, round) { PlateSizes(d, round, card.platesList, lines) }
            Box(
                modifier = Modifier.padding(top = d * WEIGHT_TOP).size(sizes.weightWidth, d * (PANEL_TOP - WEIGHT_TOP)),
                contentAlignment = Alignment.Center,
            ) {
                FitText(text = "${card.weightText} ${card.unitText}", size = (d * 0.155f).asText(), align = TextAlign.Center)
            }
            Row(
                modifier =
                    Modifier
                        .padding(top = d * PANEL_TOP)
                        .fillMaxWidth()
                        .height(d * (PANEL_BOTTOM - PANEL_TOP))
                        .drawBehind {
                            val line = 1.dp.toPx()
                            drawRect(WearPalette.Hairline, size = Size(size.width, line))
                            drawRect(WearPalette.Hairline, topLeft = Offset(0f, size.height - line), size = Size(size.width, line))
                        },
                verticalAlignment = Alignment.CenterVertically,
            ) {
                HalfBar(plates = card.platesList, height = sizes.bar, lead = sizes.lead)
                Spacer(modifier = Modifier.weight(1f))
                Column(modifier = Modifier.padding(end = sizes.end), horizontalAlignment = Alignment.End) {
                    lines.forEach { line ->
                        Box(modifier = Modifier.height(sizes.text * LINE_PITCH), contentAlignment = Alignment.CenterEnd) {
                            Text(
                                text = line,
                                modifier = Modifier.wrapContentHeight(unbounded = true),
                                color = WearPalette.Text,
                                fontSize = sizes.text.asText(),
                                fontWeight = FontWeight.Bold,
                                fontFamily = WearMonoFontFamily,
                                maxLines = 1,
                                softWrap = false,
                            )
                        }
                    }
                }
            }
            Icon(
                imageVector = Icons.Filled.Close,
                contentDescription = null,
                tint = WearPalette.Muted,
                modifier = Modifier.align(Alignment.BottomCenter).padding(bottom = d * 0.035f).size(d * 0.11f),
            )
        }
    }
}

// Where the page's parts are, of the face: the weight, then the panel with the
// bar in it, then the cross.
private const val WEIGHT_TOP = 0.06f
private const val PANEL_TOP = 0.27f
private const val PANEL_BOTTOM = 0.84f

/** A row of the plates' numbers, of its text's size: digits have no tails. */
internal const val LINE_PITCH = 1.05f

/**
 * How big the bar and its plates' numbers ([lines]) are on a face [d] across:
 * as big as they go, and smaller together until they fit side by side, inside
 * a [round] face's rim.
 */
internal class PlateSizes(
    private val d: Dp,
    private val round: Boolean,
    plates: List<Wearable.WearPlate>,
    lines: List<String>,
) {
    /** How tall the bar is drawn, its biggest plate. */
    val bar: Dp

    /** The size of the numbers' text. */
    val text: Dp

    /** How far the bar runs in from the face's edge to the plates. */
    val lead: Dp

    /** What is kept clear to the right of the numbers. */
    val end: Dp

    /** The room the weight has across, where its digits are highest. */
    val weightWidth = d - rim(d * 0.39f) * 2f

    init {
        val panel = d * (PANEL_BOTTOM - PANEL_TOP)
        val low = d * ((PANEL_BOTTOM + PANEL_TOP) / 2 - 0.5f)
        val longest = lines.maxOf { it.length }
        val tallest = plates.maxOfOrNull { plateHeight(it, 1.dp).value } ?: 0f
        var scale = 1f
        while (true) {
            val bar = panel * 0.88f * scale
            val text = minOf(d * 0.15f, panel * 0.94f / (lines.size * LINE_PITCH)) * scale
            val left = rim(low + bar * tallest / 2f) + d * 0.03f
            val right = rim(low + text * LINE_PITCH * lines.size / 2f) + d * 0.02f
            val spare = d - left - halfBarWidth(plates, bar) - d * 0.04f - text * MONO_ADVANCE * longest - right
            if (spare >= 0.dp || scale <= SMALLEST) {
                this.bar = bar
                this.text = text
                // Room to spare goes round them, not all between them.
                lead = left + spare.coerceAtLeast(0.dp) * 0.4f
                end = right + spare.coerceAtLeast(0.dp) * 0.35f
                break
            }
            scale -= 0.02f
        }
    }

    /** How far in from the side the face starts, [off] above or below its middle. */
    private fun rim(off: Dp): Dp = if (round) d / 2 - chord(d / 2 - RIM, off) else RIM

    private companion object {
        const val SMALLEST = 0.2f
    }
}

/**
 * Each plate size once, heaviest first; one loaded more than once says how
 * many: "45×3", "10", "5".
 */
internal fun plateCounts(plates: List<Wearable.WearPlate>): List<String> {
    val lines = mutableListOf<String>()
    var i = 0
    while (i < plates.size) {
        var n = 1
        while (i + n < plates.size && plates[i + n].label == plates[i].label) n++
        lines.add(if (n > 1) "${plates[i].label}×$n" else plates[i].label)
        i += n
    }
    return lines
}

/**
 * One end of the bar, loaded: the bar running in from the left for [lead]
 * (the face's edge to its content), then the plates from the heaviest to
 * the lightest, then the sleeve's tip. Past four plates each is drawn
 * thinner, so a heavy bar leaves the weight its room.
 */
@Composable
internal fun HalfBar(
    plates: List<Wearable.WearPlate>,
    height: Dp,
    lead: Dp,
) {
    val steel = height * 0.08f
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(modifier = Modifier.width(lead).height(steel).background(WearPalette.Muted))
        plates.forEach { plate ->
            Box(
                modifier =
                    Modifier
                        .padding(end = 1.dp)
                        .width(plateWidth(plate, plates.size, height))
                        .height(plateHeight(plate, height))
                        .background(onBlack(parseHex(plate.colorHex))),
            )
        }
        Box(modifier = Modifier.width(height * SLEEVE).height(steel).background(WearPalette.Muted))
    }
}

private fun plateHeight(
    plate: Wearable.WearPlate,
    height: Dp,
): Dp = height * (0.45f + 0.55f * plate.size)

// The sleeve's tip past the plates, of the bar's height.
private const val SLEEVE = 0.14f

private fun plateWidth(
    plate: Wearable.WearPlate,
    count: Int,
    height: Dp,
): Dp {
    val squeeze = if (count > 4) (4f / count).coerceAtLeast(0.5f) else 1f
    return height * (0.07f + 0.09f * plate.size) * squeeze
}

/** How wide [HalfBar] draws the plates and the sleeve's tip, without its lead. */
internal fun halfBarWidth(
    plates: List<Wearable.WearPlate>,
    height: Dp,
): Dp = plates.fold(height * SLEEVE) { sum, plate -> sum + plateWidth(plate, plates.size, height) + 1.dp }

/** A plate too dark to see on black, in grey. */
private fun onBlack(plate: Color): Color = if (plate.luminance() < 0.04f) WearPalette.Rule else plate
