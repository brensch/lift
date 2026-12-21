package com.brensch.schlift

import android.content.Context
import android.util.Log

// / Starts opening the signed-in account as the app starts, before Flutter
// / is up to ask (the core's early.rs): Dart's open then finds it done.
object EarlyOpen {
    private var started = false

    @JvmStatic
    private external fun start(dir: String)

    fun begin(context: Context) {
        if (started) return
        started = true
        try {
            System.loadLibrary("schlift_native")
            start("${context.filesDir.path}/accounts")
        } catch (e: UnsatisfiedLinkError) {
            // Dart opens it as it always did.
            Log.w("EarlyOpen", "core not loaded", e)
        }
    }
}
