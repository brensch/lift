package com.brensch.schlift.wear

import android.view.MotionEvent.ACTION_DOWN
import android.view.MotionEvent.ACTION_MOVE
import android.view.MotionEvent.ACTION_UP
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WakingTouchTest {
    private val touch = WakingTouch()

    @Test
    fun `a touch on a dim face only wakes it, to its end`() {
        touch.dimmed()
        assertTrue(touch.takes(ACTION_DOWN, 1000))
        touch.lit(1040)
        assertTrue(touch.takes(ACTION_MOVE, 1000))
        assertTrue(touch.takes(ACTION_UP, 1000))
        assertFalse(touch.takes(ACTION_DOWN, 1300))
        assertFalse(touch.takes(ACTION_UP, 1300))
    }

    @Test
    fun `so does one handed over once the face is lit`() {
        touch.dimmed()
        touch.lit(1040)
        assertTrue(touch.takes(ACTION_DOWN, 1000))
        assertTrue(touch.takes(ACTION_UP, 1000))
    }

    @Test
    fun `lit by a turn of the wrist, the first tap counts`() {
        assertFalse(touch.takes(ACTION_DOWN, 500))
        touch.dimmed()
        touch.lit(2000)
        assertFalse(touch.takes(ACTION_DOWN, 2100))
    }
}
