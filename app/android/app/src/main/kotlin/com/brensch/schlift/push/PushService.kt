package com.brensch.schlift.push

import android.Manifest
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.brensch.schlift.R
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import org.json.JSONObject

// / A message the server sent, heard by the app. A silent one (no
// / notification) takes notifications away: those its payload's `dismiss`
// / names. One to show, arriving while the app is open, is shown here the
// / way Google's library shows it while the app isn't (its channel,
// / replacing its group's), unless its payload says the app shows it
// / itself; it goes when its payload's time is up. A new token needs
// / nothing here: the app sends its token on each launch.
class PushService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val raw = message.data[Push.PAYLOAD]
        val payload = raw?.let { runCatching { JSONObject(it) }.getOrNull() }
        val shown = message.notification
        if (shown == null) {
            val groups = payload?.optJSONArray("dismiss") ?: return
            for (i in 0 until groups.length()) Push.dismiss(this, groups.optString(i))
            return
        }
        if (payload?.optBoolean("show_in_app", true) == false) return
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val tag = shown.tag ?: payload?.optString("group")?.ifEmpty { null } ?: message.messageId
        val open =
            packageManager.getLaunchIntentForPackage(packageName)?.let {
                it.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
                if (raw != null) it.putExtra(Push.PAYLOAD, raw)
                PendingIntent.getActivity(
                    this,
                    tag.hashCode(),
                    it,
                    PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                )
            }
        val builder =
            NotificationCompat
                .Builder(this, shown.channelId ?: Push.FRIENDS_CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_schlift)
                .setContentTitle(shown.title)
                .setContentText(shown.body)
                .setAutoCancel(true)
                .setContentIntent(open)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
        val expires = payload?.optLong("expires_at_ms", 0L) ?: 0L
        if (expires > 0) {
            val left = expires - System.currentTimeMillis()
            if (left <= 0) return
            builder.setTimeoutAfter(left)
        }
        NotificationManagerCompat.from(this).notify(tag, 0, builder.build())
    }

    override fun onNewToken(token: String) {
        // Sent with the next launch (`lib/services/push_service.dart`).
    }
}
