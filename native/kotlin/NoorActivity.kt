package com.noor.noor_quran

import android.content.ContentValues
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * جسر أصلي صغير لتسجيل ملف صوت الأذان الذي يختاره المستخدم في مكتبة الوسائط (MediaStore)
 * ضمن مجلد Notifications. السبب: قناة الإشعار تحتاج رابط content:// يستطيع نظام أندرويد قراءته،
 * ولا يستطيع قراءة ملفات مجلد التطبيق الخاص.
 */
class NoorActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "noor/adhan").setMethodCallHandler { call, result ->
            when (call.method) {
                "install" -> {
                    val path = call.argument<String>("path")
                    val name = call.argument<String>("name") ?: "noor_adhan"
                    val old = call.argument<String>("oldUri")
                    if (path == null) {
                        result.error("ARG", "path is null", null)
                    } else {
                        try {
                            removeUri(old)
                            result.success(install(File(path), name))
                        } catch (e: Exception) {
                            result.error("INSTALL", e.message, null)
                        }
                    }
                }
                "remove" -> {
                    try {
                        removeUri(call.argument<String>("uri"))
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun mimeFor(name: String): String = when (name.substringAfterLast('.', "").lowercase()) {
        "mp3" -> "audio/mpeg"
        "m4a", "mp4" -> "audio/mp4"
        "aac" -> "audio/aac"
        "ogg", "oga" -> "audio/ogg"
        "wav" -> "audio/x-wav"
        "opus" -> "audio/ogg"
        else -> "audio/mpeg"
    }

    private fun install(src: File, displayName: String): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw IllegalStateException("يتطلب أندرويد ١٠ أو أحدث")
        }
        if (!src.exists()) throw IllegalStateException("الملف غير موجود")
        val resolver = contentResolver
        val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, displayName)
            put(MediaStore.Audio.Media.TITLE, displayName.substringBeforeLast('.'))
            put(MediaStore.Audio.Media.MIME_TYPE, mimeFor(displayName))
            put(MediaStore.Audio.Media.RELATIVE_PATH, "Notifications/NoorQuran")
            put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
            put(MediaStore.Audio.Media.IS_ALARM, 1)
            put(MediaStore.Audio.Media.IS_MUSIC, 0)
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val uri = resolver.insert(collection, values) ?: throw IllegalStateException("تعذّر إنشاء الملف")
        try {
            resolver.openOutputStream(uri)?.use { out -> src.inputStream().use { it.copyTo(out) } }
                ?: throw IllegalStateException("تعذّر الكتابة")
            val done = ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }
            resolver.update(uri, done, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        return uri.toString()
    }

    private fun removeUri(uri: String?) {
        if (uri.isNullOrEmpty()) return
        try {
            contentResolver.delete(Uri.parse(uri), null, null)
        } catch (_: Exception) {
            // قد لا يكون الملف مملوكًا لهذا التثبيت (بعد إعادة تثبيت التطبيق) — نتجاهل
        }
    }
}
