package com.brensch.schlift.notifications

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
import org.json.JSONArray
import org.json.JSONObject
import java.time.LocalDateTime
import java.time.ZoneId

/**
 * Books the notifications for later again once the phone has restarted or
 * the app has been updated, either of which can drop its alarms.
 *
 * The plugin has a receiver for this, which rings at once for whatever came
 * due meanwhile: yesterday's rest, in the morning. Those are dropped first,
 * and the plugin's books the rest.
 */
class BookedAgainReceiver : BroadcastReceiver() {
    override fun onReceive(
        context: Context,
        intent: Intent,
    ) {
        if (intent.action !in setOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED)) return
        val store = context.getSharedPreferences(BOOKED, Context.MODE_PRIVATE)
        val booked = store.getString(BOOKED, null) ?: return
        store.edit().putString(BOOKED, stillToCome(booked, System.currentTimeMillis())).commit()
        ScheduledNotificationBootReceiver().onReceive(context, intent)
    }

    private companion object {
        /** The plugin's preferences file, and the list's key in it. */
        const val BOOKED = "scheduled_notifications"

        /** Overdue by more than this is too late to ring for. */
        const val LATE_MS = 60_000L

        /** The plugin's list without what is overdue, or can't be read. */
        fun stillToCome(
            booked: String,
            nowMs: Long,
        ): String {
            val list = runCatching { JSONArray(booked) }.getOrDefault(JSONArray())
            val kept = (0 until list.length()).mapNotNull(list::optJSONObject).filter { dueMs(it) > nowMs - LATE_MS }
            return JSONArray(kept).toString()
        }

        private fun dueMs(notification: JSONObject): Long =
            runCatching {
                LocalDateTime
                    .parse(notification.getString("scheduledDateTime"))
                    .atZone(ZoneId.of(notification.getString("timeZoneName")))
                    .toInstant()
                    .toEpochMilli()
            }.getOrDefault(0)
    }
}
