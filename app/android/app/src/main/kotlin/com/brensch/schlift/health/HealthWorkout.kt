package com.brensch.schlift.health

import android.content.Context
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.metadata.Device
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.Energy
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import java.time.Instant
import java.time.ZoneId

/**
 * A finished workout into Health Connect in one insert: the exercise
 * session, the energy it burned and its heart rate, all or nothing. The
 * "schlift/health_workout" channel's `write` (lib/services/health_service.dart).
 *
 * The energy is active calories, burned by the training over resting, which
 * is what a session's calories are: a total would include the resting
 * energy the watch already records each minute. The heart rate is series
 * records of many samples each, not a record per beat.
 *
 * Every record has a client id from the workout's, so writing the workout
 * again replaces it rather than adding a copy: the app retries a write it
 * never heard back from (lib/services/health_saves.dart).
 */
object HealthWorkout {
    /** At most this long per heart-rate record: a session is a few of them. */
    private const val HEART_RATE_RECORD_MS = 10 * 60 * 1000L

    /**
     * Where writes run: the app's process, not the activity, so a write
     * under way finishes if the activity goes first.
     */
    val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** Health Connect can't be written here: not on this phone. */
    class Unavailable : Exception("Health Connect is not available")

    suspend fun write(
        context: Context,
        workoutId: String,
        startMs: Long,
        endMs: Long,
        title: String,
        activeKcal: Double,
        heartRateAtMs: LongArray,
        heartRateBpm: IntArray,
    ) {
        require(endMs > startMs) { "a workout ends after it starts" }
        require(heartRateAtMs.size == heartRateBpm.size) { "a time for each beat" }
        when (HealthConnectClient.getSdkStatus(context)) {
            HealthConnectClient.SDK_AVAILABLE -> Unit

            // There, but too old: updated, it takes the workout at a later try.
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> error("Health Connect needs an update")

            else -> throw Unavailable()
        }
        val zone = ZoneId.systemDefault().rules
        val start = Instant.ofEpochMilli(startMs)
        val end = Instant.ofEpochMilli(endMs)
        val phone = Device(type = Device.TYPE_PHONE)
        val watch = Device(type = Device.TYPE_WATCH)
        val id = "schlift_workout_$workoutId"
        val records =
            mutableListOf<Record>(
                ExerciseSessionRecord(
                    startTime = start,
                    startZoneOffset = zone.getOffset(start),
                    endTime = end,
                    endZoneOffset = zone.getOffset(end),
                    exerciseType = ExerciseSessionRecord.EXERCISE_TYPE_STRENGTH_TRAINING,
                    title = title,
                    metadata =
                        Metadata.activelyRecorded(
                            device = phone,
                            clientRecordId = id,
                            clientRecordVersion = 1,
                        ),
                ),
            )
        // One of them declined leaves the others: the workout goes without it.
        val client = HealthConnectClient.getOrCreate(context)
        val granted = client.permissionController.getGrantedPermissions()
        val caloriesAllowed = HealthPermission.getWritePermission(ActiveCaloriesBurnedRecord::class) in granted
        val heartRateAllowed = HealthPermission.getWritePermission(HeartRateRecord::class) in granted
        if (activeKcal > 0 && caloriesAllowed) {
            records.add(
                ActiveCaloriesBurnedRecord(
                    startTime = start,
                    startZoneOffset = zone.getOffset(start),
                    endTime = end,
                    endZoneOffset = zone.getOffset(end),
                    energy = Energy.kilocalories(activeKcal),
                    metadata =
                        Metadata.activelyRecorded(
                            device = phone,
                            clientRecordId = "$id:active",
                            clientRecordVersion = 1,
                        ),
                ),
            )
        }
        // The beats in time order, cut into records of at most ten minutes.
        val order =
            heartRateAtMs.indices
                .filter { heartRateAllowed && heartRateBpm[it] > 0 && heartRateAtMs[it] in startMs until endMs }
                .sortedBy { heartRateAtMs[it] }
        var chunk = 0
        var from = 0
        while (from < order.size) {
            val firstAt = heartRateAtMs[order[from]]
            var to = from
            while (to < order.size && heartRateAtMs[order[to]] - firstAt < HEART_RATE_RECORD_MS) to++
            val samples =
                (from until to).map { i ->
                    HeartRateRecord.Sample(
                        time = Instant.ofEpochMilli(heartRateAtMs[order[i]]),
                        beatsPerMinute = heartRateBpm[order[i]].toLong(),
                    )
                }
            val recordStart = samples.first().time
            // A record ends after it starts: a second past its last beat,
            // but never past the session's end (every beat is before it).
            val recordEnd = minOf(samples.last().time.plusMillis(1000), end)
            records.add(
                HeartRateRecord(
                    startTime = recordStart,
                    startZoneOffset = zone.getOffset(recordStart),
                    endTime = recordEnd,
                    endZoneOffset = zone.getOffset(recordEnd),
                    samples = samples,
                    metadata =
                        Metadata.activelyRecorded(
                            device = watch,
                            clientRecordId = "$id:hr:$chunk",
                            clientRecordVersion = 1,
                        ),
                ),
            )
            chunk++
            from = to
        }
        client.insertRecords(records)
    }
}
