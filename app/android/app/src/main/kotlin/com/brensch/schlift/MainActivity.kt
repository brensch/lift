package com.brensch.schlift

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.result.contract.ActivityResultContracts
import com.brensch.schlift.appicon.AppIcon
import com.brensch.schlift.feel.TapFeel
import com.brensch.schlift.health.HealthWorkout
import com.brensch.schlift.images.Images
import com.brensch.schlift.livestatus.LiveStatus
import com.brensch.schlift.livestatus.LiveStatusPhase
import com.brensch.schlift.permissions.Permissions
import com.brensch.schlift.push.Push
import com.brensch.schlift.share.SharedFile
import com.brensch.schlift.video.VideoChannel
import com.brensch.schlift.wearbridge.WearBridgeManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    // / A file waiting for the person to pick where it's saved: its path, and
    // / who to tell how it went.
    private var pendingSave: Pair<String, MethodChannel.Result>? = null

    // / The system's "save as" picker: the person picks a place (Downloads,
    // / a drive) and the file is copied there.
    private val createDocument =
        registerForActivityResult(ActivityResultContracts.CreateDocument("application/gzip")) { uri ->
            val (path, result) = pendingSave ?: return@registerForActivityResult
            pendingSave = null
            if (uri == null) {
                result.success(false)
                return@registerForActivityResult
            }
            CoroutineScope(Dispatchers.Main).launch {
                try {
                    withContext(Dispatchers.IO) {
                        contentResolver.openOutputStream(uri).use { out ->
                            requireNotNull(out) { "the picked place can't be written" }
                            File(path).inputStream().use { it.copyTo(out) }
                        }
                    }
                    result.success(true)
                } catch (e: Exception) {
                    result.error("save_failed", e.message, null)
                }
            }
        }

    // / Tells Dart a shared file came while the app was open.
    private var sharedFileChannel: MethodChannel? = null

    // / Tells Dart a notification was tapped while the app was open.
    private var pushChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Before the engine starts: Dart takes it once it is up.
        if (savedInstanceState == null) SharedFile.receive(applicationContext, intent)
        if (savedInstanceState == null) Push.tapped(intent)
        // The account's open, while the engine starts.
        EarlyOpen.begin(applicationContext)
        super.onCreate(savedInstanceState)
        // Android 12+ fades its launch screen out over the app's first
        // frame, which draws the same word on the same spot (the launch
        // page): gone at once, the change can't be seen, where a fade dims
        // it.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { it.remove() }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (SharedFile.receive(applicationContext, intent)) {
            sharedFileChannel?.invokeMethod("shared", null)
        }
        if (Push.tapped(intent)) pushChannel?.invokeMethod("opened", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // A Hevy or Strong export shared to Schlift (share/SharedFile.kt).
        sharedFileChannel =
            MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                "schlift/shared_file",
            ).also { channel ->
                channel.setMethodCallHandler { call, result ->
                    when (call.method) {
                        "take" -> result.success(SharedFile.take())
                        else -> result.notImplemented()
                    }
                }
            }

        // What the permission checks can't get from their plugins
        // (permissions/Permissions.kt).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/permissions",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "liveUpdatesEnabled" -> result.success(Permissions.liveUpdatesEnabled(this))
                "openNotificationSettings" -> result.success(Permissions.openNotificationSettings(this))
                "openLiveUpdatesSettings" -> result.success(Permissions.openLiveUpdatesSettings(this))
                "openHealthSettings" -> result.success(Permissions.openHealthSettings(this))
                else -> result.notImplemented()
            }
        }

        // Save a file the app made where the person chooses: true when
        // saved, false when they backed out.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/files",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveAs" -> {
                    val path = call.argument<String>("path")
                    val name = call.argument<String>("name")
                    if (path == null || name == null) {
                        result.error("invalid_args", "Missing path or name", null)
                        return@setMethodCallHandler
                    }
                    pendingSave?.second?.success(false)
                    pendingSave = path to result
                    createDocument.launch(name)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        VideoChannel.register(flutterEngine.dartExecutor.binaryMessenger)

        // A share card or video into the phone's photos, or a card onto its
        // clipboard
        // (images/Images.kt): true when done.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/images",
        ).setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            if (path == null) {
                result.error("invalid_args", "Missing path", null)
                return@setMethodCallHandler
            }
            val context = applicationContext
            CoroutineScope(Dispatchers.Main).launch {
                try {
                    val done =
                        withContext(Dispatchers.IO) {
                            when (call.method) {
                                "saveToPhotos" -> Images.saveToPhotos(context, path)
                                "copyImage" -> Images.copy(context, path)
                                else -> null
                            }
                        }
                    if (done == null) result.notImplemented() else result.success(done)
                } catch (e: Exception) {
                    result.error("images_failed", e.message, null)
                }
            }
        }

        // A finished workout into Health Connect in one insert
        // (health/HealthWorkout.kt).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/health_workout",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "write" -> {
                    val workoutId = call.argument<String>("workoutId")
                    val startMs = call.argument<Number>("startMs")?.toLong()
                    val endMs = call.argument<Number>("endMs")?.toLong()
                    if (workoutId == null || startMs == null || endMs == null) {
                        result.error("invalid_args", "Missing workoutId, startMs or endMs", null)
                        return@setMethodCallHandler
                    }
                    val context = applicationContext
                    val title = call.argument<String>("title").orEmpty()
                    val activeKcal = call.argument<Number>("activeKcal")?.toDouble() ?: 0.0
                    val heartRateAtMs = call.argument<LongArray>("heartRateAtMs") ?: LongArray(0)
                    val heartRateBpm = call.argument<IntArray>("heartRateBpm") ?: IntArray(0)
                    // In the process's scope, not the activity's: a write
                    // under way outlives the activity closing.
                    HealthWorkout.scope.launch {
                        val error =
                            try {
                                HealthWorkout.write(
                                    context,
                                    workoutId = workoutId,
                                    startMs = startMs,
                                    endMs = endMs,
                                    title = title,
                                    activeKcal = activeKcal,
                                    heartRateAtMs = heartRateAtMs,
                                    heartRateBpm = heartRateBpm,
                                )
                                null
                            } catch (e: HealthWorkout.Unavailable) {
                                "unavailable" to e
                            } catch (e: SecurityException) {
                                "denied" to e
                            } catch (e: IllegalArgumentException) {
                                "invalid_args" to e
                            } catch (e: Exception) {
                                "write_failed" to e
                            }
                        withContext(Dispatchers.Main) {
                            if (error == null) {
                                result.success(true)
                            } else {
                                result.error(error.first, error.second.message, null)
                            }
                        }
                    }
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        // This phone's push token, for the server's notifications, and the
        // notifications tapped (push/Push.kt).
        pushChannel =
            MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                "schlift/push",
            )
        pushChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeOpened" -> {
                    result.success(Push.takeOpened())
                }

                "dismiss" -> {
                    Push.dismiss(this, call.argument<String>("group").orEmpty())
                    result.success(null)
                }

                "token" -> {
                    Push.token(this) { token, error ->
                        if (error != null) result.error("push", error, null) else result.success(token)
                    }
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        // The "Tap feel" setting (feel/TapFeel.kt).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/tap_feel",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "available" -> {
                    result.success(TapFeel.available())
                }

                "play" -> {
                    result.success(TapFeel.play(window.decorView, call.argument<String>("feel").orEmpty()))
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        // The screen kept on while a paced set counts (services/screen_on.dart).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/screen_on",
        ).setMethodCallHandler { call, result ->
            if (call.method == "keep") {
                if (call.argument<Boolean>("on") == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }

        // The "App icon" setting (appicon/AppIcon.kt).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/app_icon",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "get" -> {
                    result.success(AppIcon.current(this))
                }

                "set" -> {
                    result.success(AppIcon.set(this, call.argument<String>("name").orEmpty()))
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        // The live status notification (livestatus/LiveStatus.kt).
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/live_status",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    val channel = call.argument<String>("channel").orEmpty()
                    val now = LiveStatusPhase.from(call.argument<Map<*, *>>("now"))
                    if (now == null) {
                        result.error("invalid_args", "Missing now", null)
                        return@setMethodCallHandler
                    }
                    LiveStatus.cancelPending(this)
                    LiveStatus.show(this, channel, now)
                    val then = LiveStatusPhase.from(call.argument<Map<*, *>>("then"))
                    val at = (call.argument<Number>("thenAtMs") ?: 0).toLong()
                    if (then != null && at > 0) LiveStatus.showAt(this, channel, at, then)
                    result.success(null)
                }

                "cancel" -> {
                    LiveStatus.cancel(this)
                    result.success(null)
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/wear_bridge/methods",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "publishSnapshot" -> {
                    val payload = call.argument<ByteArray>("payload")
                    if (payload == null) {
                        result.error("invalid_args", "Missing payload", null)
                        return@setMethodCallHandler
                    }
                    WearBridgeManager.publishSnapshot(this, payload)
                    result.success(null)
                }

                "openWatchApp" -> {
                    CoroutineScope(Dispatchers.Main).launch {
                        val sent = WearBridgeManager.requestWatchAppOpen(this@MainActivity)
                        result.success(sent > 0)
                    }
                }

                "isWatchAppAvailable" -> {
                    CoroutineScope(Dispatchers.Main).launch {
                        result.success(WearBridgeManager.isWatchAppAvailable(this@MainActivity))
                    }
                }

                "clearSnapshot" -> {
                    WearBridgeManager.clearSnapshot()
                    result.success(null)
                }

                "watchVersion" -> {
                    result.success(WearBridgeManager.watchVersion(this))
                }

                "getWatchClockSync" -> {
                    CoroutineScope(Dispatchers.Main).launch {
                        result.success(WearBridgeManager.requestWatchClockSync(this@MainActivity))
                    }
                }

                else -> {
                    result.notImplemented()
                }
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/wear_bridge/intents",
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink?,
                ) {
                    intentSink = events
                    WearBridgeManager.setIntentSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    WearBridgeManager.dropIntentSink(intentSink)
                }
            },
        )

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "schlift/wear_bridge/sensors",
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(
                    arguments: Any?,
                    events: EventChannel.EventSink?,
                ) {
                    sensorSink = events
                    WearBridgeManager.setSensorSink(events)
                }

                override fun onCancel(arguments: Any?) {
                    WearBridgeManager.dropSensorSink(sensorSink)
                }
            },
        )
    }

    // What this activity's engine listens to the watch with.
    private var intentSink: EventChannel.EventSink? = null
    private var sensorSink: EventChannel.EventSink? = null

    /**
     * The engine goes without cancelling its streams: a tap or heart rate
     * handed to them after that would be lost, the watch told it arrived.
     */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        WearBridgeManager.dropIntentSink(intentSink)
        WearBridgeManager.dropSensorSink(sensorSink)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
