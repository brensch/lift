package com.brensch.schlift.wear

import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.HandlerThread
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import androidx.core.content.ContextCompat
import androidx.core.content.edit
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.android.asCoroutineDispatcher
import kotlinx.coroutines.launch
import workout.v1.Wearable
import workout.v1.WorkoutOuterClass
import java.util.UUID

/**
 * Heart rate through a workout, to the phone. It comes from the watch's own
 * exercise ([WatchExercise]) and from nowhere else: with no exercise there is
 * no heart rate. The sensor hub keeps the readings while the watch sleeps and
 * hands them over, so nothing here wakes it. Everything runs on one thread of
 * its own.
 */
class HeartRateStreamer private constructor(
    private val context: Context,
) {
    private val thread = HandlerThread("heart-rate").apply { start() }
    private val handler = Handler(thread.looper)
    private val scope = CoroutineScope(SupervisorJob() + handler.asCoroutineDispatcher())
    private val exercise =
        WatchExercise(
            context,
            executor = handler::post,
            onReading = ::take,
            onNoReading = { WearDataRepository.updateLatestBpm(null) },
            onLost = ::onExerciseLost,
        )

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

    private var tracking = false

    // Nothing left running: not known until the first stop, as this app may
    // have been killed with an exercise under way.
    private var idle = false
    private var lastBootMs = 0L

    /**
     * Follows [workoutId]'s heart rate. Asked again with each snapshot, which
     * starts it if it isn't running: refused before, or ended since.
     */
    fun start(workoutId: String) =
        then {
            idle = false
            if (this.workoutId != workoutId) {
                // What was read in the workout before is that one's.
                sendPending()
                this.workoutId = workoutId
            }
            if (!hasPermission() || (tracking && exercise.isRunning())) return@then
            // Starting a workout takes the watch over from another app, once:
            // one started there since is the later choice, and is left alone
            // until it ends.
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            tracking = exercise.start(takeOver = prefs.getString(KEY_BEGAN, null) != workoutId)
            if (tracking) prefs.edit { putString(KEY_BEGAN, workoutId) }
        }

    /** Whether the face is lit: how often readings are sent. */
    fun setLit(lit: Boolean) =
        then {
            this.lit = lit
        }

    /** The workout is over: the exercise is ended and its last readings sent. */
    fun stop() {
        // Until it is done: nothing else keeps the watch awake for it.
        sending.acquire(STOP_HOLD_MS)
        then {
            if (!idle) {
                exercise.end()
                tracking = false
                idle = true
            }
            val sent = sendPending()
            workoutId = null
            WearDataRepository.updateLatestBpm(null)
            if (!sent && sending.isHeld) sending.release()
        }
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

    /** The exercise ended, the workout not over: see [start]. */
    private fun onExerciseLost() {
        tracking = false
        WearDataRepository.updateLatestBpm(null)
    }

    private fun take(
        bpm: Float,
        bootMs: Long,
    ) {
        // The sensor gives 0 until it has a reading (the first of each
        // session, often) and nonsense off the wrist: never sent or shown.
        if (!isPlausibleBpm(bpm) || workoutId == null) return
        // Listening to an exercise under way gives its last reading again.
        if (bootMs <= lastBootMs) return
        lastBootMs = bootMs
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

    /** Whether there was anything to send. */
    private fun sendPending(): Boolean {
        handler.removeCallbacks(send)
        val workoutId = workoutId
        if (workoutId == null || pending.isEmpty()) return false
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
        return true
    }

    private fun hasPermission(): Boolean =
        listOf(android.Manifest.permission.BODY_SENSORS, "android.permission.health.READ_HEART_RATE")
            .any { ContextCompat.checkSelfPermission(context, it) == PackageManager.PERMISSION_GRANTED }

    companion object {
        // One for as long as the app runs: a workout stopped and another
        // begun straight after take turns on it, where a second would find
        // the first's exercise still running and lose it.
        @Volatile
        private var shared: HeartRateStreamer? = null

        fun get(context: Context): HeartRateStreamer =
            shared ?: synchronized(this) {
                shared ?: HeartRateStreamer(context.applicationContext).also { shared = it }
            }

        private const val PREFS = "schlift_heart_rate"

        /** The last workout an exercise was started for. */
        private const val KEY_BEGAN = "began_workout"

        /** The lowest and highest bpm a heart gives: the phone's own bounds. */
        private const val MIN_PLAUSIBLE_BPM = 25f
        private const val MAX_PLAUSIBLE_BPM = 250f

        private fun isPlausibleBpm(bpm: Float): Boolean = bpm in MIN_PLAUSIBLE_BPM..MAX_PLAUSIBLE_BPM

        private const val LIT_SEND_MS = 10_000L
        private const val DIMMED_SEND_MS = 28_000L
        private const val BURST_MS = 150L
        private const val SEND_HOLD_MS = 5_000L
        private const val STOP_HOLD_MS = 15_000L

        // Asleep, readings wait in the hub until the watch wakes, so they can
        // be old; an age past this means the sensor's clock isn't the
        // watch's, so it is capped rather than trusted.
        private const val MAX_SAMPLE_AGE_MS = 2 * 60 * 60_000L
    }
}
