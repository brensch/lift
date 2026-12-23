package com.brensch.schlift.images

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import java.io.File

// / A picture or video the app made (a share card), into the phone's photos,
// / or a picture onto its clipboard: the "schlift/images" channel (`lib/services/image_saver.dart`).
object Images {
    // / The provider the clipboard reads a copied picture through: it serves
    // / only the cache's share/ folder (res/xml/share_images.xml).
    private fun authority(context: Context) = "${context.packageName}.images"

    // / Into Pictures/Schlift, or a video (.mp4) into Movies/Schlift, as the
    // / gallery shows them. Android 10 on needs
    // / no permission for it; before, false (the share sheet saves it).
    fun saveToPhotos(
        context: Context,
        path: String,
    ): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val file = File(path)
        val video = file.extension == "mp4"
        val resolver = context.contentResolver
        val values =
            ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, file.name)
                put(MediaStore.MediaColumns.MIME_TYPE, if (video) "video/mp4" else "image/png")
                val folder = if (video) Environment.DIRECTORY_MOVIES else Environment.DIRECTORY_PICTURES
                put(MediaStore.MediaColumns.RELATIVE_PATH, "$folder/Schlift")
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        val uri =
            resolver.insert(
                if (video) {
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                } else {
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                },
                values,
            )
                ?: return false
        try {
            resolver.openOutputStream(uri).use { out ->
                requireNotNull(out) { "the gallery can't be written" }
                file.inputStream().use { it.copyTo(out) }
            }
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return true
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
    }

    // / On the clipboard, as the picture itself (a content URI the app
    // / pasting into is let read).
    fun copy(
        context: Context,
        path: String,
    ): Boolean {
        val uri = FileProvider.getUriForFile(context, authority(context), File(path))
        val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        clipboard.setPrimaryClip(ClipData.newUri(context.contentResolver, "Schlift", uri))
        return true
    }
}
