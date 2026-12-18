package com.brensch.schlift.feel

import android.os.Build
import android.view.HapticFeedbackConstants
import android.view.View

/**
 * The "Tap feel" setting: Schlift's own feels, the same on every phone, and
 * Android's haptic feedback, each by the name Dart knows it by
 * (`lib/logic/tap_felt.dart`). Android's are played through a view, so they
 * follow the phone's own touch feedback setting as every other tap does;
 * ours are played as touch feedback, so they follow it too.
 */
object TapFeel {
    private class Feel(
        val constant: Int,
        val since: Int,
    )

    private val feels =
        linkedMapOf(
            "confirm" to Feel(HapticFeedbackConstants.CONFIRM, Build.VERSION_CODES.R),
            "reject" to Feel(HapticFeedbackConstants.REJECT, Build.VERSION_CODES.R),
            "virtual_key" to Feel(HapticFeedbackConstants.VIRTUAL_KEY, 1),
            "keyboard_tap" to Feel(HapticFeedbackConstants.KEYBOARD_TAP, 1),
            "clock_tick" to Feel(HapticFeedbackConstants.CLOCK_TICK, 1),
            "context_click" to Feel(HapticFeedbackConstants.CONTEXT_CLICK, 1),
            "long_press" to Feel(HapticFeedbackConstants.LONG_PRESS, 1),
            "text_handle_move" to Feel(HapticFeedbackConstants.TEXT_HANDLE_MOVE, Build.VERSION_CODES.O_MR1),
            "gesture_start" to Feel(HapticFeedbackConstants.GESTURE_START, Build.VERSION_CODES.R),
            "gesture_end" to Feel(HapticFeedbackConstants.GESTURE_END, Build.VERSION_CODES.R),
            "toggle_on" to Feel(HapticFeedbackConstants.TOGGLE_ON, Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
            "toggle_off" to Feel(HapticFeedbackConstants.TOGGLE_OFF, Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
            "segment_tick" to Feel(HapticFeedbackConstants.SEGMENT_TICK, Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
            "segment_frequent_tick" to
                Feel(HapticFeedbackConstants.SEGMENT_FREQUENT_TICK, Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
            "drag_start" to Feel(HapticFeedbackConstants.DRAG_START, Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
            "threshold_activate" to
                Feel(HapticFeedbackConstants.GESTURE_THRESHOLD_ACTIVATE, Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
            "threshold_deactivate" to
                Feel(HapticFeedbackConstants.GESTURE_THRESHOLD_DEACTIVATE, Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
        )

    /** Ours, first on the page. */
    private const val DOUBLE_KNOCK = "double_knock"

    /** The feels this phone has, in the order the page lists them. */
    fun available(): List<String> = listOf(DOUBLE_KNOCK) + feels.filterValues { Build.VERSION.SDK_INT >= it.since }.keys

    /** Plays [name] on [view]; false when this phone hasn't it. */
    fun play(
        view: View,
        name: String,
    ): Boolean {
        if (name == DOUBLE_KNOCK) return DoubleKnock.play(view.context)
        val feel = feels[name]?.takeIf { Build.VERSION.SDK_INT >= it.since } ?: return false
        return view.performHapticFeedback(feel.constant)
    }
}
