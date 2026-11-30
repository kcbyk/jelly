package com.jellydrop.jellydrop

import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "com.jellydrop/share"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareInstagramStory" -> {
                        val path = call.argument<String>("path")
                        val topColor = call.argument<String>("topColor") ?: "#09090B"
                        val bottomColor = call.argument<String>("bottomColor") ?: "#18181B"
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(openInstagramStory(path, topColor, bottomColor))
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
                    else -> result.notImplemented()
                }
            }
    }

    private fun openInstagramStory(filePath: String, topColor: String, bottomColor: String): Boolean {
        val file = File(filePath)
        if (!file.exists()) return false
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)

        val intent = Intent("com.instagram.share.ADD_TO_STORY").apply {
            setType("image/png")
            putExtra("interactive_asset_uri", uri)
            putExtra("top_background_color", topColor)
            putExtra("bottom_background_color", bottomColor)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            setPackage("com.instagram.android")
        }

        return try {
            grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (intent.resolveActivity(packageManager) != null) {
                startActivity(intent)
                true
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun openWhatsApp(filePath: String, caption: String): Boolean {
        val file = File(filePath)
        if (!file.exists()) return false
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)

        val packages = listOf("com.whatsapp", "com.whatsapp.w4b")
        for (pkg in packages) {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                setPackage(pkg)
            }
            try {
                grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                if (intent.resolveActivity(packageManager) != null) {
                    startActivity(intent)
                    return true
                }
            } catch (_: Exception) {
                // Try next package
            }
        }
        return false
    }
}
