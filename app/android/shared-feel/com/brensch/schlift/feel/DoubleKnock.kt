package com.brensch.schlift.feel

import android.content.Context
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator

/**
 * Schlift's tap: two full clicks [GAP_MS] apart, as Android's reject (a
 * double click). The phone's and the watch's both, compiled into each
 * (their `build.gradle.kts`), so a tap feels the same on either; the
 * iPhone plays it in `TapFeelPlugin.swift`. Played as touch feedback, so
 * it follows the device's touch feedback setting.
 */
object DoubleKnock {
    /** Between the clicks' starts. */
    private const val GAP_MS = 100L

    /** One click, where the device can't compose its own. */
    private const val PULSE_MS = 30L

    /** False when the device has no vibrator. */
    fun play(context: Context): Boolean {
        val vibrator = context.getSystemService(Vibrator::class.java)
        if (vibrator?.hasVibrator() != true) return false
        val click = VibrationEffect.Composition.PRIMITIVE_CLICK
        val effect =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && vibrator.areAllPrimitivesSupported(click)) {
                // A primitive's delay counts from the end of the one before.
                val clickMs = vibrator.getPrimitiveDurations(click)[0]
                VibrationEffect
                    .startComposition()
                    .addPrimitive(click, 1f)
                    .addPrimitive(click, 1f, (GAP_MS - clickMs).toInt().coerceAtLeast(0))
                    .compose()
            } else {
                VibrationEffect.createWaveform(longArrayOf(0, PULSE_MS, GAP_MS - PULSE_MS, PULSE_MS), -1)
            }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            vibrator.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
        } else {
            vibrator.vibrate(effect)
        }
        return true
    }
}
