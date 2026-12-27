package com.brensch.schlift.wearbridge

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.brensch.schlift.notifications.BookedNotifications
import com.google.android.gms.wearable.CapabilityClient
import com.google.android.gms.wearable.PutDataRequest
import com.google.android.gms.wearable.Wearable
import io.flutter.plugin.common.EventChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.launch
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withTimeoutOrNull
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.atomic.AtomicReference

object WearBridgeManager {
    const val PHONE_TO_WEAR_SNAPSHOT_PATH = "/schlift/phone/snapshot"
    const val PHONE_TO_WEAR_LAUNCH_PATH = "/schlift/phone/launch"
    const val PHONE_TO_WEAR_CLOCK_SYNC_PATH = "/schlift/phone/clock_sync"
    const val PHONE_TO_WEAR_SENSOR_BATCH_ACK_PATH = "/schlift/phone/sensor_batch_ack"
    const val WEAR_TO_PHONE_INTENT_PATH = "/schlift/wear/intent"
    const val WEAR_TO_PHONE_SENSOR_BATCH_PATH = "/schlift/wear/sensor_batch"
    const val WEAR_TO_PHONE_CLOCK_SYNC_PATH = "/schlift/wear/clock_sync"
    const val WEAR_TO_PHONE_SNAPSHOT_REQUEST_PATH = "/schlift/wear/snapshot_request"
    private const val PREFS = "schlift_wear_bridge"
    private const val WATCH_VERSION_KEY = "watch_version"

    /** The watch app's version, as it last said asking for a snapshot; null before any has. */
    fun watchVersion(context: Context): String? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(WATCH_VERSION_KEY, null)

    const val WEAR_APP_CAPABILITY = "lift_wear_companion"

    /** The watch's node id in messages the debug relay brings. */
    const val RELAY_NODE_ID = "debug-relay"

    // The backlog held for a Dart listener is bounded: a watch (or anything
    // posing as one) that floods messages while nothing is listening can't
    // grow these without end and exhaust the phone app.
    private const val SEND_TIMEOUT_MS = 5_000L
    private const val MAX_PENDING_INTENTS = 256
    private const val MAX_PENDING_SENSORS = 512

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val intentSinkRef = AtomicReference<EventChannel.EventSink?>(null)
    private val sensorSinkRef = AtomicReference<EventChannel.EventSink?>(null)
    private val pendingIntentPayloads = ConcurrentLinkedQueue<ByteArray>()

    // By batch id: the watch re-sends every unacked batch on each flush, so
    // this holds one copy of each. Touched only under sinkLock.
    private val pendingSensorPayloads = LinkedHashMap<String, ByteArray>()
    private val pendingClockSyncs = ConcurrentHashMap<String, CompletableDeferred<Long>>()
    private val lastSnapshotBytes = AtomicReference<ByteArray?>(null)

    // Messages arrive on a binder thread and the sinks are set on the main
    // thread: one lock keeps a message from landing in a queue just flushed.
    private val sinkLock = Any()

    /**
     * Stands in for Play Services' Data Layer while it is set: the emulator
     * test rig's relay (src/debug, DebugWearRelay.kt) sets it, and a script
     * on the computer carries each message to the watch emulator. Only the
     * debug build has code that sets it, so a release build always sends
     * through the Data Layer.
     */
    @Volatile
    var relay: ((path: String, bytes: ByteArray) -> Unit)? = null

    fun setIntentSink(sink: EventChannel.EventSink?) {
        synchronized(sinkLock) {
            intentSinkRef.set(sink)
            if (sink != null) {
                flushPendingIntentPayloads(sink)
            }
        }
    }

    fun setSensorSink(sink: EventChannel.EventSink?) {
        synchronized(sinkLock) {
            sensorSinkRef.set(sink)
            if (sink != null) {
                flushPendingSensorPayloads(sink)
            }
        }
    }

    /** Stops handing taps to [sink]; not one set since, a new engine's. */
    fun dropIntentSink(sink: EventChannel.EventSink?) {
        synchronized(sinkLock) { intentSinkRef.compareAndSet(sink, null) }
    }

    /** As [dropIntentSink], for heart rate. */
    fun dropSensorSink(sink: EventChannel.EventSink?) {
        synchronized(sinkLock) { sensorSinkRef.compareAndSet(sink, null) }
    }

    fun publishSnapshot(
        context: Context,
        bytes: ByteArray,
    ) {
        lastSnapshotBytes.set(bytes)
        relay?.let {
            it(PHONE_TO_WEAR_SNAPSHOT_PATH, sentNow(bytes))
            return
        }
        toSend.trySend(context.applicationContext to bytes)
    }

    /** The snapshot to send next: only the latest waits, and they go one at a time, in order. */
    private val toSend = Channel<Pair<Context, ByteArray>>(Channel.CONFLATED)

    init {
        scope.launch {
            for ((context, bytes) in toSend) {
                runCatching { sendSnapshot(context, bytes) }
                    .onFailure { Log.e("SchliftWearBridge", "Failed snapshot send", it) }
            }
        }
    }

    private suspend fun sendSnapshot(
        context: Context,
        bytes: ByteArray,
    ) {
        // Each with a limit: one that never came back would hold up all after it.
        val nodes = withTimeoutOrNull(SEND_TIMEOUT_MS) { Wearable.getNodeClient(context).connectedNodes.await() }.orEmpty()
        Log.d("SchliftWearBridge", "Publishing snapshot to ${nodes.size} node(s)")
        var missed = nodes.isEmpty()
        for (node in nodes) {
            val sent =
                runCatching {
                    withTimeoutOrNull(SEND_TIMEOUT_MS) {
                        sendTo(context, node.id, PHONE_TO_WEAR_SNAPSHOT_PATH, sentNow(bytes))
                        true
                    }
                }.onFailure { Log.e("SchliftWearBridge", "Failed snapshot send to node=${node.id}", it) }
            if (sent.getOrNull() != true) missed = true
        }
        // Kept with the Data Layer too when a message didn't go, or it says
        // the workout is over: a watch that misses it goes on tracking for
        // as long as this app isn't there to be asked.
        if (missed || saysOver(bytes)) {
            val item = PutDataRequest.create(PHONE_TO_WEAR_SNAPSHOT_PATH).setData(bytes).setUrgent()
            withTimeoutOrNull(SEND_TIMEOUT_MS) { Wearable.getDataClient(context).putDataItem(item).await() }
        }
    }

    private fun saysOver(bytes: ByteArray): Boolean {
        val snapshot =
            workout.v1.Wearable.WearWorkoutSnapshot
                .parseFrom(bytes)
        return snapshot.state == workout.v1.WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE &&
            snapshot.actionsList.none { it.type == workout.v1.Wearable.WearActionType.WEAR_ACTION_TYPE_END_WORKOUT }
    }

    /**
     * The snapshot as it leaves now: the watch reads this phone's clock from
     * it, and one held since before would put that clock behind.
     */
    private fun sentNow(snapshot: ByteArray): ByteArray =
        workout.v1.Wearable.WearWorkoutSnapshot
            .parseFrom(snapshot)
            .toBuilder()
            .setSentAtMs(System.currentTimeMillis())
            .build()
            .toByteArray()

    /**
     * Forget the held snapshot and any queued payloads. Called on sign-out so
     * a watch reconnecting (or asking for a snapshot) is never answered with
     * the previous account's workout.
     */
    fun clearSnapshot() {
        lastSnapshotBytes.set(null)
        synchronized(sinkLock) {
            pendingIntentPayloads.clear()
            pendingSensorPayloads.clear()
        }
    }

    suspend fun requestWatchAppOpen(context: Context): Int {
        relay?.let {
            it(PHONE_TO_WEAR_LAUNCH_PATH, ByteArray(0))
            return 1
        }
        val nodeClient = Wearable.getNodeClient(context)
        val messageClient = Wearable.getMessageClient(context)
        val nodes = runCatching { nodeClient.connectedNodes.await() }.getOrDefault(emptyList())
        var sent = 0
        for (node in nodes) {
            runCatching {
                messageClient.sendMessage(node.id, PHONE_TO_WEAR_LAUNCH_PATH, ByteArray(0)).await()
            }.onSuccess {
                sent += 1
            }.onFailure {
                Log.e("SchliftWearBridge", "Failed launch send to node=${node.id}", it)
            }
        }
        return sent
    }

    suspend fun requestWatchClockSync(context: Context): Map<String, Long>? {
        val nodeId =
            if (relay != null) {
                RELAY_NODE_ID
            } else {
                val nodes = runCatching { Wearable.getNodeClient(context).connectedNodes.await() }.getOrDefault(emptyList())
                nodes.firstOrNull()?.id ?: return null
            }
        val requestId = System.currentTimeMillis().toString()
        val deferred = CompletableDeferred<Long>()
        pendingClockSyncs[requestId] = deferred
        val sentAtMs = System.currentTimeMillis()
        return try {
            sendTo(context, nodeId, PHONE_TO_WEAR_CLOCK_SYNC_PATH, requestId.toByteArray())
            val watchTimeMs = withTimeoutOrNull(3000) { deferred.await() } ?: return null
            val receivedAtMs = System.currentTimeMillis()
            mapOf(
                "watchTimeMs" to watchTimeMs,
                "sentAtMs" to sentAtMs,
                "receivedAtMs" to receivedAtMs,
            )
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            // The watch went out of reach since it was found.
            Log.w("SchliftWearBridge", "Failed clock sync", e)
            null
        } finally {
            pendingClockSyncs.remove(requestId)
        }
    }

    suspend fun isWatchAppAvailable(context: Context): Boolean {
        if (relay != null) return true
        val capabilityClient = Wearable.getCapabilityClient(context)
        val capability =
            runCatching {
                capabilityClient
                    .getCapability(WEAR_APP_CAPABILITY, CapabilityClient.FILTER_REACHABLE)
                    .await()
            }.onFailure { Log.e("SchliftWearBridge", "Failed capability query", it) }
                .getOrNull()
                ?: return false
        return capability.nodes.isNotEmpty()
    }

    fun onWearMessageReceived(
        context: Context,
        sourceNodeId: String,
        path: String,
        bytes: ByteArray,
    ) {
        if (path == WEAR_TO_PHONE_SNAPSHOT_REQUEST_PATH) {
            if (bytes.isNotEmpty()) {
                context
                    .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit()
                    .putString(WATCH_VERSION_KEY, bytes.decodeToString())
                    .apply()
            }
            val snapshotBytes = lastSnapshotBytes.get() ?: return
            scope.launch {
                runCatching {
                    sendTo(context, sourceNodeId, PHONE_TO_WEAR_SNAPSHOT_PATH, sentNow(snapshotBytes))
                }.onFailure { Log.e("SchliftWearBridge", "Failed snapshot reply to node=$sourceNodeId", it) }
            }
            return
        }
        if (path == WEAR_TO_PHONE_CLOCK_SYNC_PATH) {
            val payload = bytes.decodeToString()
            val separator = payload.indexOf(':')
            if (separator > 0) {
                val requestId = payload.substring(0, separator)
                val watchTimeMs = payload.substring(separator + 1).toLongOrNull()
                if (watchTimeMs != null) {
                    pendingClockSyncs.remove(requestId)?.complete(watchTimeMs)
                }
            }
            return
        }
        when (path) {
            WEAR_TO_PHONE_INTENT_PATH -> {
                runCatching {
                    val intent =
                        workout.v1.Wearable.WearIntent
                            .parseFrom(bytes)
                    // None of the app's Dart is running: it hears of this only
                    // when it is next opened, and the rest is over now.
                    if (intentSinkRef.get() == null && endsRest(intent)) {
                        BookedNotifications.takeBack(context, BookedNotifications.REST)
                    }
                    emitIntent(bytes)
                    Log.d("SchliftWearBridge", "Received wear intent bytes=${bytes.size}")
                }.onFailure { Log.e("SchliftWearBridge", "Failed to parse wear intent", it) }
            }

            WEAR_TO_PHONE_SENSOR_BATCH_PATH -> {
                runCatching {
                    val batch =
                        workout.v1.Wearable.WearSensorBatch
                            .parseFrom(bytes)
                    // Acked only once Dart has it: queued here, it would die
                    // with the process, and the watch keeps it until acked.
                    if (emitSensor(batch.batchId, bytes)) {
                        sendSensorBatchAck(context, sourceNodeId, batch)
                    }
                    Log.d("SchliftWearBridge", "Received wear sensor batch id=${batch.batchId} bytes=${bytes.size}")
                }.onFailure { Log.e("SchliftWearBridge", "Failed to parse wear sensor batch", it) }
            }
        }
    }

    /** One message to one watch, through the relay while it is set. */
    private suspend fun sendTo(
        context: Context,
        nodeId: String,
        path: String,
        bytes: ByteArray,
    ) {
        val relay = relay
        if (relay != null) {
            relay(path, bytes)
            return
        }
        Wearable
            .getMessageClient(context)
            .sendMessage(nodeId, path, bytes)
            .await()
    }

    private fun sendSensorBatchAck(
        context: Context,
        sourceNodeId: String,
        batch: workout.v1.Wearable.WearSensorBatch,
    ) {
        if (batch.batchId.isBlank()) return
        val ack =
            workout.v1.Wearable.WearSensorBatchAck
                .newBuilder()
                .setBatchId(batch.batchId)
                .setWorkoutId(batch.workoutId)
                .build()
        scope.launch {
            runCatching { sendTo(context, sourceNodeId, PHONE_TO_WEAR_SENSOR_BATCH_ACK_PATH, ack.toByteArray()) }.onFailure {
                Log.e("SchliftWearBridge", "Failed sensor batch ack id=${batch.batchId}", it)
            }
        }
    }

    /** Whether [intent] starts a set, or ends the workout. */
    private fun endsRest(intent: workout.v1.Wearable.WearIntent): Boolean =
        intent.hasStartSet() ||
            intent.hasEndWorkout() ||
            (
                intent.hasTapSet() &&
                    intent.tapSet.seenState in
                    setOf(
                        workout.v1.Wearable.WearCircleState.WEAR_CIRCLE_STATE_PENDING,
                        workout.v1.Wearable.WearCircleState.WEAR_CIRCLE_STATE_NEXT,
                    )
            )

    private fun emitIntent(bytes: ByteArray) {
        synchronized(sinkLock) {
            val sink = intentSinkRef.get()
            if (sink == null) {
                // Drop the oldest once full, so the backlog stays bounded.
                while (pendingIntentPayloads.size >= MAX_PENDING_INTENTS) {
                    if (pendingIntentPayloads.poll() == null) break
                }
                pendingIntentPayloads.add(bytes)
                return
            }
            mainHandler.post { sink.success(bytes) }
        }
    }

    /**
     * Whether a Dart listener took [bytes]; otherwise they are queued for one,
     * once per [batchId] (a batch with no id is left to the watch to re-send).
     */
    private fun emitSensor(
        batchId: String,
        bytes: ByteArray,
    ): Boolean {
        synchronized(sinkLock) {
            val sink = sensorSinkRef.get()
            if (sink == null) {
                if (batchId.isNotBlank()) {
                    // Evict the oldest batch once full, so the backlog is bounded.
                    while (pendingSensorPayloads.size >= MAX_PENDING_SENSORS &&
                        !pendingSensorPayloads.containsKey(batchId)
                    ) {
                        val oldest = pendingSensorPayloads.keys.iterator()
                        if (!oldest.hasNext()) break
                        oldest.next()
                        oldest.remove()
                    }
                    pendingSensorPayloads[batchId] = bytes
                }
                return false
            }
            mainHandler.post { sink.success(bytes) }
            return true
        }
    }

    private fun flushPendingIntentPayloads(sink: EventChannel.EventSink) {
        var payload = pendingIntentPayloads.poll()
        while (payload != null) {
            val bytes = payload
            mainHandler.post { sink.success(bytes) }
            payload = pendingIntentPayloads.poll()
        }
    }

    private fun flushPendingSensorPayloads(sink: EventChannel.EventSink) {
        for (bytes in pendingSensorPayloads.values) {
            mainHandler.post { sink.success(bytes) }
        }
        pendingSensorPayloads.clear()
    }
}
