package com.brensch.schlift.share

import android.content.Context
import android.content.Intent
import android.net.Uri
import androidx.core.content.IntentCompat
import java.io.ByteArrayOutputStream
import java.io.InputStream

// / A CSV another app shared to Schlift (a Hevy or Strong export): read from
// / the Share or "Open with" intent, kept until Dart takes it
// / (SharedFileService, channel "schlift/shared_file").
object SharedFile {
    // / Bigger than any training history; a file past it isn't one.
    private const val MAX_BYTES = 32 * 1024 * 1024

    @Volatile
    private var pending: String? = null

    // / The file the intent carries, if it carries one: true when there was.
    fun receive(
        context: Context,
        intent: Intent?,
    ): Boolean {
        val uri = uriOf(intent) ?: return false
        val text =
            try {
                context.contentResolver.openInputStream(uri)?.use(::readBounded)
            } catch (_: Exception) {
                null
            } ?: return false
        pending = text
        return true
    }

    // / The file waiting, once.
    fun take(): String? {
        val text = pending
        pending = null
        return text
    }

    // / The stream as text, or null past MAX_BYTES.
    private fun readBounded(input: InputStream): String? {
        val out = ByteArrayOutputStream()
        val buffer = ByteArray(64 * 1024)
        while (true) {
            val n = input.read(buffer)
            if (n < 0) break
            out.write(buffer, 0, n)
            if (out.size() > MAX_BYTES) return null
        }
        return out.toString(Charsets.UTF_8.name())
    }

    private fun uriOf(intent: Intent?): Uri? =
        when (intent?.action) {
            Intent.ACTION_SEND -> {
                IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
            }

            Intent.ACTION_VIEW -> {
                intent.data?.takeIf { it.scheme == "content" || it.scheme == "file" }
            }

            else -> {
                null
            }
        }
}
