package com.brensch.schlift.wearbridge

import android.content.BroadcastReceiver
import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.database.Cursor
import android.net.Uri
import android.util.Base64
import android.util.Log
import java.util.UUID

/**
 * Debug builds only: the emulator test rig's stand-in for Play Services'
 * Data Layer, which needs the watch paired through the Wear OS companion
 * app (and so a Google account). See "Wear rig" in docs/android_dev.md.
 *
 * Turned on, every message the phone sends a watch (WearBridgeManager) is
 * written to logcat under [TAG] instead, and scripts/wear-rig-relay.sh on
 * the computer hands it to the watch emulator's relay receiver. The
 * watch's messages come back the same way into [DebugWearRelayReceiver],
 * which gives them to WearBridgeManager.onWearMessageReceived, the handler
 * WearEnvelopeListenerService gives the Data Layer's to. Everything but the
 * Play Services transport is the real code.
 */
object DebugWearRelay {
    const val TAG = "SchliftRelay"
    private const val PREFS = "debug_wear_relay"
    private const val KEY_ON = "on"

    // A logcat line holds about 4 KB: longer messages go in parts.
    private const val PART_CHARS = 3000

    fun isOn(context: Context): Boolean = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_ON, false)

    fun set(
        context: Context,
        on: Boolean,
    ) {
        context
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_ON, on)
            .commit()
        install(on)
    }

    fun install(on: Boolean) {
        WearBridgeManager.relay = if (on) ::send else null
        Log.i(TAG, "relay ${if (on) "on" else "off"}")
    }

    /** One line per part: `OUT <message id> <part> <parts> <path> <base64>`. */
    private fun send(
        path: String,
        bytes: ByteArray,
    ) {
        val encoded = Base64.encodeToString(bytes, Base64.NO_WRAP).ifEmpty { "-" }
        val id = UUID.randomUUID().toString()
        val parts = encoded.chunked(PART_CHARS)
        parts.forEachIndexed { i, part ->
            Log.i(TAG, "OUT $id ${i + 1} ${parts.size} $path $part")
        }
    }
}

/**
 * Turns the relay on or off (`--ez on true|false`), or takes one message
 * from the watch (`--es path <path> --es data <base64>`, `-` for empty).
 */
class DebugWearRelayReceiver : BroadcastReceiver() {
    override fun onReceive(
        context: Context,
        intent: Intent,
    ) {
        if (intent.hasExtra("on")) {
            DebugWearRelay.set(context, intent.getBooleanExtra("on", false))
        }
        val path = intent.getStringExtra("path") ?: return
        val encoded = intent.getStringExtra("data").orEmpty()
        val bytes = if (encoded == "-" || encoded.isEmpty()) ByteArray(0) else Base64.decode(encoded, Base64.DEFAULT)
        WearBridgeManager.onWearMessageReceived(context.applicationContext, WearBridgeManager.RELAY_NODE_ID, path, bytes)
    }
}

/**
 * Puts the relay back when the process starts, if the rig turned it on:
 * a provider is created before anything else in the app runs.
 */
class DebugWearRelayInstaller : ContentProvider() {
    override fun onCreate(): Boolean {
        val context = context ?: return false
        if (DebugWearRelay.isOn(context)) DebugWearRelay.install(true)
        return true
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?,
    ): Cursor? = null

    override fun getType(uri: Uri): String? = null

    override fun insert(
        uri: Uri,
        values: ContentValues?,
    ): Uri? = null

    override fun delete(
        uri: Uri,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?,
    ): Int = 0
}
