package com.brensch.schlift.wear

import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import workout.v1.Wearable
import workout.v1.WorkoutOuterClass
import java.util.UUID

class HeartRateStreamer(
    private val context: Context,
) : SensorEventListener {
    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val heartRateSensor = sensorManager.getDefaultSensor(Sensor.TYPE_HEART_RATE)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val pendingSamples = mutableListOf<WorkoutOuterClass.WorkoutHeartRatePoint>()
    private val pendingLock = Any()
    private var flushJob: Job? = null

    @Volatile
    private var workoutId: String? = null

    fun start(workoutId: String) {
        if (this.workoutId == workoutId && flushJob?.isActive == true) return
        stop()
        this.workoutId = workoutId
        if (!hasRequiredPermissions()) {
            Log.w("SchliftWear", "Heart rate permissions missing, skipping sensor start")
            return
        }
        val sensor = heartRateSensor
        if (sensor == null) {
            Log.w("SchliftWear", "No heart rate sensor available on this watch")
            return
        }
        // The sensor hub holds readings for up to REPORT_LATENCY_US before waking
        // the app, half the flush interval, so every batch carries fresh samples.
        sensorManager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL, REPORT_LATENCY_US)
        flushJob =
            scope.launch {
                while (isActive) {
                    delay(FLUSH_INTERVAL_MS)
                    flushPending()
                }
            }
    }

    fun stop() {
        flushPending()
        workoutId = null
        flushJob?.cancel()
        flushJob = null
        WearDataRepository.updateLatestBpm(null)
        sensorManager.unregisterListener(this)
    }

    override fun onSensorChanged(event: SensorEvent?) {
        workoutId ?: return
        val bpm = event?.values?.firstOrNull() ?: return
        // The sensor gives 0 until it has a reading (the first of each
        // session, often) and nonsense off the wrist: never sent or shown.
        if (!isPlausibleBpm(bpm)) return
        // Readings arrive in bursts, so each is stamped from its own sensor
        // timestamp (elapsed-realtime nanoseconds), not the delivery time,
        // on the phone's clock like everything the watch sends.
        val ageMs = (SystemClock.elapsedRealtimeNanos() - event.timestamp) / 1_000_000
        val sample =
            WorkoutOuterClass.WorkoutHeartRatePoint
                .newBuilder()
                .setSampledAtMs(PhoneClock.nowMs() - ageMs.coerceIn(0L, MAX_SAMPLE_AGE_MS))
                .setBpm(bpm)
                .build()
        synchronized(pendingLock) {
            pendingSamples.add(sample)
        }
        WearDataRepository.updateLatestBpm(bpm)
    }

    override fun onAccuracyChanged(
        sensor: Sensor?,
        accuracy: Int,
    ) = Unit

    private fun hasRequiredPermissions(): Boolean {
        val bodySensorsGranted =
            ContextCompat.checkSelfPermission(
                context,
                android.Manifest.permission.BODY_SENSORS,
            ) == PackageManager.PERMISSION_GRANTED
        val readHeartRateGranted =
            ContextCompat.checkSelfPermission(
                context,
                "android.permission.health.READ_HEART_RATE",
            ) == PackageManager.PERMISSION_GRANTED
        return bodySensorsGranted || readHeartRateGranted
    }

    private fun flushPending() {
        val activeWorkoutId = workoutId ?: return
        val samples =
            synchronized(pendingLock) {
                if (pendingSamples.isEmpty()) {
                    return
                }
                pendingSamples.toList().also { pendingSamples.clear() }
            }

        val batch =
            Wearable.WearSensorBatch
                .newBuilder()
                .setBatchId(UUID.randomUUID().toString())
                .setWorkoutId(activeWorkoutId)
                .addAllHeartRate(samples)
                .build()

        WearSensorBatchOutbox.enqueue(context, batch)
        WearSensorBatchOutbox.flush(context)
    }

    private companion object {
        /** The lowest and highest bpm a heart gives: the phone's own bounds. */
        const val MIN_PLAUSIBLE_BPM = 25f
        const val MAX_PLAUSIBLE_BPM = 250f

        fun isPlausibleBpm(bpm: Float): Boolean = bpm in MIN_PLAUSIBLE_BPM..MAX_PLAUSIBLE_BPM

        const val FLUSH_INTERVAL_MS = 5_000L
        const val REPORT_LATENCY_US = 2_500_000

        // A reading is never held longer than the report latency; an age past
        // a few of those means the sensor clock isn't elapsedRealtime, so it
        // is ignored rather than trusted.
        const val MAX_SAMPLE_AGE_MS = 4 * REPORT_LATENCY_US / 1_000L
    }
}
