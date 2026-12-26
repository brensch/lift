package com.brensch.schlift.wear

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.wear.ongoing.OngoingActivity
import androidx.wear.ongoing.Status
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

class WorkoutForegroundService : Service() {
    private lateinit var heartRateStreamer: HeartRateStreamer
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    private var liveCheck: Job? = null

    /** What the notification says: the workout and its state. */
    private var shown: Pair<String, String>? = null

    override fun onCreate() {
        super.onCreate()
        running = true
        heartRateStreamer = HeartRateStreamer.get(this)
        WearDataRepository.followPace(this)
    }

    override fun onStartCommand(
        intent: Intent?,
        flags: Int,
        startId: Int,
    ): Int {
        when (intent?.action) {
            null -> {
                return if (resume()) START_STICKY else giveUp(startId)
            }

            ACTION_STOP -> {
                end(startId)
                return START_NOT_STICKY
            }

            ACTION_START, ACTION_UPDATE -> {
                val workoutLabel = intent.getStringExtra(EXTRA_WORKOUT_LABEL).orEmpty()
                val stateLabel = intent.getStringExtra(EXTRA_STATE_LABEL).orEmpty()
                val workoutId = intent.getStringExtra(EXTRA_WORKOUT_ID).orEmpty()
                val activeWorkout = intent.getBooleanExtra(EXTRA_ACTIVE_WORKOUT, false)
                // Each start must be answered with the notification; an update
                // that says the same is only a check, and redraws nothing.
                val shows = workoutLabel to stateLabel
                if (intent.action != ACTION_UPDATE || shows != shown) {
                    if (!startWorkoutForeground(buildNotification(workoutLabel, stateLabel))) return giveUp(startId)
                    shown = shows
                }
                // What the phone says now, not when this was asked for: it may
                // have ended meanwhile.
                val now = WearDataRepository.snapshot.value
                if (now != null && !now.isUnderWay()) {
                    end(startId)
                    return START_NOT_STICKY
                }
                syncWorkoutTracking(now?.workoutId ?: workoutId, activeWorkout)
                return START_STICKY
            }

            else -> {
                return START_NOT_STICKY
            }
        }
    }

    /**
     * Android stopped the app mid-workout and has started it again, without
     * saying which workout. The phone is asked at once, and its answer goes
     * on with it or stops this.
     */
    private fun resume(): Boolean {
        if (!startWorkoutForeground(buildNotification("", ""))) return false
        startLiveCheck()
        return true
    }

    private fun end(startId: Int) {
        stopWorkoutTracking()
        shown = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        // Not if a start has come since.
        stopSelf(startId)
    }

    private fun giveUp(startId: Int): Int {
        stopSelf(startId)
        return START_NOT_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        running = false
        WearDataRepository.followPace(this)
        stopWorkoutTracking()
        scope.cancel()
        super.onDestroy()
    }

    /** False if Android won't have it now: the app is in the background, say. */
    private fun startWorkoutForeground(notification: Notification): Boolean {
        createNotificationChannel()
        try {
            showInForeground(notification)
        } catch (e: IllegalStateException) {
            Log.w("SchliftWear", "Workout service not allowed", e)
            return false
        } catch (e: SecurityException) {
            Log.w("SchliftWear", "Workout service not allowed", e)
            return false
        }
        return true
    }

    private fun showInForeground(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH,
            )
        } else {
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, 0)
        }
    }

    private fun buildNotification(
        workoutLabel: String,
        stateLabel: String,
    ): Notification {
        val launchIntent =
            Intent(this, MainActivity::class.java).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
        val launchPendingIntent =
            PendingIntent.getActivity(
                this,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        val title = if (workoutLabel.isNotBlank()) workoutLabel else WearCopy.WORKOUT_IN_PROGRESS
        val content =
            when {
                stateLabel.isNotBlank() -> stateLabel
                else -> WearCopy.TRACKING
            }
        val notificationBuilder =
            NotificationCompat
                .Builder(this, CHANNEL_ID)
                .setContentTitle(title)
                .setContentText(content)
                .setSmallIcon(R.drawable.ic_ongoing_workout)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setCategory(NotificationCompat.CATEGORY_WORKOUT)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setContentIntent(launchPendingIntent)
        val ongoingStatus =
            Status
                .Builder()
                .addTemplate(content)
                .build()
        OngoingActivity
            .Builder(
                this,
                NOTIFICATION_ID,
                notificationBuilder,
            ).apply {
                setAnimatedIcon(Icon.createWithResource(this@WorkoutForegroundService, R.drawable.ic_ongoing_workout))
                setStaticIcon(Icon.createWithResource(this@WorkoutForegroundService, R.drawable.ic_ongoing_workout))
                setTouchIntent(launchPendingIntent)
                setStatus(ongoingStatus)
            }.build()
            .apply(this)
        return notificationBuilder.build()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel =
            NotificationChannel(
                CHANNEL_ID,
                WearCopy.CHANNEL,
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = WearCopy.CHANNEL_DESCRIPTION
            }
        manager.createNotificationChannel(channel)
    }

    companion object {
        private const val CHANNEL_ID = "workout_tracking"

        // How often a tracked workout is checked with the phone.
        private const val LIVE_CHECK_LIT_MS = 60_000L
        private const val LIVE_CHECK_DIMMED_MS = 5 * 60_000L
        private const val NOTIFICATION_ID = 1001
        private const val EXTRA_WORKOUT_LABEL = "extra_workout_label"
        private const val EXTRA_STATE_LABEL = "extra_state_label"
        private const val EXTRA_WORKOUT_ID = "extra_workout_id"
        private const val EXTRA_ACTIVE_WORKOUT = "extra_active_workout"
        private const val ACTION_START = "com.brensch.schlift.wear.action.START_WORKOUT_FOREGROUND"
        private const val ACTION_UPDATE = "com.brensch.schlift.wear.action.UPDATE_WORKOUT_FOREGROUND"
        private const val ACTION_STOP = "com.brensch.schlift.wear.action.STOP_WORKOUT_FOREGROUND"

        @Volatile
        private var running = false

        fun isRunning() = running

        /**
         * Returns true if the start request was dispatched (sync or async). Returns false
         * only if the FGS could not be started (e.g. background-start restriction); the
         * caller can then fall back to launching MainActivity.
         */
        fun startOrUpdate(
            context: Context,
            workoutLabel: String,
            stateLabel: String,
            workoutId: String,
            activeWorkout: Boolean,
        ): Boolean {
            val intent =
                Intent(context, WorkoutForegroundService::class.java).apply {
                    action = if (activeWorkout && !running) ACTION_START else ACTION_UPDATE
                    putExtra(EXTRA_WORKOUT_LABEL, workoutLabel)
                    putExtra(EXTRA_STATE_LABEL, stateLabel)
                    putExtra(EXTRA_WORKOUT_ID, workoutId)
                    putExtra(EXTRA_ACTIVE_WORKOUT, activeWorkout)
                }
            return try {
                if (activeWorkout && !running) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                true
            } catch (t: Throwable) {
                // ForegroundServiceStartNotAllowedException on Android 12+ when starting from
                // a context that has lost foreground priority. Caller falls back.
                Log.w("SchliftWear", "Failed to (re)start workout FGS for workoutId=$workoutId", t)
                false
            }
        }

        fun stop(context: Context) {
            val intent =
                Intent(context, WorkoutForegroundService::class.java).apply {
                    action = ACTION_STOP
                }
            context.startService(intent)
        }
    }

    private fun syncWorkoutTracking(
        workoutId: String,
        activeWorkout: Boolean,
    ) {
        if (!activeWorkout || workoutId.isBlank()) {
            Log.i("SchliftWear", "Stopping workout tracking active=$activeWorkout workoutId=$workoutId")
            stopWorkoutTracking()
            return
        }
        Log.i("SchliftWear", "Foreground service tracking workoutId=$workoutId")
        heartRateStreamer.start(workoutId)
        startLiveCheck()
    }

    /**
     * While tracking, asks the phone now and then for its snapshot. The
     * phone may have ended the workout (or started another) without the
     * watch hearing: killed between recording the end and saying so. Its
     * answer, no workout, an ended one or another, stops this one in
     * PhoneMessages.takeSnapshot, the sensor with it. Seldom
     * while nobody is looking: each asks wakes both radios. Heart rate for a
     * workout that is over is answered with its end too, and the activity
     * asks as soon as the face is lit.
     */
    private fun startLiveCheck() {
        if (liveCheck?.isActive == true) return
        liveCheck =
            scope.launch {
                WearDataRepository.lit.collectLatest { lit ->
                    heartRateStreamer.setLit(lit)
                    // Counted from when the phone was last heard, so lighting
                    // the face asks at once only if that was a while ago.
                    val every = if (lit) LIVE_CHECK_LIT_MS else LIVE_CHECK_DIMMED_MS
                    delay((every - WearDataRepository.sinceHeardMs()).coerceAtLeast(0L))
                    while (isActive) {
                        runCatching {
                            WearTransport.requestSnapshot(applicationContext)
                        }.onFailure { Log.d("SchliftWear", "Live check not delivered", it) }
                        delay(every)
                    }
                }
            }
    }

    private fun stopWorkoutTracking() {
        liveCheck?.cancel()
        liveCheck = null
        heartRateStreamer.stop()
        WearDataRepository.updateLatestBpm(null)
    }
}
