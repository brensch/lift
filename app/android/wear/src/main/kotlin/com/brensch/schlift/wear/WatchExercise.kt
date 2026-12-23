package com.brensch.schlift.wear

import android.content.Context
import android.util.Log
import androidx.health.services.client.ExerciseUpdateCallback
import androidx.health.services.client.HealthServices
import androidx.health.services.client.clearUpdateCallback
import androidx.health.services.client.data.Availability
import androidx.health.services.client.data.DataType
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
import kotlinx.coroutines.CancellationException
import java.util.concurrent.Executor

/**
 * The workout as the watch's own exercise (Health Services): its sensor hub
 * tracks strength training by itself and hands heart rate over in one go,
 * each second while the screen is lit, seldom while it is dimmed. It must be
 * listened to for as long as it runs: with no listener for five minutes the
 * watch ends it. One exercise runs on a watch at a time.
 */
class WatchExercise(
    context: Context,
    private val executor: Executor,
    private val onReading: (bpm: Float, bootMs: Long) -> Unit,
    private val onLost: (toAnotherApp: Boolean) -> Unit,
) {
    private val client = HealthServices.getClient(context).exerciseClient
    private val callback =
        object : ExerciseUpdateCallback {
            override fun onRegistered() = Unit

            override fun onRegistrationFailed(throwable: Throwable) {
                Log.w("SchliftWear", "Exercise not listened to", throwable)
                onLost(false)
            }

            override fun onExerciseUpdateReceived(update: ExerciseUpdate) {
                update.latestMetrics.getData(DataType.HEART_RATE_BPM).forEach {
                    onReading(it.value.toFloat(), it.timeDurationFromBoot.toMillis())
                }
                val state = update.exerciseStateInfo
                if (state.state.isEnded) {
                    Log.i("SchliftWear", "Exercise ended: ${state.endReason}")
                    onLost(state.endReason == ExerciseEndReason.AUTO_END_SUPERSEDED)
                }
            }

            override fun onLapSummaryReceived(lapSummary: ExerciseLapSummary) = Unit

            override fun onAvailabilityChanged(
                dataType: DataType<*, *>,
                availability: Availability,
            ) = Unit
        }

    /**
     * Starts it, or takes up the one this app left running (it was killed, or
     * updated). Another app's exercise under way ends as this one starts: the
     * person has started a workout here. False if the watch can't track
     * strength training's heart rate.
     */
    suspend fun start(): Boolean {
        val types = client.getCapabilities()
        if (ExerciseType.STRENGTH_TRAINING !in types.supportedExerciseTypes) return false
        val supported = types.getExerciseTypeCapabilities(ExerciseType.STRENGTH_TRAINING).supportedDataTypes
        if (DataType.HEART_RATE_BPM !in supported) return false
        val running = client.getCurrentExerciseInfo().exerciseTrackedStatus
        client.setUpdateCallback(executor, callback)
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
        Log.i("SchliftWear", "Exercise started (was $running)")
        return true
    }

    /** Asks for what the hub is holding. */
    suspend fun flushReadings() = quietly("flushed") { client.flush() }

    suspend fun end() {
        quietly("ended") { client.endExercise() }
        quietly("let go") { client.clearUpdateCallback(callback) }
    }

    private suspend fun quietly(
        what: String,
        block: suspend () -> Unit,
    ) = try {
        block()
    } catch (e: CancellationException) {
        throw e
    } catch (e: Exception) {
        // Ended already, by itself or by another app's.
        Log.w("SchliftWear", "Exercise not $what", e)
    }
}
