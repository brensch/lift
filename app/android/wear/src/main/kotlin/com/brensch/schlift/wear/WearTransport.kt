package com.brensch.schlift.wear

import android.content.Context
import com.google.android.gms.wearable.Wearable
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withContext

object WearTransport {
    const val PHONE_TO_WEAR_SNAPSHOT_PATH = "/schlift/phone/snapshot"
    const val PHONE_TO_WEAR_LAUNCH_PATH = "/schlift/phone/launch"
    const val PHONE_TO_WEAR_CLOCK_SYNC_PATH = "/schlift/phone/clock_sync"
    const val PHONE_TO_WEAR_SENSOR_BATCH_ACK_PATH = "/schlift/phone/sensor_batch_ack"
    const val WEAR_TO_PHONE_INTENT_PATH = "/schlift/wear/intent"
    const val WEAR_TO_PHONE_SENSOR_BATCH_PATH = "/schlift/wear/sensor_batch"
    const val WEAR_TO_PHONE_CLOCK_SYNC_PATH = "/schlift/wear/clock_sync"
    const val WEAR_TO_PHONE_SNAPSHOT_REQUEST_PATH = "/schlift/wear/snapshot_request"

    /**
     * Stands in for Play Services' Data Layer while it is set: the emulator
     * test rig's relay (src/debug, DebugRelay.kt) sets it, and a script on
     * the computer carries each message to the phone emulator. Only the
     * debug build has code that sets it, so a release build always sends
     * through the Data Layer.
     */
    @Volatile
    var relay: ((path: String, payload: ByteArray) -> Unit)? = null

    /**
     * Asks the phone for its snapshot, saying which watch app asks
     * ("26.51.4 (1160)"), which the phone shows in its build info. A phone
     * from before reads no payload.
     */
    suspend fun requestSnapshot(context: Context): Int {
        val info = context.packageManager.getPackageInfo(context.packageName, 0)
        val version = "${info.versionName} (${info.longVersionCode})"
        return sendToPhone(context, WEAR_TO_PHONE_SNAPSHOT_REQUEST_PATH, version.encodeToByteArray())
    }

    suspend fun sendToPhone(
        context: Context,
        path: String,
        payload: ByteArray,
    ): Int {
        relay?.let {
            it(path, payload)
            return 1
        }
        val nodeClient = Wearable.getNodeClient(context)
        val messageClient = Wearable.getMessageClient(context)
        val nodes = nodeClient.connectedNodes.await()
        var sent = 0
        for (node in nodes) {
            withContext(Dispatchers.IO) {
                messageClient.sendMessage(node.id, path, payload).await()
            }
            sent += 1
        }
        return sent
    }
}
