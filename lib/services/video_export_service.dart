import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../features/editor/editor_state.dart';

@immutable
class ExportedVideo {
  const ExportedVideo({required this.filePath, this.galleryPath});
  final String filePath;
  final String? galleryPath;
}

class VideoExportException implements Exception {
  const VideoExportException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Captures live 3D jelly + flowing `Aa` lyrics frames and encodes them into a
/// **1080×1920 Full HD (12 Mbps, H.264) MP4** via Android's native hardware
/// `MediaCodec` + `MediaMuxer` (zero external libraries).
class VideoExportService {
  const VideoExportService();

  static const _channel = MethodChannel('com.jellydrop/video');

  static const int videoWidth = 1080;
  static const int videoHeight = 1920;
  static const int fps = 24;
  static const int durationSeconds = 8; // 4 lyric lines × 2.0s each = 192 frames
  static const int bitrate = 12000000; // 12 Mbps Full HD

  Future<ExportedVideo> exportFullHdMp4({
    required GlobalKey boundaryKey,
    required EditorState editor,
    required bool saveToGallery,
    required ValueChanged<double> onProgress,
  }) async {
    if (kIsWeb || !Platform.isAndroid) {
      throw const VideoExportException(
        'Full HD MP4 video dışa aktarma Android cihazlarda donanım kodlayıcıyla çalışır.',
      );
    }

    final ctx = boundaryKey.currentContext;
    final ro = ctx?.findRenderObject();
    if (ro is! RenderRepaintBoundary) {
      throw const VideoExportException('Sticker alanı bulunamadı.');
    }

    final cleanTitle = editor.title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final fileName =
        'jellydrop_${cleanTitle.isEmpty ? 'video' : cleanTitle}_${DateTime.now().millisecondsSinceEpoch}.mp4';

    final bgTop = editor.bgMode == StudioBgMode.black ? '#000000' : '#0B0B0F';
    final bgBottom = editor.bgMode == StudioBgMode.black ? '#000000' : '#18181D';

    final savedElapsed = editor.elapsed;
    final savedFlow = editor.lyricsFlowing;
    final totalFrames = fps * durationSeconds;
    const framesPerLyric = fps * 2; // 2 seconds per lyric line
    final capturePixelRatio = (1080.0 / ro.size.width).clamp(2.0, 3.5);

    try {
      await _channel.invokeMethod<String>('startVideo', {
        'width': videoWidth,
        'height': videoHeight,
        'fps': fps,
        'bitrate': bitrate,
        'bgTop': bgTop,
        'bgBottom': bgBottom,
        'fileName': fileName,
      });

      // Pause auto-timer so we step lyrics & time deterministically per frame
      editor.setLyricsFlowing(false);

      for (var i = 0; i < totalFrames; i++) {
        // Step lyric line smoothly every 2 seconds across the 4-line selected window
        final lyricStep = (i ~/ framesPerLyric) % 4;
        editor.setExportFrameState(
          flowOffset: lyricStep,
          elapsed: savedElapsed + Duration(milliseconds: (i * 1000) ~/ fps),
        );

        await WidgetsBinding.instance.endOfFrame;

        final ui.Image frame = await ro.toImage(pixelRatio: capturePixelRatio);
        try {
          final data = await frame.toByteData(format: ui.ImageByteFormat.png);
          if (data != null) {
            await _channel.invokeMethod<bool>('addFrame', {
              'bytes': data.buffer.asUint8List(),
            });
          }
        } finally {
          frame.dispose();
        }

        onProgress((i + 1) / totalFrames);
      }

      final res = await _channel.invokeMapMethod<String, dynamic>('finishVideo', {
        'saveToGallery': saveToGallery,
      });
      final path = res?['path'] as String?;
      if (path == null) {
        throw const VideoExportException('MP4 dosyası oluşturulamadı.');
      }
      return ExportedVideo(
        filePath: path,
        galleryPath: res?['galleryPath'] as String?,
      );
    } on PlatformException catch (e) {
      await _channel.invokeMethod('abortVideo').catchError((_) {});
      throw VideoExportException(e.message ?? 'Video oluşturulamadı.');
    } catch (e) {
      await _channel.invokeMethod('abortVideo').catchError((_) {});
      if (e is VideoExportException) rethrow;
      throw VideoExportException('Video hatası: $e');
    } finally {
      // Restore user's playback & lyrics state cleanly
      editor.setExportFrameState(flowOffset: 0, elapsed: savedElapsed);
      editor.setLyricsFlowing(savedFlow);
    }
  }
}
