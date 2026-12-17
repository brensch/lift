package com.brensch.schlift.wear

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.wear.compose.material.Text

/** No snapshot, or the workout is over. */
@Composable
internal fun IdleScreen() = MessageScreen(WearCopy.OPEN_PHONE)

/** A workout from a phone on another version: the older app wants updating. */
@Composable
internal fun UpdateScreen(updateNeeded: UpdateNeeded) =
    MessageScreen(
        when (updateNeeded) {
            UpdateNeeded.PHONE -> WearCopy.UPDATE_PHONE
            UpdateNeeded.WATCH -> WearCopy.UPDATE_WATCH
        },
    )

@Composable
private fun MessageScreen(text: String) {
    Box(
        modifier =
            Modifier
                .fillMaxSize()
                .background(WearPalette.Ground)
                .padding(horizontal = 28.dp),
        contentAlignment = Alignment.Center,
    ) {
        Text(
            text = text,
            color = WearPalette.Muted,
            fontSize = 15.sp,
            fontFamily = WearBodyFontFamily,
            textAlign = TextAlign.Center,
            maxLines = 2,
        )
    }
}
