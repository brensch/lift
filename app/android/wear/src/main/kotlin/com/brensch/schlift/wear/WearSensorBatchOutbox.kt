package com.brensch.schlift.wear

import android.content.Context
import android.os.SystemClock
import android.util.Base64
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.json.JSONArray
import workout.v1.Wearable

object WearSensorBatchOutbox {
    private const val PREFS_NAME = "wear_sensor_batch_outbox"
    private const val KEY_BATCHES = "batches"

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val flushMutex = Mutex()

    // When each batch still waiting for its ack was last sent (elapsed time):
    // not sent again until the ack has had time to come.
    private val sentAt = HashMap<String, Long>()
    private const val RESEND_AFTER_MS = 30_000L

    fun enqueue(
        context: Context,
        batch: Wearable.WearSensorBatch,
    ) {
        val appContext = context.applicationContext
        synchronized(this) {
            val encodedBatches = loadEncodedBatches(appContext).toMutableList()
            val updated =
                encodedBatches
                    .filterNot { encoded ->
                        decodeBatch(encoded)?.batchId == batch.batchId
                    }.toMutableList()
            updated.add(encodeBatch(batch))
            persistEncodedBatches(appContext, updated)
            Log.d("SchliftWear", "Enqueued HR batch id=${batch.batchId} samples=${batch.heartRateCount}")
        }
    }

    fun acknowledge(
        context: Context,
        ack: Wearable.WearSensorBatchAck,
    ) {
        val appContext = context.applicationContext
        synchronized(this) {
            val updated =
                loadEncodedBatches(appContext).filterNot { encoded ->
                    decodeBatch(encoded)?.batchId == ack.batchId
                }
            sentAt.remove(ack.batchId)
            persistEncodedBatches(appContext, updated)
        }
        Log.d("SchliftWear", "Acked HR batch id=${ack.batchId}")
    }

    /** Sends what the phone hasn't acked; [onDone] once it has been handed over, or can't be. */
    fun flush(
        context: Context,
        onDone: () -> Unit = {},
    ) {
        val appContext = context.applicationContext
        scope.launch {
            try {
                send(appContext)
            } finally {
                onDone()
            }
        }
    }

    private suspend fun send(appContext: Context) {
        flushMutex.withLock {
            val encodedBatches =
                synchronized(this@WearSensorBatchOutbox) {
                    loadEncodedBatches(appContext)
                }
            if (encodedBatches.isEmpty()) return@withLock
            // One long sent and never acked: the phone's app isn't there to take
            // them. One is sent to see; its ack brings the next.
            val unheard = isUnheard(SystemClock.elapsedRealtime())
            for (encoded in encodedBatches) {
                val batch = decodeBatch(encoded) ?: continue
                val now = SystemClock.elapsedRealtime()
                val waiting = synchronized(this@WearSensorBatchOutbox) { sentAt[batch.batchId] }
                if (waiting != null && now - waiting < RESEND_AFTER_MS) continue
                // Before it goes: its ack can be here before the send returns.
                synchronized(this@WearSensorBatchOutbox) { sentAt[batch.batchId] = now }
                runCatching {
                    val sent =
                        WearTransport.sendToPhone(
                            appContext,
                            WearTransport.WEAR_TO_PHONE_SENSOR_BATCH_PATH,
                            batch.toByteArray(),
                        )
                    if (sent == 0) {
                        throw IllegalStateException("No connected phone node")
                    }
                    Log.d("SchliftWear", "Sent queued HR batch id=${batch.batchId} samples=${batch.heartRateCount}")
                }.onFailure {
                    Log.w("SchliftWear", "Failed sending queued HR batch id=${batch.batchId}", it)
                    synchronized(this@WearSensorBatchOutbox) { sentAt.remove(batch.batchId) }
                    return@withLock
                }
                if (unheard) return@withLock
            }
        }
    }

    private fun isUnheard(now: Long) = synchronized(this) { sentAt.values.any { now - it >= RESEND_AFTER_MS } }

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun loadEncodedBatches(context: Context): List<String> {
        val raw = prefs(context).getString(KEY_BATCHES, null) ?: return emptyList()
        return runCatching {
            val json = JSONArray(raw)
            List(json.length()) { index -> json.getString(index) }
        }.getOrElse {
            Log.w("SchliftWear", "Failed to decode stored HR outbox; clearing", it)
            prefs(context).edit().remove(KEY_BATCHES).apply()
            emptyList()
        }
    }

    private fun persistEncodedBatches(
        context: Context,
        encodedBatches: List<String>,
    ) {
        val json = JSONArray()
        encodedBatches.forEach(json::put)
        prefs(context).edit().putString(KEY_BATCHES, json.toString()).apply()
    }

    private fun encodeBatch(batch: Wearable.WearSensorBatch): String = Base64.encodeToString(batch.toByteArray(), Base64.NO_WRAP)

    private fun decodeBatch(encoded: String): Wearable.WearSensorBatch? =
        runCatching {
            Wearable.WearSensorBatch.parseFrom(Base64.decode(encoded, Base64.DEFAULT))
        }.getOrNull()
}
