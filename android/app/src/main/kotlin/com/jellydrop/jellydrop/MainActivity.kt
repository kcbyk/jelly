package com.jellydrop.jellydrop

import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.jellydrop/share"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "savePngToGallery" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "jellydrop.png"
                        if (bytes == null) {
                            result.error("NO_BYTES", "PNG verisi boş", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val savedPath = savePngMediaStore(bytes, fileName)
                            result.success(savedPath)
                        } catch (e: Exception) {
                            result.error("SAVE_PNG_ERR", e.localizedMessage ?: e.toString(), null)
                        }
                    }

                    "saveSvgToDownloads" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "jellydrop.svg"
                        if (bytes == null) {
                            result.error("NO_BYTES", "SVG verisi boş", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val savedPath = saveSvgMediaStore(bytes, fileName)
                            result.success(savedPath)
                        } catch (e: Exception) {
                            result.error("SAVE_SVG_ERR", e.localizedMessage ?: e.toString(), null)
                        }
                    }

                    "shareInstagramStory" -> {
                        val path = call.argument<String>("path")
                        val caption = call.argument<String>("caption") ?: ""
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(openInstagramStory(path, caption))
                    }

                    "shareWhatsApp" -> {
                        val path = call.argument<String>("path")
                        val caption = call.argument<String>("caption") ?: ""
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(openWhatsApp(path, caption))
                    }

                    "shareSystem" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "image/png"
                        val caption = call.argument<String>("caption") ?: ""
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(openSystemChooser(path, mimeType, caption))
                    }

                    else -> result.notImplemented()
                }
            }
    }

    /** Saves a PNG directly to Pictures/JellyDrop via MediaStore (no permissions needed on Android 10+). */
    private fun savePngMediaStore(bytes: ByteArray, fileName: String): String {
        val cleanName = if (fileName.endsWith(".png", true)) fileName else "$fileName.png"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, cleanName)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/JellyDrop")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("MediaStore kaydı oluşturulamadı")
            resolver.openOutputStream(uri)?.use { out ->
                out.write(bytes)
                out.flush()
            } ?: throw IllegalStateException("Dosya yazılamadı")
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return "Pictures/JellyDrop/$cleanName"
        } else {
            @Suppress("DEPRECATION")
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES),
                "JellyDrop"
            )
            if (!dir.exists()) dir.mkdirs()
            val file = File(dir, cleanName)
            FileOutputStream(file).use { it.write(bytes) }
            @Suppress("DEPRECATION")
            sendBroadcast(Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE, Uri.fromFile(file)))
            return file.absolutePath
        }
    }

    /** Saves an SVG directly to public Downloads/JellyDrop via MediaStore (no permissions needed on Android 10+). */
    private fun saveSvgMediaStore(bytes: ByteArray, fileName: String): String {
        val cleanName = if (fileName.endsWith(".svg", true)) fileName else "$fileName.svg"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, cleanName)
                put(MediaStore.Downloads.MIME_TYPE, "image/svg+xml")
                put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/JellyDrop")
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Downloads kaydı oluşturulamadı")
            resolver.openOutputStream(uri)?.use { out ->
                out.write(bytes)
                out.flush()
            } ?: throw IllegalStateException("SVG dosyası yazılamadı")
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return "Downloads/JellyDrop/$cleanName"
        } else {
            @Suppress("DEPRECATION")
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "JellyDrop"
            )
            if (!dir.exists()) dir.mkdirs()
            val file = File(dir, cleanName)
            FileOutputStream(file).use { it.write(bytes) }
            return file.absolutePath
        }
    }

    private fun uriForCacheFile(filePath: String): Uri? {
        val file = File(filePath)
        if (!file.exists()) return null
        return FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
    }

    private fun openInstagramStory(filePath: String, caption: String): Boolean {
        val uri = uriForCacheFile(filePath) ?: return false

        // 1) Try official Instagram Story sticker intent
        try {
            val storyIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                setPackage("com.instagram.android")
                setType("image/png")
                putExtra("interactive_asset_uri", uri)
                putExtra("source_application", packageName)
                putExtra("top_background_color", "#09090B")
                putExtra("bottom_background_color", "#18181B")
                clipData = ClipData.newRawUri("sticker", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(storyIntent)
            return true
        } catch (_: Exception) {
            // Fall through to Instagram ACTION_SEND
        }

        // 2) Fallback: direct ACTION_SEND to Instagram (shows Stories / Feed / DM)
        try {
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                setPackage("com.instagram.android")
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                clipData = ClipData.newRawUri("sticker", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(sendIntent)
            return true
        } catch (_: Exception) {
            return openSystemChooser(filePath, "image/png", caption)
        }
    }

    private fun openWhatsApp(filePath: String, caption: String): Boolean {
        val uri = uriForCacheFile(filePath) ?: return false
        val packages = listOf("com.whatsapp", "com.whatsapp.w4b")
        for (pkg in packages) {
            try {
                val intent = Intent(Intent.ACTION_SEND).apply {
                    setPackage(pkg)
                    type = "image/png"
                    putExtra(Intent.EXTRA_STREAM, uri)
                    if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                    clipData = ClipData.newRawUri("sticker", uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                startActivity(intent)
                return true
            } catch (_: Exception) {
                // Try next package
            }
        }
        return openSystemChooser(filePath, "image/png", caption)
    }

    private fun openSystemChooser(filePath: String, mimeType: String, caption: String): Boolean {
        val uri = uriForCacheFile(filePath) ?: return false
        return try {
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                clipData = ClipData.newRawUri("jellydrop", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(sendIntent, "JellyDrop Paylaş").apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            true
        } catch (_: Exception) {
            false
        }
    }
}
