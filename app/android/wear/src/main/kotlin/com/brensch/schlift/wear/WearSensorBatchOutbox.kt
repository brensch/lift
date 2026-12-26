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

    // The last batch, while the phone hasn't been sent it: more of its
    // workout's readings join it, so an hour out of reach is a batch or two
    // and not a hundred, each with its own message and ack.
    private var openBatchId: String? = null

    fun enqueue(
        context: Context,
        batch: Wearable.WearSensorBatch,
    ) {
        val appContext = context.applicationContext
        synchronized(this) {
            val batches = load(appContext)
            val joined = batches.adding(batch, openBatchId)
            if (joined.size > batches.size) openBatchId = batch.batchId
            persist(appContext, joined)
            Log.d("SchliftWear", "Enqueued HR batch id=${batch.batchId} samples=${batch.heartRateCount}")
        }
    }

    fun acknowledge(
        context: Context,
        ack: Wearable.WearSensorBatchAck,
    ) {
        val appContext = context.applicationContext
        synchronized(this) {
            sentAt.remove(ack.batchId)
            persist(appContext, load(appContext).filterNot { it.batchId == ack.batchId })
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
            // One long sent and never acked: the phone's app isn't there to take
            // them. One is sent to see; its ack brings the next.
            val unheard = isUnheard(SystemClock.elapsedRealtime())
            while (true) {
                val batch = takeNext(appContext) ?: return@withLock
                val sent =
                    runCatching {
                        WearTransport.sendToPhone(appContext, WearTransport.WEAR_TO_PHONE_SENSOR_BATCH_PATH, batch.toByteArray())
                    }.onFailure { Log.w("SchliftWear", "Failed sending queued HR batch id=${batch.batchId}", it) }
                if ((sent.getOrNull() ?: 0) == 0) {
                    putBack(batch, neverLeft = sent.isSuccess)
                    return@withLock
                }
                Log.d("SchliftWear", "Sent queued HR batch id=${batch.batchId} samples=${batch.heartRateCount}")
                if (unheard) return@withLock
            }
        }
    }

    /** The next batch not waiting for its ack: sent from now on, so nothing joins it any more. */
    @Synchronized
    private fun takeNext(context: Context): Wearable.WearSensorBatch? {
        val now = SystemClock.elapsedRealtime()
        val next = load(context).firstOrNull { now - (sentAt[it.batchId] ?: -RESEND_AFTER_MS) >= RESEND_AFTER_MS } ?: return null
        // Before it goes: its ack can be here before the send returns.
        sentAt[next.batchId] = now
        if (openBatchId == next.batchId) openBatchId = null
        return next
    }

    /** It couldn't go. With no phone there to send it to ([neverLeft]) more may join it again. */
    @Synchronized
    private fun putBack(
        batch: Wearable.WearSensorBatch,
        neverLeft: Boolean,
    ) {
        sentAt.remove(batch.batchId)
        if (neverLeft && openBatchId == null) openBatchId = batch.batchId
    }

    private fun isUnheard(now: Long) = synchronized(this) { sentAt.values.any { now - it >= RESEND_AFTER_MS } }

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun load(context: Context): List<Wearable.WearSensorBatch> {
        val raw = prefs(context).getString(KEY_BATCHES, null) ?: return emptyList()
        return runCatching {
            val json = JSONArray(raw)
            List(json.length()) { index -> json.getString(index) }.mapNotNull(::decodeBatch)
        }.getOrElse {
            Log.w("SchliftWear", "Failed to decode stored HR outbox; clearing", it)
            prefs(context).edit().remove(KEY_BATCHES).apply()
            emptyList()
        }
    }

    private fun persist(
        context: Context,
        batches: List<Wearable.WearSensorBatch>,
    ) {
        val json = JSONArray()
        batches.forEach { json.put(encodeBatch(it)) }
        prefs(context).edit().putString(KEY_BATCHES, json.toString()).apply()
    }

    private fun encodeBatch(batch: Wearable.WearSensorBatch): String = Base64.encodeToString(batch.toByteArray(), Base64.NO_WRAP)

    private fun decodeBatch(encoded: String): Wearable.WearSensorBatch? =
        runCatching {
            Wearable.WearSensorBatch.parseFrom(Base64.decode(encoded, Base64.DEFAULT))
        }.getOrNull()
}

/** About 14 KB, well inside a message. */
internal const val MAX_READINGS = 1000

/**
 * These with [batch]: its readings joined to the last one's, if that is the one
 * still [open], of the same workout, and has room.
 */
internal fun List<Wearable.WearSensorBatch>.adding(
    batch: Wearable.WearSensorBatch,
    open: String?,
): List<Wearable.WearSensorBatch> {
    val last = lastOrNull()
    if (last == null ||
        last.batchId != open ||
        last.workoutId != batch.workoutId ||
        last.heartRateCount + batch.heartRateCount > MAX_READINGS
    ) {
        return this + batch
    }
    return dropLast(1) + last.toBuilder().addAllHeartRate(batch.heartRateList).build()
}
