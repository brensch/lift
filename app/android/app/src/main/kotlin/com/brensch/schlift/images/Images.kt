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

// / A picture the app made (a share card), into the phone's photos or onto
// / its clipboard: the "schlift/images" channel (`lib/services/image_saver.dart`).
object Images {
    // / The provider the clipboard reads a copied picture through: it serves
    // / only the cache's share/ folder (res/xml/share_images.xml).
    private fun authority(context: Context) = "${context.packageName}.images"

    // / Into Pictures/Schlift, as the gallery shows it. Android 10 on needs
    // / no permission for it; before, false (the share sheet saves it).
    fun saveToPhotos(
        context: Context,
        path: String,
    ): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val file = File(path)
        val resolver = context.contentResolver
        val values =
            ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, file.name)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Schlift")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
        val uri =
            resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: return false
        try {
            resolver.openOutputStream(uri).use { out ->
                requireNotNull(out) { "the gallery can't be written" }
                file.inputStream().use { it.copyTo(out) }
            }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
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
