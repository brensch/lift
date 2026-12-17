package com.brensch.schlift.wear

import android.Manifest
import android.annotation.SuppressLint
import android.content.ComponentCallbacks2
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.util.Log
import android.view.KeyEvent
import android.view.WindowManager
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.wear.ambient.AmbientLifecycleObserver
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import workout.v1.Wearable
import workout.v1.WorkoutOuterClass

internal const val SCHLIFT_WEAR_TAG = "SchliftWear"

class MainActivity : ComponentActivity() {
    private val scope = kotlinx.coroutines.CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var uiHeartbeatJob: kotlinx.coroutines.Job? = null

    // Cancelled with the activity; the rest of [scope] outlives it so a tap
    // sent just before a swipe-dismiss still goes.
    private var snapshotCollector: kotlinx.coroutines.Job? = null
    private var heartRatePermissionRequestInFlight = false
    private var workoutPermissionRequestInFlight = false
    private var keepScreenOnForWorkout = false
    private var isAmbientMode by mutableStateOf(false)

    // Bumped by the system's own ambient update (about once a minute), which
    // redraws the dimmed face even if the tick's timer slept through.
    private var ambientUpdates by mutableIntStateOf(0)

    private val ambientCallback =
        object : AmbientLifecycleObserver.AmbientLifecycleCallback {
            override fun onEnterAmbient(ambientDetails: AmbientLifecycleObserver.AmbientDetails) {
                logLifecycleEvent("ambient onEnter", "details=$ambientDetails")
                isAmbientMode = true
            }

            override fun onExitAmbient() {
                logLifecycleEvent("ambient onExit")
                isAmbientMode = false
            }

            override fun onUpdateAmbient() {
                logLifecycleEvent("ambient onUpdate")
                ambientUpdates += 1
            }
        }
    private val ambientObserver = AmbientLifecycleObserver(this, ambientCallback)

    @SuppressLint("InvalidFragmentVersionForActivityResult")
    private val heartRatePermissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
            heartRatePermissionRequestInFlight = false
            Log.i(SCHLIFT_WEAR_TAG, "Heart-rate permission result=$result")
            if (hasHeartRatePermissions()) {
                maybeRequestRuntimePermissions()
            } else {
                Log.w(SCHLIFT_WEAR_TAG, "Required heart-rate permissions still missing after request")
            }
        }

    @SuppressLint("InvalidFragmentVersionForActivityResult")
    private val workoutPermissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
            workoutPermissionRequestInFlight = false
            Log.i(SCHLIFT_WEAR_TAG, "Workout permission result=$result")
            if (hasWorkoutPermissions()) {
                ensureCompanionSessionIfNeeded()
            } else {
                Log.w(SCHLIFT_WEAR_TAG, "Required workout permissions still missing after request")
            }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        logLifecycleEvent(
            "onCreate",
            "saved=${savedInstanceState != null} intentFlags=0x${intent?.flags?.toString(16) ?: "0"}",
        )
        lifecycle.addObserver(ambientObserver)

        // When a snapshot with an active workout arrives while the foreground
        // service isn't running yet, start it. Skips once running — after that,
        // PhoneMessageListenerService handles ongoing updates.
        snapshotCollector =
            scope.launch {
                WearDataRepository.snapshot.collect { snapshot ->
                    if (WorkoutForegroundService.isRunning()) return@collect
                    if (snapshot == null) return@collect
                    if (snapshot.workoutId.isBlank()) return@collect
                    if (snapshot.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE) return@collect
                    ensureCompanionSessionIfNeeded()
                }
            }

        setContent {
            WearApp(
                onAction = { action -> sendAction(action) },
                onTapSet = { setId -> sendTap(setId) },
                onAnswer = { setId, answer -> sendAnswer(setId, answer) },
                setWorkoutKeepScreenOn = { enabled -> setWorkoutKeepScreenOn(enabled) },
                isAmbientMode = isAmbientMode,
                ambientUpdates = ambientUpdates,
            )
        }
    }

    override fun onStart() {
        super.onStart()
        logLifecycleEvent("onStart")
    }

    override fun onResume() {
        super.onResume()
        logLifecycleEvent("onResume")
        startUiHeartbeat()
        maybeRequestRuntimePermissions()
        scope.launch {
            runCatching {
                WearTransport.sendToPhone(
                    this@MainActivity,
                    WearTransport.WEAR_TO_PHONE_SNAPSHOT_REQUEST_PATH,
                    ByteArray(0),
                )
            }.onFailure {
                Log.d(SCHLIFT_WEAR_TAG, "Snapshot request not delivered", it)
            }
        }
    }

    override fun onPause() {
        logLifecycleEvent("onPause")
        stopUiHeartbeat()
        super.onPause()
    }

    override fun onStop() {
        logLifecycleEvent("onStop")
        super.onStop()
    }

    override fun onDestroy() {
        logLifecycleEvent("onDestroy")
        snapshotCollector?.cancel()
        setWorkoutKeepScreenOn(false)
        stopUiHeartbeat()
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        logLifecycleEvent(
            "onNewIntent",
            "flags=0x${intent.flags.toString(16)} action=${intent.action}",
        )
    }

    /**
     * Hardware keys never act on the face. A focused clickable (a set circle,
     * the rep circle) takes Enter or D-pad centre as a tap, so a crown or
     * button press could log a set; only touches may. The keys still reach
     * the system, which handles its own buttons first.
     */
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode in ACTIVATING_KEYS) {
            Log.d(SCHLIFT_WEAR_TAG, "Ignored key ${KeyEvent.keyCodeToString(event.keyCode)} action=${event.action}")
            return true
        }
        return super.dispatchKeyEvent(event)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        logLifecycleEvent("onUserLeaveHint")
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        logLifecycleEvent("onWindowFocusChanged", "hasFocus=$hasFocus")
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        logLifecycleEvent("onTrimMemory", "level=$level(${trimMemoryLevelName(level)})")
    }

    private fun startUiHeartbeat() {
        if (uiHeartbeatJob?.isActive == true) return
        Log.i(SCHLIFT_WEAR_TAG, "Starting UI heartbeat")
        uiHeartbeatJob =
            scope.launch {
                while (true) {
                    runCatching {
                        WearTransport.sendToPhone(
                            this@MainActivity,
                            WearTransport.WEAR_TO_PHONE_UI_HEARTBEAT_PATH,
                            ByteArray(0),
                        )
                    }.onFailure {
                        Log.d(SCHLIFT_WEAR_TAG, "UI heartbeat not delivered", it)
                    }
                    if (WearDataRepository.snapshot.value == null) {
                        runCatching {
                            WearTransport.sendToPhone(
                                this@MainActivity,
                                WearTransport.WEAR_TO_PHONE_SNAPSHOT_REQUEST_PATH,
                                ByteArray(0),
                            )
                        }.onFailure {
                            Log.d(SCHLIFT_WEAR_TAG, "Snapshot request not delivered", it)
                        }
                    }
                    delay(3000)
                }
            }
    }

    private fun stopUiHeartbeat() {
        if (uiHeartbeatJob != null) {
            Log.i(SCHLIFT_WEAR_TAG, "Stopping UI heartbeat")
        }
        uiHeartbeatJob?.cancel()
        uiHeartbeatJob = null
    }

    private fun setWorkoutKeepScreenOn(enabled: Boolean) {
        if (keepScreenOnForWorkout == enabled) return
        keepScreenOnForWorkout = enabled
        if (enabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
        Log.i(SCHLIFT_WEAR_TAG, "Workout keep-screen-on set to $enabled")
    }

    private fun requiredHeartRatePermissions(): List<String> {
        val required = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasPostNotificationsPermission()) {
            required += Manifest.permission.POST_NOTIFICATIONS
        }
        if (!hasHeartRatePermissions()) {
            required += Manifest.permission.BODY_SENSORS
        }
        if (Build.VERSION.SDK_INT >= 36 && !hasReadHeartRatePermission()) {
            required += "android.permission.health.READ_HEART_RATE"
        }
        return required.distinct()
    }

    private fun hasHeartRatePermissions(): Boolean = hasBodySensorsPermission() || hasReadHeartRatePermission()

    private fun hasPostNotificationsPermission(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }

    private fun hasBodySensorsPermission(): Boolean =
        ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.BODY_SENSORS,
        ) == PackageManager.PERMISSION_GRANTED

    private fun hasReadHeartRatePermission(): Boolean =
        ContextCompat.checkSelfPermission(
            this,
            "android.permission.health.READ_HEART_RATE",
        ) == PackageManager.PERMISSION_GRANTED

    private fun requiredWorkoutPermissions(): List<String> = listOf(Manifest.permission.ACTIVITY_RECOGNITION)

    private fun hasWorkoutPermissions(): Boolean =
        requiredWorkoutPermissions().all { permission ->
            ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED
        }

    private fun requestHeartRatePermissionsIfNeeded(): Boolean {
        if (hasHeartRatePermissions()) return true
        if (heartRatePermissionRequestInFlight) return false
        heartRatePermissionRequestInFlight = true
        Log.i(SCHLIFT_WEAR_TAG, "Requesting heart-rate permissions: ${requiredHeartRatePermissions()}")
        heartRatePermissionLauncher.launch(requiredHeartRatePermissions().toTypedArray())
        return false
    }

    private fun requestWorkoutPermissionsIfNeeded(): Boolean {
        if (hasWorkoutPermissions()) return true
        if (workoutPermissionRequestInFlight) return false
        workoutPermissionRequestInFlight = true
        Log.i(SCHLIFT_WEAR_TAG, "Requesting workout permissions: ${requiredWorkoutPermissions()}")
        workoutPermissionLauncher.launch(requiredWorkoutPermissions().toTypedArray())
        return false
    }

    // Called from onResume and from the permission launcher callbacks. Always
    // re-checks current grant state from the system instead of trusting a
    // sticky "have we asked yet" flag — that flag was preventing re-prompts
    // and also blocking the FGS start path when the user granted permission
    // via system settings out-of-band.
    private fun maybeRequestRuntimePermissions(): Boolean {
        Log.d(
            SCHLIFT_WEAR_TAG,
            "maybeRequestRuntimePermissions hr=${hasHeartRatePermissions()} workout=${hasWorkoutPermissions()} " +
                "hrReqInFlight=$heartRatePermissionRequestInFlight workoutReqInFlight=$workoutPermissionRequestInFlight",
        )
        val hrGranted = requestHeartRatePermissionsIfNeeded()
        val workoutGranted = requestWorkoutPermissionsIfNeeded()
        if (hrGranted) {
            // Even if workout permission is still missing, HR streaming can begin.
            ensureCompanionSessionIfNeeded()
        }
        return hrGranted && workoutGranted
    }

    private fun ensureCompanionSessionIfNeeded() {
        if (!hasHeartRatePermissions()) {
            Log.d(SCHLIFT_WEAR_TAG, "ensureCompanionSessionIfNeeded skipped: missing heart-rate permission")
            return
        }
        val snapshot =
            WearDataRepository.snapshot.value ?: run {
                Log.d(SCHLIFT_WEAR_TAG, "ensureCompanionSessionIfNeeded skipped: no snapshot yet")
                return
            }
        if (snapshot.workoutId.isBlank()) {
            Log.d(SCHLIFT_WEAR_TAG, "ensureCompanionSessionIfNeeded skipped: blank workoutId")
            return
        }
        if (snapshot.state == WorkoutOuterClass.WorkoutState.WORKOUT_STATE_ALL_DONE) {
            Log.d(SCHLIFT_WEAR_TAG, "ensureCompanionSessionIfNeeded skipped: workout already done")
            return
        }
        Log.i(
            SCHLIFT_WEAR_TAG,
            "ensureCompanionSessionIfNeeded starting HR/session for workoutId=${snapshot.workoutId} state=${snapshot.state}",
        )
        WorkoutForegroundService.startOrUpdate(
            this,
            workoutLabel = WearCopy.WORKOUT_IN_PROGRESS,
            stateLabel = snapshot.youCard.stateLabel,
            workoutId = snapshot.workoutId,
            activeWorkout = true,
        )
    }

    /**
     * A tap on a set circle: the phone does what a tap there does, at the
     * moment of the tap (called from the tap's handler).
     */
    private fun sendTap(setId: String) {
        val atMs = PhoneClock.nowMs()
        val workoutId = WearDataRepository.snapshot.value?.workoutId ?: return
        send(
            Wearable.WearIntent
                .newBuilder()
                .setTapSet(
                    Wearable.TapSetIntent
                        .newBuilder()
                        .setWorkoutId(workoutId)
                        .setSetId(setId)
                        .setAtMs(atMs)
                        .build(),
                ).build(),
        )
    }

    /** An answer to the banner's question: easy, hard or fail. */
    private fun sendAnswer(
        setId: String,
        answer: Wearable.QuickAnswer,
    ) {
        val workoutId = WearDataRepository.snapshot.value?.workoutId ?: return
        send(
            Wearable.WearIntent
                .newBuilder()
                .setAnswerQuestion(
                    Wearable.AnswerQuestionIntent
                        .newBuilder()
                        .setWorkoutId(workoutId)
                        .setSetId(setId)
                        .setAnswer(answer)
                        .build(),
                ).build(),
        )
    }

    /** An action, at the moment of the tap (called from its handler). */
    private fun sendAction(action: Wearable.WearAction) {
        val atMs = PhoneClock.nowMs()
        val workoutId = WearDataRepository.snapshot.value?.workoutId ?: return

        val intent =
            when (action.type) {
                Wearable.WearActionType.WEAR_ACTION_TYPE_START_SET -> {
                    Wearable.WearIntent
                        .newBuilder()
                        .setStartSet(
                            Wearable.StartSetIntent
                                .newBuilder()
                                .setWorkoutId(workoutId)
                                .setSetId(action.setId)
                                .setStartedAtMs(atMs)
                                .build(),
                        ).build()
                }

                Wearable.WearActionType.WEAR_ACTION_TYPE_COMPLETE_SET -> {
                    Wearable.WearIntent
                        .newBuilder()
                        .setCompleteSet(
                            Wearable.CompleteSetIntent
                                .newBuilder()
                                .setWorkoutId(workoutId)
                                .setSetId(action.setId)
                                .setReps(action.reps)
                                .setActualWeight(action.actualWeight)
                                .setCompletedAtMs(atMs)
                                .build(),
                        ).build()
                }

                Wearable.WearActionType.WEAR_ACTION_TYPE_END_WORKOUT -> {
                    Wearable.WearIntent
                        .newBuilder()
                        .setEndWorkout(
                            Wearable.EndWorkoutIntent
                                .newBuilder()
                                .setWorkoutId(workoutId)
                                .setEndedAtMs(atMs)
                                .build(),
                        ).build()
                }

                else -> {
                    return
                }
            }
        send(intent)
    }

    /** Stamp [unsent] with an id, and send it to the phone. */
    private fun send(unsent: Wearable.WearIntent) {
        // A phone on another version could read the tap's time in another unit.
        val snapshot = WearDataRepository.snapshot.value ?: return
        if (WearProtocol.updateNeeded(snapshot) != null) return
        val intent =
            unsent
                .toBuilder()
                .setIntentId(
                    java.util.UUID
                        .randomUUID()
                        .toString(),
                ).build()

        scope.launch {
            runCatching {
                val sent =
                    WearTransport.sendToPhone(
                        this@MainActivity,
                        WearTransport.WEAR_TO_PHONE_INTENT_PATH,
                        intent.toByteArray(),
                    )
                if (sent == 0) {
                    throw IllegalStateException("No connected phone node")
                }
            }.onFailure { error ->
                Log.e(SCHLIFT_WEAR_TAG, "Failed to send action to phone", error)
                Toast
                    .makeText(
                        this@MainActivity,
                        WearCopy.PHONE_NOT_CONNECTED,
                        Toast.LENGTH_SHORT,
                    ).show()
            }
        }
    }

    private fun logLifecycleEvent(
        event: String,
        extra: String? = null,
    ) {
        val suffix = extra?.takeIf { it.isNotBlank() }?.let { " $it" } ?: ""
        Log.i(
            SCHLIFT_WEAR_TAG,
            "Activity $event$suffix taskId=$taskId finishing=$isFinishing changingConfig=$isChangingConfigurations " +
                "lifecycle=${lifecycle.currentState}",
        )
    }

    private fun trimMemoryLevelName(level: Int): String =
        when (level) {
            ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN -> "UI_HIDDEN"
            ComponentCallbacks2.TRIM_MEMORY_RUNNING_MODERATE -> "RUNNING_MODERATE"
            ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW -> "RUNNING_LOW"
            ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL -> "RUNNING_CRITICAL"
            ComponentCallbacks2.TRIM_MEMORY_BACKGROUND -> "BACKGROUND"
            ComponentCallbacks2.TRIM_MEMORY_MODERATE -> "MODERATE"
            ComponentCallbacks2.TRIM_MEMORY_COMPLETE -> "COMPLETE"
            else -> "UNKNOWN"
        }
}

/** Keys that would press a focused clickable. */
private val ACTIVATING_KEYS =
    setOf(
        KeyEvent.KEYCODE_ENTER,
        KeyEvent.KEYCODE_NUMPAD_ENTER,
        KeyEvent.KEYCODE_DPAD_CENTER,
        KeyEvent.KEYCODE_SPACE,
        KeyEvent.KEYCODE_STEM_PRIMARY,
        KeyEvent.KEYCODE_STEM_1,
        KeyEvent.KEYCODE_STEM_2,
        KeyEvent.KEYCODE_STEM_3,
    )
