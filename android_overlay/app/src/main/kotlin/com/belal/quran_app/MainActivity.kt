package com.belal.quran_app

import android.content.ContentValues
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "wq/tone")
            .setMethodCallHandler { call, result ->
                if (call.method == "import") {
                    try {
                        val path = call.argument<String>("path")!!
                        val name = call.argument<String>("name")!!
                        result.success(importTone(path, name))
                    } catch (e: Exception) {
                        result.error("import", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    /// The alarm sound has to be readable by the system, so the chosen file is
    /// added to the phone's alarm tones and its address is returned.
    private fun importTone(path: String, name: String): String {
        val src = File(path)
        if (Build.VERSION.SDK_INT < 29) {
            return Uri.fromFile(src).toString()
        }
        val ext = name.substringAfterLast('.', "mp3").lowercase()
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "audio/mpeg"
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, name)
            put(MediaStore.Audio.Media.MIME_TYPE, mime)
            put(MediaStore.Audio.Media.RELATIVE_PATH, "Alarms/Wastaqim")
            put(MediaStore.Audio.Media.IS_ALARM, 1)
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
            ?: throw Exception("insert failed")
        contentResolver.openOutputStream(uri)!!.use { out ->
            src.inputStream().use { it.copyTo(out) }
        }
        val done = ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }
        contentResolver.update(uri, done, null, null)
        return uri.toString()
    }
}
