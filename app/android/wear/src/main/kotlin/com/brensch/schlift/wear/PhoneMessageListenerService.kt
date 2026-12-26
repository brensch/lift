package com.brensch.schlift.wear

import android.content.Context
import android.content.Intent
import android.util.Log
import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.WearableListenerService
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import workout.v1.Wearable

class PhoneMessageListenerService : WearableListenerService() {
    override fun onMessageReceived(messageEvent: MessageEvent) {
        if (!PhoneMessages.handle(this, messageEvent.path, messageEvent.data)) {
            super.onMessageReceived(messageEvent)
        }
    }

    /**
     * The latest snapshot, kept by the Data Layer when no message could carry
     * it: it comes once the watch is in reach, though the phone's app be gone.
     */
    override fun onDataChanged(events: DataEventBuffer) {
        for (event in events) {
            if (event.type != DataEvent.TYPE_CHANGED) continue
            val item = event.dataItem
            if (item.uri.path != WearTransport.PHONE_TO_WEAR_SNAPSHOT_PATH) continue
            item.data?.let { PhoneMessages.takeSnapshot(this, it, live = false) }
        }
    }
}

/**
 * What the watch does with a message from the phone, whichever way it came:
 * the Data Layer (PhoneMessageListenerService) or, in a debug build on an
 * emulator, the test rig's relay (src/debug, DebugRelay.kt).
 */
object PhoneMessages {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    /** Whether [path] is one of the phone's; the message is handled if so. */
    fun handle(
        context: Context,
        path: String,
        data: ByteArray,
    ): Boolean {
        Log.d("SchliftWear", "Wear message received path=$path bytes=${data.size}")
        when (path) {
            WearTransport.PHONE_TO_WEAR_LAUNCH_PATH -> launch(context)
            WearTransport.PHONE_TO_WEAR_CLOCK_SYNC_PATH -> replyClockSync(context, data)
            WearTransport.PHONE_TO_WEAR_SENSOR_BATCH_ACK_PATH -> acknowledge(context, data)
            WearTransport.PHONE_TO_WEAR_SNAPSHOT_PATH -> takeSnapshot(context, data, live = true)
            else -> return false
        }
        return true
    }

    private fun launch(context: Context) {
        Log.i("SchliftWear", "Phone requested watch activity launch")
        val intent =
            Intent(context, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
        runCatching { context.startActivity(intent) }
            .onFailure { Log.e("SchliftWear", "Failed to launch watch activity from phone request", it) }
    }

    private fun replyClockSync(
        context: Context,
        data: ByteArray,
    ) {
        val requestId = data.decodeToString()
        val payload = "$requestId:${System.currentTimeMillis()}".toByteArray()
        scope.launch {
            runCatching {
                WearTransport.sendToPhone(context, WearTransport.WEAR_TO_PHONE_CLOCK_SYNC_PATH, payload)
            }.onFailure {
                Log.e("SchliftWear", "Failed clock sync reply", it)
            }
        }
    }

    private fun acknowledge(
        context: Context,
        data: ByteArray,
    ) {
        runCatching {
            val ack = Wearable.WearSensorBatchAck.parseFrom(data)
            WearSensorBatchOutbox.acknowledge(context, ack)
            // It is taking them: the next.
            WearSensorBatchOutbox.flush(context)
        }.onFailure {
            Log.e("SchliftWear", "Failed to parse sensor batch ack", it)
        }
    }

    /** [live] when it was sent just now, and so says what the phone's clock is. */
    fun takeSnapshot(
        context: Context,
        data: ByteArray,
        live: Boolean,
    ) {
        runCatching {
            val snapshot = Wearable.WearWorkoutSnapshot.parseFrom(data)
            Log.d(
                "SchliftWear",
                "Parsed phone snapshot workoutId=${snapshot.workoutId} state=${snapshot.state} actions=${snapshot.actionsList.size}",
            )
            // One that came late says nothing of the workout now.
            if (!WearDataRepository.updateSnapshot(context, snapshot, live)) return@runCatching
            if (snapshot.isUnderWay()) {
                // Only push label updates when the FGS is already tracking.
                // Cold-start of the FGS only happens when the user opens the
                // watch app — MainActivity's snapshot collector handles that
                // path. We deliberately do NOT launch MainActivity here, since
                // snapshots arrive frequently and would re-foreground the app
                // every few seconds.
                if (WorkoutForegroundService.isRunning()) {
                    WorkoutForegroundService.startOrUpdate(
                        context,
                        workoutLabel = WearCopy.WORKOUT_IN_PROGRESS,
                        stateLabel = snapshot.youCard.stateLabel,
                        workoutId = snapshot.workoutId,
                        activeWorkout = true,
                    )
                }
            } else if (WorkoutForegroundService.isRunning()) {
                WorkoutForegroundService.stop(context)
            }
        }.onFailure { Log.e("SchliftWear", "Failed to take phone snapshot", it) }
        // The phone is in reach: what it hasn't had yet, of any workout.
        WearSensorBatchOutbox.flush(context)
    }
}

/** Whether the workout is still on: sets to do, or an End left to tap. */
internal fun Wearable.WearWorkoutSnapshot.isUnderWay(): Boolean =
    workoutId.isNotBlank() &&
        (
            state != workout.v1.WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE ||
                actionsList.any { it.type == Wearable.WearActionType.WEAR_ACTION_TYPE_END_WORKOUT }
        )
