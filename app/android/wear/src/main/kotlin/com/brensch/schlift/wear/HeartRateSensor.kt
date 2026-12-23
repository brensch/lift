package com.brensch.schlift.wear

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener2
import android.hardware.SensorManager
import android.os.Handler
import android.util.Log
import kotlinx.coroutines.CompletableDeferred

/**
 * Heart rate straight from the sensor, for a workout the watch can't track
 * as an exercise. The sensor is the one that does not wake the watch: the
 * wake-up one does so for every reading, whatever delay it is given. The hub
 * has room for 3000 readings (over an hour) on a Pixel Watch. Used on
 * [handler]'s thread.
 */
class HeartRateSensor(
    context: Context,
    private val handler: Handler,
    private val onReading: (bpm: Float, bootMs: Long) -> Unit,
) {
    private val manager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val sensor: Sensor? = manager.getDefaultSensor(Sensor.TYPE_HEART_RATE, false)
    private var listener: Listener? = null
    private var lastNs = 0L

    /** Reads, or reads on at another pace: often with the face [lit]. False if it can't. */
    fun start(lit: Boolean): Boolean {
        val sensor = sensor ?: return false
        // The new listener before the old one goes: the sensor stays on.
        val next = Listener()
        if (!manager.registerListener(next, sensor, SAMPLE_PERIOD_US, if (lit) LIT_REPORT_US else DIMMED_REPORT_US, handler)) {
            Log.w("SchliftWear", "Heart rate sensor not started")
            return listener != null
        }
        listener?.let(manager::unregisterListener)
        listener = next
        return true
    }

    /** What the hub is holding, handed over before this returns. */
    suspend fun flush() {
        val from = listener ?: return
        if (manager.flush(from)) from.flushed.await()
    }

    fun stop() {
        listener?.let(manager::unregisterListener)
        listener = null
    }

    private inner class Listener : SensorEventListener2 {
        val flushed = CompletableDeferred<Unit>()

        override fun onSensorChanged(event: SensorEvent) {
            // A new listener is first given the last reading again.
            if (event.timestamp <= lastNs) return
            lastNs = event.timestamp
            onReading(event.values.firstOrNull() ?: return, event.timestamp / 1_000_000)
        }

        override fun onFlushCompleted(sensor: Sensor?) {
            flushed.complete(Unit)
        }

        override fun onAccuracyChanged(
            sensor: Sensor?,
            accuracy: Int,
        ) = Unit
    }

    private companion object {
        // A reading a second, the sensor's own pace.
        const val SAMPLE_PERIOD_US = 1_000_000

        // How long the hub may hold readings while the watch is awake.
        const val LIT_REPORT_US = 2_500_000
        const val DIMMED_REPORT_US = 30_000_000
    }
}
