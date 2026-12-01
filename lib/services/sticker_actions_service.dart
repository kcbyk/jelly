import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:super_clipboard/super_clipboard.dart';

import 'web_download_stub.dart' if (dart.library.js_interop) 'web_download_web.dart';

/// Outcome of a sticker action, rendered as a toast by the UI.
class ActionOutcome {
  const ActionOutcome.ok(this.message) : success = true;
  const ActionOutcome.fail(this.message) : success = false;
  final bool success;
  final String message;
}

/// Copy / download (PNG & SVG) / native share actions for exported stickers.
class StickerActionsService {
  const StickerActionsService();

  static const _album = 'JellyDrop';
  static const _shareChannel = MethodChannel('com.jellydrop/share');

  String _baseName([String? slug]) {
    final clean = (slug ?? '')
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final prefix = clean.isEmpty ? 'jellydrop' : 'jellydrop_$clean';
    return '${prefix}_${DateTime.now().millisecondsSinceEpoch}';
  }

  Future<File> _writeCacheFile(Uint8List bytes, String fileName) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Shares a rendered MP4 video directly to Instagram Stories / Reels (Android native).
  Future<ActionOutcome> shareVideoToInstagram(
    String filePath, {
    required String title,
    required String artist,
  }) async {
    final songQuery = '${title.trim()} ${artist.trim()}'.trim();
    if (songQuery.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: songQuery));
    }
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final ok = await _shareChannel.invokeMethod<bool>('shareInstagramStory', {
          'path': filePath,
          'mimeType': 'video/mp4',
          'caption': songQuery,
        });
        if (ok == true) {
          return ActionOutcome.ok(
            'Instagram Hikaye video ile açıldı! Müzik için “$songQuery” kopyalandı 🎵',
          );
        }
      } catch (e) {
        return ActionOutcome.fail('Instagram açılamadı: $e');
      }
    }
    return const ActionOutcome.fail('Video paylaşımı Android cihazlarda desteklenir.');
  }

  /// Shares a rendered MP4 video directly to WhatsApp Status / Chat (Android native).
  Future<ActionOutcome> shareVideoToWhatsApp(
    String filePath, {
    required String title,
    required String artist,
  }) async {
    final caption = '${title.trim()} — ${artist.trim()}'.trim();
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final ok = await _shareChannel.invokeMethod<bool>('shareWhatsApp', {
          'path': filePath,
          'mimeType': 'video/mp4',
          'caption': caption,
        });
        if (ok == true) {
          return const ActionOutcome.ok('WhatsApp video paylaşımı açıldı ✓');
        }
      } catch (e) {
        return ActionOutcome.fail('WhatsApp açılamadı: $e');
      }
    }
    return const ActionOutcome.fail('Video paylaşımı Android cihazlarda desteklenir.');
  }

  /// Opens Instagram Stories directly with the transparent PNG placed as an
  /// interactive sticker (Android native `ADD_TO_STORY` with `ACTION_SEND` fallback).
  Future<ActionOutcome> shareToInstagramStory(
    Uint8List png, {
    required String title,
    required String artist,
    Rect? origin,
  }) async {
    final songQuery = '${title.trim()} ${artist.trim()}'.trim();
    if (songQuery.isNotEmpty) {
      await Clipboard.setData(ClipboardData(text: songQuery));
    }
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final file = await _writeCacheFile(png, '${_baseName(title)}.png');
        final launched = await _shareChannel.invokeMethod<bool>('shareInstagramStory', {
          'path': file.path,
          'caption': songQuery,
        });
        if (launched == true) {
          return ActionOutcome.ok(
            'Instagram açıldı! Müzik için “$songQuery” panoya kopyalandı 🎵',
          );
        }
      } catch (e) {
        return ActionOutcome.fail('Instagram açılamadı: $e');
      }
    }
    return share(png, slug: title, text: songQuery, origin: origin);
  }

  /// Opens WhatsApp directly with the transparent PNG ready for Status / Chat.
  Future<ActionOutcome> shareToWhatsApp(
    Uint8List png, {
    required String title,
    required String artist,
    Rect? origin,
  }) async {
    final caption = '${title.trim()} — ${artist.trim()}'.trim();
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final file = await _writeCacheFile(png, '${_baseName(title)}.png');
        final launched = await _shareChannel.invokeMethod<bool>('shareWhatsApp', {
          'path': file.path,
          'caption': caption,
        });
        if (launched == true) {
          return const ActionOutcome.ok('WhatsApp açıldı — Durum veya sohbette paylaşabilirsin ✓');
        }
      } catch (e) {
        return ActionOutcome.fail('WhatsApp açılamadı: $e');
      }
    }
    return share(png, slug: title, text: caption, origin: origin);
  }

  /// Copies the PNG (with alpha) to the system clipboard so it can be pasted
  /// straight into an Instagram Story text field.
  Future<ActionOutcome> copyToClipboard(Uint8List png) async {
    final clipboard = SystemClipboard.instance;
    if (clipboard == null) {
      return const ActionOutcome.fail('Bu cihazda pano erişimi desteklenmiyor.');
    }
    try {
      final item = DataWriterItem(suggestedName: '${_baseName()}.png');
      item.add(Formats.png(png));
      await clipboard.write([item]);
      return const ActionOutcome.ok(
        'Sticker kopyalandı! Instagram Hikaye → Metin → Yapıştır 🎉',
      );
    } catch (e) {
      return ActionOutcome.fail('Kopyalanamadı: $e');
    }
  }

  /// Saves/downloads high-res transparent PNG directly to the device gallery.
  Future<ActionOutcome> saveToGallery(Uint8List png, {String? slug}) async {
    final name = _baseName(slug);
    if (kIsWeb) {
      final ok = await triggerWebDownload(png, '$name.png', 'image/png');
      return ok
          ? const ActionOutcome.ok('En yüksek kalitede PNG indirildi ✓')
          : const ActionOutcome.fail('Tarayıcı indirmesi başlatılamadı.');
    }
    if (Platform.isAndroid) {
      try {
        final savedPath = await _shareChannel.invokeMethod<String>('savePngToGallery', {
          'bytes': png,
          'fileName': '$name.png',
        });
        return ActionOutcome.ok('PNG kaydedildi ✓ ($savedPath)');
      } catch (e) {
        return ActionOutcome.fail('PNG kaydedilemedi: $e');
      }
    }
    try {
      await Gal.putImageBytes(png, album: _album, name: name);
      return const ActionOutcome.ok('Galeriye kaydedildi ✓ (Albüm: JellyDrop)');
    } on GalException catch (e) {
      if (e.type == GalExceptionType.permissionDenied) {
        return const ActionOutcome.fail('Galeri izni verilmedi.');
      }
      return ActionOutcome.fail('Kaydedilemedi: ${e.type.message}');
    } catch (e) {
      return ActionOutcome.fail('Kaydedilemedi: $e');
    }
  }

  /// Downloads/saves standalone pure-vector SVG directly to the device Downloads folder.
  Future<ActionOutcome> saveSvg(Uint8List svgBytes, {String? slug, Rect? origin}) async {
    final fileName = '${_baseName(slug)}.svg';
    if (kIsWeb) {
      final ok = await triggerWebDownload(svgBytes, fileName, 'image/svg+xml;charset=utf-8');
      return ok
          ? const ActionOutcome.ok('SVG dosyası indirildi ✓')
          : const ActionOutcome.fail('SVG indirilemedi.');
    }
    if (Platform.isAndroid) {
      try {
        final savedPath = await _shareChannel.invokeMethod<String>('saveSvgToDownloads', {
          'bytes': svgBytes,
          'fileName': fileName,
        });
        return ActionOutcome.ok('SVG cihaza kaydedildi ✓ ($savedPath)');
      } catch (e) {
        return ActionOutcome.fail('SVG kaydedilemedi: $e');
      }
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(svgBytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/svg+xml', name: fileName)],
          subject: fileName,
          sharePositionOrigin: origin,
        ),
      );
      return ActionOutcome.ok('SVG kaydedildi ✓ ($fileName)');
    } catch (e) {
      return ActionOutcome.fail('SVG kaydedilemedi: $e');
    }
  }

  /// Opens the native OS Share Sheet directly (Android/iOS: Instagram, WhatsApp, etc.).
  Future<ActionOutcome> share(
    Uint8List png, {
    String? slug,
    String? text,
    Rect? origin,
  }) async {
    final fileName = '${_baseName(slug)}.png';
    final caption = (text != null && text.isNotEmpty) ? text : 'JellyDrop 🫧';
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final file = await _writeCacheFile(png, fileName);
        final ok = await _shareChannel.invokeMethod<bool>('shareSystem', {
          'path': file.path,
          'mimeType': 'image/png',
          'caption': caption,
        });
        return ok == true
            ? const ActionOutcome.ok('Paylaşım menüsü açıldı ✓')
            : const ActionOutcome.fail('Paylaşım menüsü açılamadı.');
      } catch (e) {
        return ActionOutcome.fail('Paylaşılamadı: $e');
      }
    }
    try {
      final XFile xFile;
      if (kIsWeb) {
        xFile = XFile.fromData(png, mimeType: 'image/png', name: fileName);
      } else {
        final file = await _writeCacheFile(png, fileName);
        xFile = XFile(file.path, mimeType: 'image/png', name: fileName);
      }
      final result = await SharePlus.instance.share(
        ShareParams(
          files: [xFile],
          text: caption,
          sharePositionOrigin: origin,
        ),
      );
      if (result.status == ShareResultStatus.dismissed) {
        return const ActionOutcome.ok('Paylaşım kapatıldı.');
      }
      return const ActionOutcome.ok('Paylaşıma hazır ✓');
    } catch (e) {
      return ActionOutcome.fail('Paylaşılamadı: $e');
    }
  }
}
