package com.brensch.schlift.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.wear.compose.material.Button
import androidx.wear.compose.material.ButtonDefaults
import androidx.wear.compose.material.Icon
import androidx.wear.compose.material.Text
import androidx.wear.compose.material.dialog.Dialog
import workout.v1.Wearable

/**
 * The plates for the set's weight, as a Wear dialog over the face: the bar
 * drawn loaded on white, the plates each side, the bar's own weight. Swipe it
 * away or tap the close button.
 */
@Composable
internal fun PlateDialog(
    card: Wearable.WearStatusCard,
    show: Boolean,
    onDismiss: () -> Unit,
) {
    Dialog(showDialog = show, onDismissRequest = onDismiss) {
        BoxWithConstraints(
            modifier =
                Modifier
                    .fillMaxSize()
                    .background(WearPalette.Panel),
        ) {
            val d = minOf(maxWidth, maxHeight)
            Column(
                modifier = Modifier.fillMaxSize().padding(top = d * 0.12f, bottom = d * 0.06f),
                verticalArrangement = Arrangement.Center,
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                FitText(text = "${card.weightText} ${card.unitText}", size = (d * 0.13f).asSp(), align = TextAlign.Center)
                Spacer(modifier = Modifier.height(4.dp))
                Rule()
                // As the phone's edit sheet has it: the end of the bar with
                // its plates, the bar coming in from the screen's edge, and
                // beside it each plate size on a row of its own with how
                // many ("45×3").
                Row(
                    modifier =
                        Modifier
                            .fillMaxWidth()
                            .height(d * 0.4f)
                            .background(Color.White),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    HalfBar(plates = card.platesList, height = d * 0.32f, lead = d * 0.16f)
                    Spacer(modifier = Modifier.weight(1f))
                    Column(
                        modifier = Modifier.padding(end = d * 0.16f),
                        horizontalAlignment = Alignment.End,
                    ) {
                        plateCounts(card.platesList).forEach { line ->
                            Text(
                                text = line,
                                color = WearPalette.Text,
                                fontSize = (d * 0.062f).asSp(),
                                fontWeight = FontWeight.Bold,
                                fontFamily = WearMonoFontFamily,
                                maxLines = 1,
                            )
                        }
                    }
                }
                Rule()
                Spacer(modifier = Modifier.weight(1f))
                Button(
                    onClick = onDismiss,
                    modifier = Modifier.size(d * 0.17f),
                    colors =
                        ButtonDefaults.buttonColors(
                            backgroundColor = WearPalette.Text,
                            contentColor = WearPalette.Panel,
                        ),
                ) {
                    Icon(
                        imageVector = Icons.Filled.Close,
                        contentDescription = WearCopy.CLOSE_PLATES,
                        modifier = Modifier.size(d * 0.08f),
                    )
                }
            }
        }
    }
}

/**
 * Each plate size once, heaviest first; one loaded more than once says how
 * many: "45×3", "10", "5".
 */
private fun plateCounts(plates: List<Wearable.WearPlate>): List<String> {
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
    val squeeze = if (plates.size > 4) (4f / plates.size).coerceAtLeast(0.5f) else 1f
    val steel = height * 0.08f
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(modifier = Modifier.width(lead).height(steel).background(WearPalette.Muted))
        plates.forEach { plate ->
            Box(
                modifier =
                    Modifier
                        .padding(end = 1.dp)
                        .width(height * (0.07f + 0.09f * plate.size) * squeeze)
                        .height(height * (0.45f + 0.55f * plate.size))
                        .background(parseHex(plate.colorHex)),
            )
        }
        Box(modifier = Modifier.width(height * 0.14f).height(steel).background(WearPalette.Muted))
    }
}
