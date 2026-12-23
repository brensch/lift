package com.brensch.schlift.wear

import android.content.Context
import android.os.SystemClock
import android.util.Log
import androidx.health.services.client.ExerciseUpdateCallback
import androidx.health.services.client.HealthServices
import androidx.health.services.client.clearUpdateCallback
import androidx.health.services.client.data.Availability
import androidx.health.services.client.data.DataType
import androidx.health.services.client.data.DataTypeAvailability
import androidx.health.services.client.data.ExerciseConfig
import androidx.health.services.client.data.ExerciseEndReason
import androidx.health.services.client.data.ExerciseLapSummary
import androidx.health.services.client.data.ExerciseTrackedStatus
import androidx.health.services.client.data.ExerciseType
import androidx.health.services.client.data.ExerciseUpdate
import androidx.health.services.client.endExercise
import androidx.health.services.client.flush
import androidx.health.services.client.getCapabilities
import androidx.health.services.client.getCurrentExerciseInfo
import androidx.health.services.client.startExercise
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withTimeoutOrNull
import java.util.concurrent.Executor

/**
 * The workout as the watch's own exercise (Health Services): its sensor hub
 * tracks strength training by itself and hands heart rate over in one go,
 * each second while the screen is lit, seldom while it is dimmed. It must be
 * listened to for as long as it runs: with no listener for five minutes the
 * watch ends it. One exercise runs on a watch at a time.
 *
 * Nothing here throws or waits for ever: Health Services is another process,
 * which can die or not answer. Used on [executor]'s thread.
 */
class WatchExercise(
    context: Context,
    private val executor: Executor,
    private val onReading: (bpm: Float, bootMs: Long) -> Unit,
    private val onNoReading: () -> Unit,
    private val onLost: () -> Unit,
) {
    private val client = HealthServices.getClient(context).exerciseClient

    // The exercise under way's; one let go says nothing of the next.
    private var current: Listener? = null
    private var heardAt = 0L

    private inner class Listener : ExerciseUpdateCallback {
        val ended = CompletableDeferred<Unit>()

        override fun onRegistered() = Unit

        override fun onRegistrationFailed(throwable: Throwable) {
            Log.w("SchliftWear", "Exercise not listened to", throwable)
            lost()
        }

        override fun onExerciseUpdateReceived(update: ExerciseUpdate) {
            heardAt = SystemClock.elapsedRealtime()
            update.latestMetrics.getData(DataType.HEART_RATE_BPM).forEach {
                onReading(it.value.toFloat(), it.timeDurationFromBoot.toMillis())
            }
            val state = update.exerciseStateInfo
            if (!state.state.isEnded) return
            Log.i("SchliftWear", "Exercise ended: ${state.endReason}")
            ended.complete(Unit)
            lost()
        }

        private fun lost() {
            if (this !== current) return
            current = null
            onLost()
        }

        override fun onLapSummaryReceived(lapSummary: ExerciseLapSummary) = Unit

        override fun onAvailabilityChanged(
            dataType: DataType<*, *>,
            availability: Availability,
        ) {
            // Off the wrist, or the sensor finding the beat again.
            if (dataType == DataType.HEART_RATE_BPM && availability != DataTypeAvailability.AVAILABLE) onNoReading()
        }
    }

    /**
     * Starts it, or takes up the one this app left running (it was killed, or
     * updated). Another app's under way ends as this one starts, if
     * [takeOver]. False if it is left alone, or the watch can't track
     * strength training's heart rate, or didn't answer.
     */
    suspend fun start(takeOver: Boolean): Boolean =
        asked("started") {
            val types = client.getCapabilities()
            if (ExerciseType.STRENGTH_TRAINING !in types.supportedExerciseTypes) return@asked false
            val supported = types.getExerciseTypeCapabilities(ExerciseType.STRENGTH_TRAINING).supportedDataTypes
            if (DataType.HEART_RATE_BPM !in supported) return@asked false
            val running = client.getCurrentExerciseInfo().exerciseTrackedStatus
            if (running == ExerciseTrackedStatus.OTHER_APP_IN_PROGRESS && !takeOver) return@asked false
            val listener = Listener()
            current = listener
            client.setUpdateCallback(executor, listener)
            if (running != ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS) {
                client.startExercise(
                    ExerciseConfig(
                        exerciseType = ExerciseType.STRENGTH_TRAINING,
                        dataTypes = setOf(DataType.HEART_RATE_BPM),
                        isAutoPauseAndResumeEnabled = false,
                        isGpsEnabled = false,
                    ),
                )
            }
            heardAt = SystemClock.elapsedRealtime()
            Log.i("SchliftWear", "Exercise started (was $running)")
            // Unless it was lost meanwhile.
            current === listener
        } == true

    /**
     * Whether it is still under way. Asked of the watch only once it has been
     * quiet for longer than it ever holds readings: Health Services started
     * again without it says nothing.
     */
    suspend fun isRunning(): Boolean {
        if (SystemClock.elapsedRealtime() - heardAt < QUIET_MS) return true
        val ours = asked("found") { client.getCurrentExerciseInfo().exerciseTrackedStatus }
        return ours == ExerciseTrackedStatus.OWNED_EXERCISE_IN_PROGRESS
    }

    /**
     * Ends it, once the hub has handed over what it holds. Asked whether or
     * not one is known of: it may have started without the answer coming, or
     * before the app was killed. Another app's is not ended by this.
     */
    suspend fun end() {
        val listener = current
        current = null
        asked("ended") {
            client.endExercise()
            // Its last update brings the last readings.
            listener?.ended?.await()
        }
        if (listener != null) asked("let go") { client.clearUpdateCallback(listener) }
    }

    private suspend fun <T> asked(
        what: String,
        ask: suspend () -> T,
    ): T? =
        try {
            withTimeoutOrNull(ANSWER_MS) { ask() }
        } catch (e: Exception) {
            // Health Services dying cancels what it was asked, which is not
            // this work being cancelled.
            currentCoroutineContext().ensureActive()
            Log.w("SchliftWear", "Exercise not $what", e)
            null
        }

    private companion object {
        const val ANSWER_MS = 5_000L
        const val QUIET_MS = 4 * 60_000L
    }
}
