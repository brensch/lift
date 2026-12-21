package com.brensch.schlift

import android.content.Context
import android.util.Log
import androidx.health.connect.client.HealthConnectClient

// / What the app's start would otherwise do on the main thread, done beside
// / it as the engine starts: the core loaded and the signed-in account
// / opened (the core's early.rs: Dart's open then finds it done), and Health
// / Connect's code loaded, which its plugin otherwise loads as it registers,
// / before Dart runs.
object EarlyOpen {
    private var started = false

    @JvmStatic
    private external fun start(dir: String)

    fun begin(context: Context) {
        if (started) return
        started = true
        val app = context.applicationContext
        Thread({
            open(app)
            warmHealth(app)
        }, "early-open").start()
    }

    private fun open(context: Context) {
        try {
            System.loadLibrary("schlift_native")
            start("${context.filesDir.path}/accounts")
        } catch (e: UnsatisfiedLinkError) {
            // Dart opens it as it always did.
            Log.w("EarlyOpen", "core not loaded", e)
        }
    }

    private fun warmHealth(context: Context) {
        try {
            HealthConnectClient.getSdkStatus(context)
        } catch (e: Exception) {
            // Its plugin asks again, and says.
            Log.w("EarlyOpen", "health not warmed", e)
        }
    }
}
