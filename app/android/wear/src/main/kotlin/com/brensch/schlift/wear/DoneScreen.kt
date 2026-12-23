package com.brensch.schlift.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Text
import workout.v1.Wearable

// The done screen's left column, as a fraction of the face.
private const val LEFT_FRACTION = 0.57f

/** ALL_DONE: the summary on the left, End workout as the big half. */
@Composable
internal fun DoneScreen(
    summary: Wearable.WearCompletionSummary?,
    label: String,
    endWorkout: Wearable.WearAction?,
    enabled: Boolean,
    dim: Boolean,
    onAction: (Wearable.WearAction) -> Unit,
) {
    BoxWithConstraints(
        modifier =
            Modifier
                .fillMaxSize()
                .background(WearPalette.Ground),
    ) {
        val d = minOf(maxWidth, maxHeight)
        val round = LocalConfiguration.current.isScreenRound
        Row(modifier = Modifier.fillMaxSize()) {
            Column(
                modifier =
                    Modifier
                        .width(d * LEFT_FRACTION)
                        .fillMaxHeight()
                        .padding(end = 8.dp),
                verticalArrangement = Arrangement.Center,
                horizontalAlignment = Alignment.End,
            ) {
                val lines =
                    buildList {
                        add(DoneText(label, 0.07f, WearPalette.ReadyInk, WearBodyFontFamily))
                        if (summary != null) {
                            add(DoneText(summary.durationText, 0.13f, WearPalette.Text))
                            add(DoneText(WearCopy.DONE_SETS.replace("{n}", "${summary.completedWorkingSets}"), 0.075f, WearPalette.Muted))
                            add(DoneText(summary.volumeText, 0.075f, WearPalette.Muted))
                        }
                    }
                val heights = lines.map { (d * it.size).asText().lineHeight() }
                var top = (d - heights.fold(0.dp) { sum, height -> sum + height }) / 2
                lines.forEachIndexed { i, line ->
                    FitText(
                        text = line.text,
                        size = (d * line.size).asText(),
                        color = if (dim) WearPalette.AmbientText else line.color,
                        family = line.family,
                        modifier = Modifier.fillMaxWidth().padding(start = roundInset(d, round, top, top + heights[i])),
                    )
                    top += heights[i]
                }
            }
            Box(
                modifier =
                    Modifier
                        .width(1.dp)
                        .fillMaxHeight()
                        .background(if (dim) WearPalette.AmbientLine else WearPalette.Rule),
            )
            Box(
                modifier =
                    Modifier
                        .weight(1f)
                        .fillMaxHeight()
                        .background(if (endWorkout != null && !dim) WearPalette.Ready else WearPalette.Ground)
                        .clickable(enabled = enabled && endWorkout != null) { endWorkout?.let(onAction) }
                        .padding(start = 4.dp, end = d * 0.05f),
                contentAlignment = Alignment.Center,
            ) {
                if (endWorkout != null) {
                    FitText(
                        text = endWorkout.label,
                        size = (d * 0.07f).asText(),
                        color = if (dim) WearPalette.AmbientText else WearPalette.OnDark,
                        family = WearBodyFontFamily,
                        align = TextAlign.Center,
                        lines = 2,
                    )
                }
            }
        }
    }
}

/** One line of the summary, [size] a fraction of the face. */
private class DoneText(
    val text: String,
    val size: Float,
    val color: Color,
    val family: FontFamily = WearMonoFontFamily,
)
