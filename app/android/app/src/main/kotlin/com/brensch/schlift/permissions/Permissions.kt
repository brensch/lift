package com.brensch.schlift.permissions

import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings

// / What PermissionsService (Dart) can't learn or open through its plugins:
// / whether Android 16 may show the workout as a Live Update, and the system
// / pages where each permission is turned back on once its dialog can no
// / longer be shown.
object Permissions {
    // / Android 16's own switch for Live Updates (the status bar chip and the
    // / top of the lock screen). Before 16 there are none: null.
    fun liveUpdatesEnabled(context: Context): Boolean? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.BAKLAVA) return null
        return context.getSystemService(NotificationManager::class.java).canPostPromotedNotifications()
    }

    // / The app's notification settings.
    fun openNotificationSettings(context: Context): Boolean =
        open(
            context,
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
        ) || openAppDetails(context)

    // / One notification channel's page: its switch, sound and place on the
    // / lock screen.
    fun openChannelSettings(
        context: Context,
        channel: String,
    ): Boolean =
        open(
            context,
            Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                .putExtra(Settings.EXTRA_CHANNEL_ID, channel),
        ) || openNotificationSettings(context)

    // / Android 16's Live Updates switch for the app, or its notification
    // / settings where that page is missing.
    fun openLiveUpdatesSettings(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA &&
            open(
                context,
                Intent(Settings.ACTION_APP_NOTIFICATION_PROMOTION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
            )
        ) {
            return true
        }
        return openNotificationSettings(context)
    }

    // / Health Connect's page for the app's permissions: where they are
    // / turned on once Health Connect stops asking (after two refusals).
    fun openHealthSettings(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE &&
            open(
                context,
                Intent("android.health.connect.action.MANAGE_HEALTH_PERMISSIONS")
                    .putExtra(Intent.EXTRA_PACKAGE_NAME, context.packageName),
            )
        ) {
            return true
        }
        return open(context, Intent("androidx.health.ACTION_HEALTH_CONNECT_SETTINGS")) ||
            openAppDetails(context)
    }

    private fun openAppDetails(context: Context): Boolean =
        open(
            context,
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null)),
        )

    private fun open(
        context: Context,
        intent: Intent,
    ): Boolean =
        try {
            context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
}
