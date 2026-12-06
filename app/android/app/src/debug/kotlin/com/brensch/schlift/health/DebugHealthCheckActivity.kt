package com.brensch.schlift.health

import android.app.Activity
import android.os.Bundle
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.HeartRateRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.metadata.DataOrigin
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.time.Instant
import kotlin.reflect.KClass

/**
 * Debug builds only: what this app has in Health Connect, for the emulator
 * test rig (scripts/wear-rig-health-check.sh). It reads every exercise
 * session, active-calories record and heart-rate record the app wrote since
 * `since_ms`, writes them as JSON to files/health-check.json and finishes.
 *
 *     adb shell am start -W -n com.brensch.schlift.debug/com.brensch.schlift.health.DebugHealthCheckActivity --el since_ms <ms>
 *
 * An activity rather than a receiver: Health Connect only answers reads
 * from an app in the foreground. It starts no Flutter, so opening it runs
 * none of the app's own code (a save retried at launch would not run).
 */
class DebugHealthCheckActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val sinceMs = intent.getLongExtra("since_ms", 0L)
        val out = File(filesDir, "health-check.json")
        out.delete()
        CoroutineScope(Dispatchers.Main).launch {
            val result =
                try {
                    withContext(Dispatchers.IO) { read(sinceMs) }
                } catch (e: Exception) {
                    JSONObject().put("error", e.toString())
                }
            withContext(Dispatchers.IO) { out.writeText(result.toString()) }
            Log.i(TAG, "wrote ${out.path}")
            finish()
        }
    }

    private suspend fun read(sinceMs: Long): JSONObject {
        val client = HealthConnectClient.getOrCreate(this)
        val sessions =
            readAll(client, ExerciseSessionRecord::class, sinceMs).map {
                record(it)
                    .put("startMs", it.startTime.toEpochMilli())
                    .put("endMs", it.endTime.toEpochMilli())
                    .put("exerciseType", it.exerciseType)
                    .put("title", it.title ?: JSONObject.NULL)
            }
        val calories =
            readAll(client, ActiveCaloriesBurnedRecord::class, sinceMs).map {
                record(it)
                    .put("startMs", it.startTime.toEpochMilli())
                    .put("endMs", it.endTime.toEpochMilli())
                    .put("kcal", it.energy.inKilocalories)
            }
        val heartRate =
            readAll(client, HeartRateRecord::class, sinceMs).map {
                val samples = JSONArray()
                it.samples.forEach { s ->
                    samples.put(JSONArray().put(s.time.toEpochMilli()).put(s.beatsPerMinute))
                }
                record(it)
                    .put("startMs", it.startTime.toEpochMilli())
                    .put("endMs", it.endTime.toEpochMilli())
                    .put("samples", samples)
            }
        return JSONObject()
            .put("readAtMs", System.currentTimeMillis())
            .put("sessions", JSONArray(sessions))
            .put("calories", JSONArray(calories))
            .put("heartRate", JSONArray(heartRate))
    }

    private fun record(r: Record): JSONObject =
        JSONObject()
            .put("id", r.metadata.id)
            .put("clientRecordId", r.metadata.clientRecordId ?: JSONObject.NULL)
            .put("lastModifiedMs", r.metadata.lastModifiedTime.toEpochMilli())

    private suspend fun <T : Record> readAll(
        client: HealthConnectClient,
        type: KClass<T>,
        sinceMs: Long,
    ): List<T> {
        val records = mutableListOf<T>()
        var pageToken: String? = null
        do {
            val response =
                client.readRecords(
                    ReadRecordsRequest(
                        recordType = type,
                        timeRangeFilter = TimeRangeFilter.after(Instant.ofEpochMilli(sinceMs)),
                        dataOriginFilter = setOf(DataOrigin(packageName)),
                        pageToken = pageToken,
                    ),
                )
            records += response.records
            pageToken = response.pageToken
        } while (pageToken != null)
        return records
    }

    private companion object {
        const val TAG = "SchliftHealthCheck"
    }
}
