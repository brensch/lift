package com.brensch.schlift.push

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationManagerCompat
import com.brensch.schlift.R
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.messaging.FirebaseMessaging

// / This phone's token from Google's push service (FCM), for the server to
// / send it notifications. Dart asks over "schlift/push"
// / (`lib/services/push_service.dart`); the iPhone's is
// / `ios/Runner/PushPlugin.swift`. Firebase is set up here, in code, from the
// / ids the build was given (fcm.properties): a package with none has no token.
object Push {
    // / The channel the server's notifications of friends show in
    // / (`src/push`: `channel: "friends"`).
    const val FRIENDS_CHANNEL = "friends"

    // / The key the server's payload is under (`src/push`): in a message's
    // / data, and in the intent a tapped notification opens the app with.
    const val PAYLOAD = "payload"

    // / A tapped notification's payload, until Dart takes it.
    private var opened: String? = null

    // / The app was opened by tapping a notification: [intent]'s payload is
    // / kept for Dart. True when there was one.
    fun tapped(intent: Intent?): Boolean {
        val payload = intent?.getStringExtra(PAYLOAD) ?: return false
        intent.removeExtra(PAYLOAD)
        opened = payload
        return true
    }

    // / The tapped notification's payload, once.
    fun takeOpened(): String? = opened.also { opened = null }

    // / Take the notification of [group] off the phone.
    fun dismiss(
        context: Context,
        group: String,
    ) {
        if (group.isEmpty()) return
        NotificationManagerCompat.from(context).cancel(group, 0)
    }

    // / The channel, named as the person's settings show it.
    fun ensureChannel(
        context: Context,
        name: String,
        description: String,
    ) {
        val channel = NotificationChannel(FRIENDS_CHANNEL, name, NotificationManager.IMPORTANCE_HIGH)
        channel.description = description
        // A friend starting is worth feeling, on a phone set to vibrate and on
        // a watch the notification is passed to.
        channel.enableVibration(true)
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun app(context: Context): FirebaseApp? {
        FirebaseApp.getApps(context).firstOrNull()?.let { return it }
        val id = { res: Int -> context.getString(res) }
        // "package=appId,…": this package's.
        val appId =
            id(R.string.fcm_appIds)
                .split(',')
                .map { it.split('=', limit = 2) }
                .firstOrNull { it.size == 2 && it[0] == context.packageName }
                ?.get(1) ?: return null
        val options =
            FirebaseOptions
                .Builder()
                .setApplicationId(appId)
                .setApiKey(id(R.string.fcm_apiKey))
                .setProjectId(id(R.string.fcm_projectId))
                .setGcmSenderId(id(R.string.fcm_senderId))
                .build()
        return FirebaseApp.initializeApp(context, options)
    }

    // / The token, or null when this build has no push set up; [done] is
    // / called on the main thread.
    fun token(
        context: Context,
        done: (String?, String?) -> Unit,
    ) {
        val app =
            try {
                app(context)
            } catch (e: Exception) {
                done(null, e.message)
                return
            } ?: return done(null, null)
        app
            .get(FirebaseMessaging::class.java)
            .token
            .addOnCompleteListener { task ->
                if (task.isSuccessful) done(task.result, null) else done(null, task.exception?.message)
            }
    }
}
