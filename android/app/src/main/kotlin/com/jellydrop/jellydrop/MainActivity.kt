package com.jellydrop.jellydrop

import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.view.Surface
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val shareChannelName = "com.jellydrop/share"
    private val videoChannelName = "com.jellydrop/video"

    private var activeEncoder: Mp4SurfaceEncoder? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannelName)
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
                            result.success(savePngMediaStore(bytes, fileName))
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
                            result.success(saveSvgMediaStore(bytes, fileName))
                        } catch (e: Exception) {
                            result.error("SAVE_SVG_ERR", e.localizedMessage ?: e.toString(), null)
                        }
                    }

                    "shareInstagramStory" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "image/png"
                        val caption = call.argument<String>("caption") ?: ""
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(openInstagramStory(path, mimeType, caption))
                    }

                    "shareWhatsApp" -> {
                        val path = call.argument<String>("path")
                        val mimeType = call.argument<String>("mimeType") ?: "image/png"
                        val caption = call.argument<String>("caption") ?: ""
                        if (path == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(openWhatsApp(path, mimeType, caption))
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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, videoChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startVideo" -> {
                        val width = call.argument<Int>("width") ?: 1080
                        val height = call.argument<Int>("height") ?: 1920
                        val fps = call.argument<Int>("fps") ?: 24
                        val bitrate = call.argument<Int>("bitrate") ?: 12_000_000
                        val bgTop = call.argument<String>("bgTop") ?: "#09090B"
                        val bgBottom = call.argument<String>("bgBottom") ?: "#18181B"
                        val fileName = call.argument<String>("fileName") ?: "jellydrop.mp4"
                        try {
                            activeEncoder?.abort()
                            val outFile = File(cacheDir, fileName)
                            activeEncoder = Mp4SurfaceEncoder(
                                outputFile = outFile,
                                width = width,
                                height = height,
                                fps = fps,
                                bitrate = bitrate,
                                bgTopColor = Color.parseColor(bgTop),
                                bgBottomColor = Color.parseColor(bgBottom),
                            ).also { it.start() }
                            result.success(outFile.absolutePath)
                        } catch (e: Exception) {
                            activeEncoder?.abort()
                            activeEncoder = null
                            result.error("VIDEO_START_ERR", e.localizedMessage ?: e.toString(), null)
                        }
                    }

                    "addFrame" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val enc = activeEncoder
                        if (bytes == null || enc == null) {
                            result.error("VIDEO_FRAME_ERR", "Video kodlayıcı hazır değil", null)
                            return@setMethodCallHandler
                        }
                        try {
                            enc.addPngFrame(bytes)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("VIDEO_FRAME_ERR", e.localizedMessage ?: e.toString(), null)
                        }
                    }

                    "finishVideo" -> {
                        val saveToGallery = call.argument<Boolean>("saveToGallery") ?: false
                        val enc = activeEncoder
                        activeEncoder = null
                        if (enc == null) {
                            result.error("VIDEO_FINISH_ERR", "Aktif video oturumu yok", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val file = enc.finish()
                            val galleryPath = if (saveToGallery) {
                                saveVideoMediaStore(file, file.name)
                            } else {
                                null
                            }
                            result.success(
                                mapOf(
                                    "path" to file.absolutePath,
                                    "galleryPath" to galleryPath,
                                )
                            )
                        } catch (e: Exception) {
                            result.error("VIDEO_FINISH_ERR", e.localizedMessage ?: e.toString(), null)
                        }
                    }

                    "abortVideo" -> {
                        activeEncoder?.abort()
                        activeEncoder = null
                        result.success(true)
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

    /** Saves an SVG directly to public Downloads/JellyDrop via MediaStore. */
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

    /** Saves an MP4 video directly to public Movies/JellyDrop via MediaStore. */
    private fun saveVideoMediaStore(sourceFile: File, fileName: String): String {
        val cleanName = if (fileName.endsWith(".mp4", true)) fileName else "$fileName.mp4"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, cleanName)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/JellyDrop")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("Video MediaStore kaydı oluşturulamadı")
            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(sourceFile).use { input -> input.copyTo(out) }
                out.flush()
            } ?: throw IllegalStateException("Video dosyası yazılamadı")
            values.clear()
            values.put(MediaStore.Video.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return "Movies/JellyDrop/$cleanName"
        } else {
            @Suppress("DEPRECATION")
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES),
                "JellyDrop"
            )
            if (!dir.exists()) dir.mkdirs()
            val dst = File(dir, cleanName)
            sourceFile.copyTo(dst, overwrite = true)
            @Suppress("DEPRECATION")
            sendBroadcast(Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE, Uri.fromFile(dst)))
            return dst.absolutePath
        }
    }

    private fun uriForCacheFile(filePath: String): Uri? {
        val file = File(filePath)
        if (!file.exists()) return null
        return FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
    }

    private fun openInstagramStory(filePath: String, mimeType: String, caption: String): Boolean {
        val uri = uriForCacheFile(filePath) ?: return false

        try {
            val storyIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                setPackage("com.instagram.android")
                if (mimeType.startsWith("video/")) {
                    setDataAndType(uri, mimeType)
                } else {
                    setType(mimeType)
                    putExtra("interactive_asset_uri", uri)
                    putExtra("top_background_color", "#09090B")
                    putExtra("bottom_background_color", "#18181B")
                }
                putExtra("source_application", packageName)
                clipData = ClipData.newRawUri("jellydrop", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(storyIntent)
            return true
        } catch (_: Exception) {
            // Fall through to Instagram ACTION_SEND
        }

        try {
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                setPackage("com.instagram.android")
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                clipData = ClipData.newRawUri("jellydrop", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
            startActivity(sendIntent)
            return true
        } catch (_: Exception) {
            return openSystemChooser(filePath, mimeType, caption)
        }
    }

    private fun openWhatsApp(filePath: String, mimeType: String, caption: String): Boolean {
        val uri = uriForCacheFile(filePath) ?: return false
        val packages = listOf("com.whatsapp", "com.whatsapp.w4b")
        for (pkg in packages) {
            try {
                val intent = Intent(Intent.ACTION_SEND).apply {
                    setPackage(pkg)
                    type = mimeType
                    putExtra(Intent.EXTRA_STREAM, uri)
                    if (caption.isNotBlank()) putExtra(Intent.EXTRA_TEXT, caption)
                    clipData = ClipData.newRawUri("jellydrop", uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                grantUriPermission(pkg, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                startActivity(intent)
                return true
            } catch (_: Exception) {
                // Try next package
            }
        }
        return openSystemChooser(filePath, mimeType, caption)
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

/**
 * Hardware-accelerated H.264 1080x1920 Full HD MP4 encoder using Android's
 * built-in MediaCodec + MediaMuxer (zero external native libraries).
 */
private class Mp4SurfaceEncoder(
    private val outputFile: File,
    private val width: Int,
    private val height: Int,
    private val fps: Int,
    private val bitrate: Int,
    private val bgTopColor: Int,
    private val bgBottomColor: Int,
) {
    private var codec: MediaCodec? = null
    private var inputSurface: Surface? = null
    private var muxer: MediaMuxer? = null
    private var trackIndex = -1
    private var muxerStarted = false
    private var frameIndex = 0L
    private val bufferInfo = MediaCodec.BufferInfo()
    private val bitmapPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val bgPaint = Paint().apply {
        shader = LinearGradient(
            0f, 0f, 0f, height.toFloat(),
            bgTopColor, bgBottomColor,
            Shader.TileMode.CLAMP,
        )
    }

    fun start() {
        if (outputFile.exists()) outputFile.delete()
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, width, height).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
            setInteger(MediaFormat.KEY_FRAME_RATE, fps)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }
        val c = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        c.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        inputSurface = c.createInputSurface()
        c.start()
        codec = c
        muxer = MediaMuxer(outputFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
    }

    fun addPngFrame(pngBytes: ByteArray) {
        val surface = inputSurface ?: return
        val bmp = BitmapFactory.decodeByteArray(pngBytes, 0, pngBytes.size) ?: return
        try {
            val canvas = surface.lockCanvas(null)
            try {
                canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), bgPaint)
                // Fit the 4:3 sticker cleanly centered on the 1080x1920 Full HD Story frame
                val padX = width * 0.04f
                val targetW = width - padX * 2f
                val targetH = targetW * (bmp.height.toFloat() / bmp.width.toFloat())
                val top = (height - targetH) / 2f
                val dst = RectF(padX, top, padX + targetW, top + targetH)
                canvas.drawBitmap(bmp, Rect(0, 0, bmp.width, bmp.height), dst, bitmapPaint)
            } finally {
                surface.unlockCanvasAndPost(canvas)
            }
            drain(endOfStream = false)
        } finally {
            bmp.recycle()
        }
    }

    fun finish(): File {
        codec?.signalEndOfInputStream()
        drain(endOfStream = true)
        release()
        return outputFile
    }

    fun abort() {
        release()
        if (outputFile.exists()) outputFile.delete()
    }

    private fun drain(endOfStream: Boolean) {
        val c = codec ?: return
        val m = muxer ?: return
        val frameDurationUs = 1_000_000L / fps
        while (true) {
            val status = c.dequeueOutputBuffer(bufferInfo, if (endOfStream) 10_000L else 0L)
            when {
                status == MediaCodec.INFO_TRY_AGAIN_LATER -> {
                    if (!endOfStream) break
                }
                status == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    if (!muxerStarted) {
                        trackIndex = m.addTrack(c.outputFormat)
                        m.start()
                        muxerStarted = true
                    }
                }
                status >= 0 -> {
                    val outBuf = c.getOutputBuffer(status)
                    if (outBuf != null && bufferInfo.size > 0 && (bufferInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) == 0) {
                        if (muxerStarted) {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            // Stamp steady deterministic PTS for butter-smooth playback
                            bufferInfo.presentationTimeUs = frameIndex * frameDurationUs
                            frameIndex++
                            m.writeSampleData(trackIndex, outBuf, bufferInfo)
                        }
                    }
                    c.releaseOutputBuffer(status, false)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) break
                }
            }
        }
    }

    private fun release() {
        try { codec?.stop() } catch (_: Exception) {}
        try { codec?.release() } catch (_: Exception) {}
        try { inputSurface?.release() } catch (_: Exception) {}
        try { if (muxerStarted) muxer?.stop() } catch (_: Exception) {}
        try { muxer?.release() } catch (_: Exception) {}
        codec = null
        inputSurface = null
        muxer = null
        muxerStarted = false
    }
}
