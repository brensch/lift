package com.brensch.schlift.video

import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File

// / The "schlift/video" channel, answered off the main thread, a call at a
// / time.
object VideoChannel {
    private var writer: VideoWriter? = null

    fun register(messenger: BinaryMessenger) {
        MethodChannel(
            messenger,
            "schlift/video",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            try {
                if (answer(call)) result.success(null) else result.notImplemented()
            } catch (e: Exception) {
                result.error("video_failed", e.message, null)
            }
        }
    }

    private fun answer(call: MethodCall): Boolean {
        when (call.method) {
            "open" -> {
                writer?.cancel()
                writer = null
                writer =
                    VideoWriter(
                        File(requireNotNull(call.argument<String>("path"))),
                        requireNotNull(call.argument<Int>("side")),
                        requireNotNull(call.argument<Int>("fps")),
                    )
            }

            "add" -> {
                requireNotNull(writer) { "no video open" }.add(call.arguments as ByteArray)
            }

            "finish" -> {
                requireNotNull(writer) { "no video open" }.finish()
                writer = null
            }

            "cancel" -> {
                writer?.cancel()
                writer = null
            }

            else -> {
                return false
            }
        }
        return true
    }
}
