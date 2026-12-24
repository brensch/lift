package com.brensch.schlift.wear

import android.view.MotionEvent

/**
 * The touch that wakes a dimmed face does only that: it was made before there
 * was anything lit to aim at. Told by when the finger went down, as the watch
 * may light the face before or after it hands the touch over. Times are
 * `SystemClock.uptimeMillis`, as a touch's are.
 */
internal class WakingTouch {
    private var dim = false
    private var litAtMs = 0L
    private var waking = false

    fun dimmed() {
        dim = true
    }

    fun lit(atMs: Long) {
        dim = false
        litAtMs = atMs
    }

    /** Whether the touch [action] is of, which went down at [downAtMs], is the one that woke the face, to its end. */
    fun takes(
        action: Int,
        downAtMs: Long,
    ): Boolean {
        if (action == MotionEvent.ACTION_DOWN) waking = dim || downAtMs <= litAtMs
        return waking
    }
}
