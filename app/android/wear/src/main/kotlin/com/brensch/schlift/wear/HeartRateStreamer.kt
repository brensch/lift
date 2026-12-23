package com.brensch.schlift.wear

import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.HandlerThread
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.android.asCoroutineDispatcher
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull
import workout.v1.Wearable
import workout.v1.WorkoutOuterClass
import java.util.UUID

/**
 * Heart rate through a workout, to the phone. It comes from the watch's own
 * exercise ([WatchExercise]); where there can't be one, or it ends before
 * the workout does (another app started its own), from the sensor. Either
 * way the sensor hub keeps the readings while the watch sleeps and hands
 * them over when it is next awake, so nothing here wakes it. Everything
 * runs on one thread of its own.
 */
class HeartRateStreamer(
    private val context: Context,
) {
    private val thread = HandlerThread("heart-rate").apply { start() }
    private val handler = Handler(thread.looper)
    private val scope = CoroutineScope(SupervisorJob() + handler.asCoroutineDispatcher())
    private val exercise = WatchExercise(context, handler::post, ::take, ::onExerciseLost)
    private val sensor = HeartRateSensor(context, handler, ::take)

    // Held from a batch's arrival until it is handed to the Data Layer:
    // nothing else keeps the watch awake that long.
    private val sending =
        (context.getSystemService(Context.POWER_SERVICE) as PowerManager)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "schlift:heart-rate")
            .apply { setReferenceCounted(false) }

    private val pending = mutableListOf<WorkoutOuterClass.WorkoutHeartRatePoint>()
    private var workoutId: String? = null
    private var lit = false
    private var sentAt = 0L
    private val send = Runnable { sendPending() }

    // Starting and stopping one after the other: each waits for the last.
    private var work: Job? = null

    private enum class Source { NONE, EXERCISE, SENSOR }

    private var source = Source.NONE

    /** Follows [workoutId]'s heart rate; asked again for the same one, nothing changes unless it isn't being read. */
    fun start(workoutId: String) =
        then {
            if (this.workoutId != workoutId) {
                // What was read in the workout before is that one's.
                sendPending()
                this.workoutId = workoutId
            }
            if (source != Source.NONE || !hasPermission()) return@then
            val exercising =
                try {
                    exercise.start()
                } catch (e: CancellationException) {
                    throw e
                } catch (e: Exception) {
                    Log.w("SchliftWear", "No exercise, reading the sensor", e)
                    false
                }
            source =
                when {
                    exercising -> Source.EXERCISE
                    sensor.start(lit) -> Source.SENSOR
                    else -> Source.NONE
                }
        }

    /** Whether the face is lit: how often the readings are wanted. */
    fun setLit(lit: Boolean) =
        then {
            if (this.lit == lit) return@then
            this.lit = lit
            if (source == Source.SENSOR) sensor.start(lit)
        }

    /** The workout is over: what the hub still holds is sent, then the exercise ended. */
    fun stop() =
        then {
            if (workoutId == null) return@then
            withTimeoutOrNull(FLUSH_WAIT_MS) {
                when (source) {
                    Source.EXERCISE -> exercise.flushReadings()
                    Source.SENSOR -> sensor.flush()
                    Source.NONE -> Unit
                }
            }
            if (source == Source.EXERCISE) exercise.end()
            sensor.stop()
            source = Source.NONE
            sendPending()
            workoutId = null
            WearDataRepository.updateLatestBpm(null)
        }

    /** [stop], and the thread let go. */
    fun close() {
        stop()
        then { thread.quitSafely() }
    }

    private fun then(block: suspend () -> Unit) {
        handler.post {
            val last = work
            work =
                scope.launch {
                    last?.join()
                    block()
                }
        }
    }

    /** The exercise ended by itself, the workout not over: another app's took its place, most likely. */
    private fun onExerciseLost() =
        then {
            if (source != Source.EXERCISE) return@then
            source = if (workoutId != null && sensor.start(lit)) Source.SENSOR else Source.NONE
        }

    private fun take(
        bpm: Float,
        bootMs: Long,
    ) {
        // The sensor gives 0 until it has a reading (the first of each
        // session, often) and nonsense off the wrist: never sent or shown.
        if (!isPlausibleBpm(bpm) || workoutId == null) return
        // Readings arrive in bursts, so each is stamped with when it was
        // taken (since the watch started), not when it came, on the phone's
        // clock like everything the watch sends.
        val ageMs = (SystemClock.elapsedRealtime() - bootMs).coerceIn(0L, MAX_SAMPLE_AGE_MS)
        pending +=
            WorkoutOuterClass.WorkoutHeartRatePoint
                .newBuilder()
                .setSampledAtMs(PhoneClock.nowMs() - ageMs)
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

    private fun hasPermission(): Boolean =
        listOf(android.Manifest.permission.BODY_SENSORS, "android.permission.health.READ_HEART_RATE")
            .any { ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED }

    private companion object {
        /** The lowest and highest bpm a heart gives: the phone's own bounds. */
        const val MIN_PLAUSIBLE_BPM = 25f
        const val MAX_PLAUSIBLE_BPM = 250f

        fun isPlausibleBpm(bpm: Float): Boolean = bpm in MIN_PLAUSIBLE_BPM..MAX_PLAUSIBLE_BPM

        const val LIT_SEND_MS = 10_000L
        const val DIMMED_SEND_MS = 28_000L
        const val BURST_MS = 150L
        const val SEND_HOLD_MS = 5_000L
        const val FLUSH_WAIT_MS = 2_000L

        // Asleep, readings wait in the hub until the watch wakes, so they can
        // be old; an age past this means the sensor's clock isn't the
        // watch's, so it is capped rather than trusted.
        const val MAX_SAMPLE_AGE_MS = 2 * 60 * 60_000L
    }
}
