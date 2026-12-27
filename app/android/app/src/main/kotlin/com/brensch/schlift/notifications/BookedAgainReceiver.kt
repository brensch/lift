package com.brensch.schlift.notifications

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver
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
        val nowMs = System.currentTimeMillis()
        if (!BookedNotifications.keep(context) { dueMs(it) > nowMs - LATE_MS }) return
        ScheduledNotificationBootReceiver().onReceive(context, intent)
    }

    private companion object {
        /** Overdue by more than this is too late to ring for. */
        const val LATE_MS = 60_000L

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
