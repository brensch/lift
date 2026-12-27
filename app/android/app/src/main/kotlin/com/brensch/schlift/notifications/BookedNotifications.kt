package com.brensch.schlift.notifications

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver
import org.json.JSONArray
import org.json.JSONObject

/**
 * The notifications the plugin has booked for later, for when none of the
 * app's Dart is running to ask it: its list of them, and their alarms.
 */
object BookedNotifications {
    /** A rest's, or a timed set's: `restId` in `notification_service.dart`. */
    const val REST = 1

    /** The plugin's preferences file, and the list's key in it. */
    private const val LIST = "scheduled_notifications"

    /** [id] taken back if it is still to come; one that is showing stays. */
    fun takeBack(
        context: Context,
        id: Int,
    ) {
        val flags = PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        val receiver = Intent(context, ScheduledNotificationReceiver::class.java)
        PendingIntent.getBroadcast(context, id, receiver, flags)?.let {
            context.getSystemService(AlarmManager::class.java).cancel(it)
        }
        keep(context) { it.optInt("id") != id }
    }

    /**
     * The list with only those [wanted]; what can't be read goes. Whether
     * there is a list.
     */
    fun keep(
        context: Context,
        wanted: (JSONObject) -> Boolean,
    ): Boolean {
        val store = context.getSharedPreferences(LIST, Context.MODE_PRIVATE)
        val booked = store.getString(LIST, null) ?: return false
        val list = runCatching { JSONArray(booked) }.getOrDefault(JSONArray())
        val kept = (0 until list.length()).mapNotNull(list::optJSONObject).filter(wanted)
        store.edit().putString(LIST, JSONArray(kept).toString()).commit()
        return true
    }
}
