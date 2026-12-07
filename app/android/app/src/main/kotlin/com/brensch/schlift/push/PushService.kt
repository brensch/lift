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

// / A notification the server sent, arriving while the app is open: Google's
// / library shows one itself only while it isn't, so this shows it the same
// / way (its channel, replacing its group's). A new token needs nothing
// / here: the app sends its token on each launch.
class PushService : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        val shown = message.notification ?: return
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val open =
            packageManager.getLaunchIntentForPackage(packageName)?.let {
                PendingIntent.getActivity(
                    this,
                    0,
                    it.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                    PendingIntent.FLAG_IMMUTABLE,
                )
            }
        val notification =
            NotificationCompat
                .Builder(this, shown.channelId ?: Push.FRIENDS_CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_schlift)
                .setContentTitle(shown.title)
                .setContentText(shown.body)
                .setAutoCancel(true)
                .setContentIntent(open)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .build()
        val tag = shown.tag ?: message.messageId
        NotificationManagerCompat.from(this).notify(tag, 0, notification)
    }

    override fun onNewToken(token: String) {
        // Sent with the next launch (`lib/services/push_service.dart`).
    }
}
