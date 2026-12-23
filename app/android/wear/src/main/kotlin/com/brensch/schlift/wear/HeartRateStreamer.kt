package com.brensch.schlift.wear

import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener2
import android.hardware.SensorManager
import android.os.Handler
import android.os.HandlerThread
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import workout.v1.Wearable
import workout.v1.WorkoutOuterClass
import java.util.UUID

/**
 * Heart rate through a workout, to the phone. The sensor hub keeps the
 * readings itself and hands them over when the watch is awake: often while
 * the face is lit; dimmed ([setLit]), when it next wakes, for the face's
 * minute if nothing sooner. The sensor is the one that does not wake the
 * watch: the wake-up one does so for every reading, whatever delay it is
 * given. The hub has room for 3000 readings (over an hour) on a Pixel
 * Watch, so none is lost asleep. Everything here runs on one thread of its own.
 */
class HeartRateStreamer(
    private val context: Context,
) {
    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val sensor: Sensor? = sensorManager.getDefaultSensor(Sensor.TYPE_HEART_RATE, false)
    private val thread = HandlerThread("heart-rate").apply { start() }
    private val handler = Handler(thread.looper)

    // Held from a batch's arrival until it is handed to the Data Layer:
    // nothing else keeps the watch awake that long.
    private val sending =
        (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "schlift:heart-rate")
            .apply { setReferenceCounted(false) }

    private val pending = mutableListOf<WorkoutOuterClass.WorkoutHeartRatePoint>()
    private var workoutId: String? = null
    private var listener: Listener? = null
    private var lit = false
    private var stopping = false
    private var sentAt = 0L
    private var lastEventNs = 0L
    private val send = Runnable { sendPending() }

    fun start(workoutId: String) =
        run {
            stopping = false
            if (this.workoutId == workoutId && listener != null) return@run
            // What was read in the workout before is that one's.
            sendPending()
            this.workoutId = workoutId
            if (listener == null) listen()
        }

    /** Whether the face is lit: how often the readings are wanted. */
    fun setLit(lit: Boolean) =
        run {
            if (this.lit == lit) return@run
            this.lit = lit
            // What the hub is holding first, then the new pace. Not sent any
            // sooner for it: a wrist in use lights the face again and again.
            flushed { listen() }
        }

    /** The workout is over: what the hub still holds is sent, then the sensor let go. */
    fun stop() =
        run {
            stopping = true
            flushed { if (stopping) finish() }
        }

    /** Let the thread go, once the last of the heart rate is sent. */
    fun close() {
        stop()
        handler.postDelayed({ thread.quitSafely() }, 2 * FLUSH_WAIT_MS)
    }

    /** [then], once the hub has handed over what it holds, or not answered. */
    private fun flushed(then: () -> Unit) {
        val from = listener ?: return
        var done = false
        val once = {
            if (!done && listener === from) {
                done = true
                then()
            }
        }
        from.onFlushed = once
        if (!sensorManager.flush(from)) once() else handler.postDelayed(once, FLUSH_WAIT_MS)
    }

    private fun run(block: () -> Unit) {
        handler.post(block)
    }

    private fun finish() {
        listener?.let(sensorManager::unregisterListener)
        listener = null
        sendPending()
        workoutId = null
        WearDataRepository.updateLatestBpm(null)
    }

    private fun listen() {
        if (!hasRequiredPermissions()) {
            Log.w("SchliftWear", "Heart rate permissions missing, skipping sensor start")
            return
        }
        val sensor = sensor
        if (sensor == null) {
            Log.w("SchliftWear", "No heart rate sensor available on this watch")
            return
        }
        // The new listener before the old one goes: the sensor stays on.
        val next = Listener()
        val latencyUs = if (lit) LIT_REPORT_US else DIMMED_REPORT_US
        if (!sensorManager.registerListener(next, sensor, SAMPLE_PERIOD_US, latencyUs, handler)) {
            Log.w("SchliftWear", "Heart rate sensor not started")
            return
        }
        val last = listener
        listener = next
        last?.let(sensorManager::unregisterListener)
    }

    private inner class Listener : SensorEventListener2 {
        var onFlushed: (() -> Unit)? = null

        override fun onSensorChanged(event: SensorEvent) {
            if (listener === this) take(event)
        }

        override fun onFlushCompleted(sensor: Sensor?) {
            onFlushed?.invoke()
        }

        override fun onAccuracyChanged(
            sensor: Sensor?,
            accuracy: Int,
        ) = Unit
    }

    private fun take(event: SensorEvent) {
        val bpm = event.values.firstOrNull() ?: return
        // A new listener is first given the last reading again.
        if (event.timestamp <= lastEventNs) return
        lastEventNs = event.timestamp
        // The sensor gives 0 until it has a reading (the first of each
        // session, often) and nonsense off the wrist: never sent or shown.
        if (!isPlausibleBpm(bpm)) return
        // Readings arrive in bursts, so each is stamped from its own sensor
        // timestamp (elapsed-realtime nanoseconds), not the delivery time,
        // on the phone's clock like everything the watch sends.
        val ageMs = (SystemClock.elapsedRealtimeNanos() - event.timestamp) / 1_000_000
        pending +=
            WorkoutOuterClass.WorkoutHeartRatePoint
                .newBuilder()
                .setSampledAtMs(PhoneClock.nowMs() - ageMs.coerceIn(0L, MAX_SAMPLE_AGE_MS))
                .setBpm(bpm)
                .build()
        WearDataRepository.updateLatestBpm(bpm)
        // Sent once the burst is in, and no sooner than the pace allows: each
        // send wakes both radios and the phone. A reading before that waits
        // for the next to come, not on a timer, which stops with the watch
        // asleep.
        if (handler.hasCallbacks(send)) return
        val every = if (lit) LIT_SEND_MS else DIMMED_SEND_MS
        if (SystemClock.elapsedRealtime() - sentAt < every) return
        sending.acquire(SEND_HOLD_MS)
        handler.postDelayed(send, BURST_MS)
    }

    private fun sendPending() {
        handler.removeCallbacks(send)
        val workoutId = workoutId
        if (workoutId == null || pending.isEmpty()) return
        sentAt = SystemClock.elapsedRealtime()
        val batch =
            Wearable.WearSensorBatch
                .newBuilder()
                .setBatchId(UUID.randomUUID().toString())
                .setWorkoutId(workoutId)
                .addAllHeartRate(pending)
                .build()
        pending.clear()
        sending.acquire(SEND_HOLD_MS)
        WearSensorBatchOutbox.enqueue(context, batch)
        WearSensorBatchOutbox.flush(context) { if (sending.isHeld) sending.release() }
    }

    private fun hasRequiredPermissions(): Boolean =
        listOf(android.Manifest.permission.BODY_SENSORS, "android.permission.health.READ_HEART_RATE")
            .any { ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED }

    private companion object {
        /** The lowest and highest bpm a heart gives: the phone's own bounds. */
        const val MIN_PLAUSIBLE_BPM = 25f
        const val MAX_PLAUSIBLE_BPM = 250f

        fun isPlausibleBpm(bpm: Float): Boolean = bpm in MIN_PLAUSIBLE_BPM..MAX_PLAUSIBLE_BPM

        // A reading a second, the sensor's own pace.
        const val SAMPLE_PERIOD_US = 1_000_000

        // How long the sensor hub may hold readings: a live figure on a lit
        // face, and on a dimmed one, which shows it once a minute, no more
        // than the phone's figure can wait.
        const val LIT_REPORT_US = 2_500_000
        const val DIMMED_REPORT_US = 30_000_000

        const val LIT_SEND_MS = 10_000L
        const val DIMMED_SEND_MS = 28_000L
        const val BURST_MS = 150L
        const val SEND_HOLD_MS = 5_000L
        const val FLUSH_WAIT_MS = 2_000L

        // Asleep, readings wait in the hub until the watch wakes, so they can
        // be old; an age past this means the sensor clock isn't
        // elapsedRealtime, so it is capped rather than trusted.
        const val MAX_SAMPLE_AGE_MS = 2 * 60 * 60_000L
    }
}
