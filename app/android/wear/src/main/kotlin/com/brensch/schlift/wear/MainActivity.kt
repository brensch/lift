package com.brensch.schlift.wear

import android.Manifest
import android.annotation.SuppressLint
import android.content.ComponentCallbacks2
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.Log
import android.view.KeyEvent
import android.view.MotionEvent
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
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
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
    private var snapshotRequestJob: kotlinx.coroutines.Job? = null

    // Cancelled with the activity; the rest of [scope] outlives it so a tap
    // sent just before a swipe-dismiss still goes.
    private var snapshotCollector: kotlinx.coroutines.Job? = null

    // Asked once each time the app is opened, never again on coming back to
    // the front: an answer of no comes back at once when it is for good, and
    // asking on every resume would then go round for ever.
    private var permissionsAsked = false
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
                wakingTouch.dimmed()
                WearDataRepository.setLit(this@MainActivity, false)
            }

            override fun onExitAmbient() {
                logLifecycleEvent("ambient onExit")
                isAmbientMode = false
                wakingTouch.lit(SystemClock.uptimeMillis())
                WearDataRepository.setLit(this@MainActivity, true)
                // The phone may have moved on while the watch was out of its
                // reach. While tracking, the service's live check asks.
                if (!WorkoutForegroundService.isRunning()) startSnapshotRequests()
            }

            override fun onUpdateAmbient() {
                logLifecycleEvent("ambient onUpdate")
                ambientUpdates += 1
            }
        }
    private val wakingTouch = WakingTouch()
    private val ambientObserver = AmbientLifecycleObserver(this, ambientCallback)

    @SuppressLint("InvalidFragmentVersionForActivityResult")
    private val permissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
            Log.i(SCHLIFT_WEAR_TAG, "Permission result=$result")
            ensureCompanionSessionIfNeeded()
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        permissionsAsked = savedInstanceState?.getBoolean(KEY_PERMISSIONS_ASKED) == true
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
                onTapSet = { circle -> sendTap(circle) },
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
        WearDataRepository.setLit(this, !isAmbientMode)
        startSnapshotRequests()
        askForPermissions()
        // They may have been given in the watch's settings meanwhile.
        ensureCompanionSessionIfNeeded()
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        outState.putBoolean(KEY_PERMISSIONS_ASKED, permissionsAsked)
    }

    override fun onPause() {
        logLifecycleEvent("onPause")
        WearDataRepository.setLit(this@MainActivity, false)
        stopSnapshotRequests()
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
        stopSnapshotRequests()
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

    /** A tap on the dimmed face wakes it, and does nothing else. */
    override fun dispatchTouchEvent(event: MotionEvent): Boolean =
        wakingTouch.takes(event.actionMasked, event.downTime) || super.dispatchTouchEvent(event)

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

    /** Ask the phone for the workout until it has sent one: it may not be up yet. */
    private fun startSnapshotRequests() {
        if (snapshotRequestJob?.isActive == true) return
        snapshotRequestJob =
            scope.launch {
                do {
                    runCatching {
                        WearTransport.requestSnapshot(this@MainActivity)
                    }.onFailure {
                        Log.d(SCHLIFT_WEAR_TAG, "Snapshot request not delivered", it)
                    }
                    delay(3000)
                } while (WearDataRepository.snapshot.value == null)
            }
    }

    private fun stopSnapshotRequests() {
        snapshotRequestJob?.cancel()
        snapshotRequestJob = null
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

    private fun granted(permission: String): Boolean =
        ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED

    private fun askForPermissions() {
        if (permissionsAsked) return
        permissionsAsked = true
        val missing =
            buildList {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) add(Manifest.permission.POST_NOTIFICATIONS)
                add(if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.BAKLAVA) READ_HEART_RATE else Manifest.permission.BODY_SENSORS)
            }.filterNot(::granted)
        if (missing.isEmpty()) return
        Log.i(SCHLIFT_WEAR_TAG, "Requesting permissions: $missing")
        permissionLauncher.launch(missing.toTypedArray())
    }

    private fun ensureCompanionSessionIfNeeded() {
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
     * moment of the tap (called from the tap's handler), if the set is still
     * as [circle] shows it. The intent's id; null if none was sent.
     */
    private fun sendTap(circle: Wearable.WearSetCircle): String? {
        val atMs = PhoneClock.nowMs()
        val workoutId = WearDataRepository.snapshot.value?.workoutId ?: return null
        return send(
            Wearable.WearIntent
                .newBuilder()
                .setTapSet(
                    Wearable.TapSetIntent
                        .newBuilder()
                        .setWorkoutId(workoutId)
                        .setSetId(circle.setId)
                        .setAtMs(atMs)
                        .setSeenState(circle.state)
                        .setSeenText(circle.text)
                        .build(),
                ).build(),
        )
    }

    /** An answer to the banner's question: easy, hard or fail. */
    private fun sendAnswer(
        setId: String,
        answer: Wearable.QuickAnswer,
    ): String? {
        val workoutId = WearDataRepository.snapshot.value?.workoutId ?: return null
        return send(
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
    private fun sendAction(action: Wearable.WearAction): String? {
        val atMs = PhoneClock.nowMs()
        val workoutId = WearDataRepository.snapshot.value?.workoutId ?: return null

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
                    return null
                }
            }
        return send(intent)
    }

    /** Stamp [unsent] with an id, and send it to the phone: the id, or null if it isn't sent. */
    private fun send(unsent: Wearable.WearIntent): String? {
        // A phone on another version could read the tap's time in another unit.
        val snapshot = WearDataRepository.snapshot.value ?: return null
        if (WearProtocol.updateNeeded(snapshot) != null) return null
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
        return intent.intentId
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

private const val KEY_PERMISSIONS_ASKED = "permissions_asked"
private const val READ_HEART_RATE = "android.permission.health.READ_HEART_RATE"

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
