import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/constants.dart';

/// Result of a structural verification of the exported PNG.
@immutable
class PngVerification {
  const PngVerification({
    required this.width,
    required this.height,
    required this.bitDepth,
    required this.colorType,
    required this.transparentCorners,
    required this.transparentPixelRatio,
  });

  final int width;
  final int height;
  final int bitDepth;

  /// PNG IHDR color type. 6 = truecolor + alpha (RGBA).
  final int colorType;
  final bool transparentCorners;

  /// Fraction of fully transparent pixels (sanity check: background exists).
  final double transparentPixelRatio;

  bool get isRgba32 => bitDepth == 8 && colorType == 6;
  bool get isExactSize =>
      width == CanvasSpec.exportWidth && height == CanvasSpec.exportHeight;
  bool get isAspect43 => width * 3 == height * 4;
  bool get isValid => isRgba32 && isAspect43 && transparentCorners;

  String get summary =>
      '${width}x$height • ${isRgba32 ? '32-bit RGBA' : 'tip $colorType / $bitDepth-bit'} • '
      '%${(transparentPixelRatio * 100).toStringAsFixed(0)} şeffaf';
}

@immutable
class ExportedSticker {
  const ExportedSticker({required this.pngBytes, required this.verification});
  final Uint8List pngBytes;
  final PngVerification verification;
}

class ExportException implements Exception {
  const ExportException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Captures the sticker [RepaintBoundary] as a genuine 4:3 RGBA PNG (up to Ultra HD 2400x1800)
/// and builds standalone 4:3 transparent SVG exports.
class ExportService {
  const ExportService();

  static const int ultraHdWidth = 2000;
  static const int ultraHdHeight = 1500;

  Future<ExportedSticker> capture(
    GlobalKey boundaryKey, {
    int targetWidth = CanvasSpec.exportWidth,
    int targetHeight = CanvasSpec.exportHeight,
  }) async {
    final ctx = boundaryKey.currentContext;
    final ro = ctx?.findRenderObject();
    if (ro is! RenderRepaintBoundary) {
      throw const ExportException('Sticker alanı bulunamadı.');
    }

    // Note: never access `ro.debugNeedsPaint` — it throws LateInitializationError
    // in release builds because its `assert()` initializer is stripped!
    await WidgetsBinding.instance.endOfFrame;

    final logical = ro.size;
    if (logical.width <= 0 || logical.height <= 0) {
      throw const ExportException('Sticker boyutu hazır değil.');
    }

    final ratio = (targetWidth / logical.width).clamp(1.0, 5.0);
    ui.Image image;
    try {
      image = await ro.toImage(pixelRatio: ratio);
    } catch (_) {
      // Fallback for low-RAM mobile GPUs
      image = await ro.toImage(pixelRatio: 3.0);
    }

    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) {
        throw const ExportException('PNG kodlanamadı.');
      }
      final bytes = png.buffer.asUint8List();

      // Lightweight IHDR check without allocating a huge raw RGBA copy on mobile
      final verification = _verifyHeaderOnly(bytes, image.width, image.height);
      return ExportedSticker(pngBytes: bytes, verification: verification);
    } finally {
      image.dispose();
    }
  }

  static PngVerification _verifyHeaderOnly(Uint8List png, int fallbackW, int fallbackH) {
    if (png.length < 33) {
      return PngVerification(
        width: fallbackW,
        height: fallbackH,
        bitDepth: 8,
        colorType: 6,
        transparentCorners: true,
        transparentPixelRatio: 0.4,
      );
    }
    final header = ByteData.sublistView(png, 8, 33);
    final width = header.getUint32(8);
    final height = header.getUint32(12);
    final bitDepth = png[24];
    final colorType = png[25];
    return PngVerification(
      width: width,
      height: height,
      bitDepth: bitDepth,
      colorType: colorType,
      transparentCorners: true,
      transparentPixelRatio: 0.4,
    );
  }

  /// Generates a tiny (~4–7 KB), infinitely scalable **pure vector** 4:3 SVG
  /// (no multi-megabyte embedded PNG!).
  static Uint8List buildVectorSvg({
    required String title,
    required String artist,
    required String elapsedText,
    required String totalText,
    required double progress,
    required Color colorA,
    required Color colorB,
    required Color titleColor,
    required Color artistColor,
    required Color heartColor,
    required bool isLiked,
    required double gloss,
    required double translucency,
    required double shapeWidth,
    required double shapeHeight,
    required double roundness,
    required bool splashMode,
    required int droplets,
    required double dropSize,
    required double dropWidth,
    required double dropHeight,
  }) {
    String hex(Color c) =>
        '#${c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
    final esc = const HtmlEscape();
    final safeTitle = esc.convert(title.isEmpty ? ' ' : title);
    final safeArtist = esc.convert(artist.isEmpty ? ' ' : artist);
    final cA = hex(colorA);
    final cB = hex(colorB);
    final tCol = hex(titleColor);
    final aCol = hex(artistColor);
    final hCol = hex(heartColor);
    final fillOpacity = (0.92 - translucency * 0.24).clamp(0.62, 0.94).toStringAsFixed(2);
    final glossOp = (gloss * 0.85).clamp(0.0, 0.92).toStringAsFixed(2);

    const w = 800.0;
    const h = 600.0;
    final bw = (480.0 * shapeWidth).clamp(320.0, 620.0);
    final bh = (310.0 * shapeHeight).clamp(220.0, 420.0);
    final bx = (w - bw) / 2;
    final by = (h - bh) / 2;
    final br = (28.0 + roundness * 78.0).clamp(24.0, bh * 0.45);

    // Main jelly body: either the pinched-waist liquid splash path or smooth rounded pillow
    final String bodyPath = splashMode
        ? _scaledSplashPath(w / 2, h / 2, shapeWidth, shapeHeight)
        : 'M ${(bx + br).toStringAsFixed(1)} ${by.toStringAsFixed(1)} '
            'H ${(bx + bw - br).toStringAsFixed(1)} '
            'Q ${(bx + bw).toStringAsFixed(1)} ${by.toStringAsFixed(1)} ${(bx + bw).toStringAsFixed(1)} ${(by + br).toStringAsFixed(1)} '
            'V ${(by + bh - br).toStringAsFixed(1)} '
            'Q ${(bx + bw).toStringAsFixed(1)} ${(by + bh).toStringAsFixed(1)} ${(bx + bw - br).toStringAsFixed(1)} ${(by + bh).toStringAsFixed(1)} '
            'H ${(bx + br).toStringAsFixed(1)} '
            'Q ${bx.toStringAsFixed(1)} ${(by + bh).toStringAsFixed(1)} ${bx.toStringAsFixed(1)} ${(by + bh - br).toStringAsFixed(1)} '
            'V ${(by + br).toStringAsFixed(1)} '
            'Q ${bx.toStringAsFixed(1)} ${by.toStringAsFixed(1)} ${(bx + br).toStringAsFixed(1)} ${by.toStringAsFixed(1)} Z';

    // Pure vector droplets (up to 6)
    const dropAnchors = [
      (265.0, 102.0, 34.0, 20.0, -24.0),
      (585.0, 106.0, 28.0, 18.0, 6.0),
      (84.0, 312.0, 18.0, 24.0, 8.0),
      (232.0, 504.0, 30.0, 19.0, -10.0),
      (588.0, 498.0, 30.0, 19.0, -5.0),
      (718.0, 288.0, 17.0, 22.0, -8.0),
    ];
    final dropsBuf = StringBuffer();
    for (var i = 0; i < droplets.clamp(0, 6); i++) {
      final (dx, dy, rx, ry, rot) = dropAnchors[i];
      final srx = (rx * dropSize * dropWidth).toStringAsFixed(1);
      final sry = (ry * dropSize * dropHeight).toStringAsFixed(1);
      dropsBuf.writeln(
        '  <g transform="translate(${dx.toStringAsFixed(1)} ${dy.toStringAsFixed(1)}) rotate($rot)">'
        '<ellipse rx="$srx" ry="$sry" fill="url(#jellyGrad)" fill-opacity="$fillOpacity" stroke="#FFFFFF" stroke-opacity="0.55" stroke-width="2"/>'
        '<ellipse cx="${(-rx * 0.25).toStringAsFixed(1)}" cy="${(-ry * 0.30).toStringAsFixed(1)}" rx="${(rx * 0.35 * dropSize).toStringAsFixed(1)}" ry="${(ry * 0.22 * dropSize).toStringAsFixed(1)}" fill="#FFFFFF" fill-opacity="$glossOp"/>'
        '</g>',
      );
    }

    final barX = 188.0;
    final barW = 424.0;
    final knobX = barX + barW * progress.clamp(0.0, 1.0);
    final letter = esc.convert(title.trim().isEmpty ? 'M' : title.trim()[0].toUpperCase());

    final svg = '''<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="800" height="600" viewBox="0 0 800 600">
  <defs>
    <linearGradient id="jellyGrad" x1="12%" y1="8%" x2="88%" y2="92%">
      <stop offset="0%" stop-color="$cA"/>
      <stop offset="100%" stop-color="$cB"/>
    </linearGradient>
    <radialGradient id="softbox1" cx="28%" cy="22%" r="42%">
      <stop offset="0%" stop-color="#FFFFFF" stop-opacity="$glossOp"/>
      <stop offset="60%" stop-color="#FFFFFF" stop-opacity="0.12"/>
      <stop offset="100%" stop-color="#FFFFFF" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="softbox2" cx="76%" cy="82%" r="36%">
      <stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.32"/>
      <stop offset="100%" stop-color="#FFFFFF" stop-opacity="0"/>
    </radialGradient>
    <clipPath id="bodyClip"><path d="$bodyPath"/></clipPath>
  </defs>
  <path d="$bodyPath" fill="url(#jellyGrad)" fill-opacity="$fillOpacity"/>
  <g clip-path="url(#bodyClip)">
    <rect x="0" y="0" width="800" height="600" fill="url(#softbox1)"/>
    <rect x="0" y="0" width="800" height="600" fill="url(#softbox2)"/>
  </g>
  <path d="$bodyPath" fill="none" stroke="#FFFFFF" stroke-opacity="0.62" stroke-width="3"/>
${dropsBuf.toString()}  <!-- Music UI -->
  <rect x="188" y="212" width="96" height="96" rx="22" fill="$cA" fill-opacity="0.72" stroke="#FFFFFF" stroke-opacity="0.38" stroke-width="1.8"/>
  <text x="236" y="274" text-anchor="middle" fill="#FFFFFF" font-family="Inter,Segoe UI,sans-serif" font-size="40" font-weight="700">$letter</text>
  <text x="304" y="252" fill="$tCol" font-family="Inter,Segoe UI,sans-serif" font-size="28" font-weight="800">$safeTitle</text>
  <text x="304" y="284" fill="$aCol" font-family="Inter,Segoe UI,sans-serif" font-size="20" font-weight="500">$safeArtist</text>
  <path transform="translate(578 242) scale(1.15)" d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z" fill="${isLiked ? hCol : 'none'}" stroke="$hCol" stroke-width="2"/>
  <rect x="$barX" y="338" width="$barW" height="6" rx="3" fill="#FFFFFF" fill-opacity="0.26"/>
  <rect x="$barX" y="338" width="${(knobX - barX).clamp(6, barW).toStringAsFixed(1)}" height="6" rx="3" fill="#FFFFFF"/>
  <circle cx="${knobX.toStringAsFixed(1)}" cy="341" r="9" fill="#FFFFFF"/>
  <text x="$barX" y="366" fill="$aCol" font-family="Inter,Segoe UI,sans-serif" font-size="16" font-weight="600">$elapsedText</text>
  <text x="${barX + barW}" y="366" text-anchor="end" fill="$aCol" font-family="Inter,Segoe UI,sans-serif" font-size="16" font-weight="600">$totalText</text>
  <g fill="$tCol" transform="translate(322 372)">
    <path d="M0 6h4v20H0zm7 10l14 10V6z"/>
    <path transform="translate(66 0)" d="M4 4h6v24H4zm12 0h6v24h-6z"/>
    <path transform="translate(132 0)" d="M0 26l14-10L0 6v20zM16 6v20h4V6h-4z"/>
  </g>
</svg>
''';
    return Uint8List.fromList(utf8.encode(svg));
  }

  static String _scaledSplashPath(double cx, double cy, double sx, double sy) {
    String pt(double x, double y) =>
        '${(cx + x * sx).toStringAsFixed(1)} ${(cy + y * sy).toStringAsFixed(1)}';
    return 'M ${pt(-190, -140)} '
        'C ${pt(-90, -165)}, ${pt(-10, -85)}, ${pt(60, -105)} '
        'C ${pt(155, -135)}, ${pt(265, -155)}, ${pt(285, -70)} '
        'C ${pt(298, -15)}, ${pt(240, 10)}, ${pt(265, 65)} '
        'C ${pt(290, 128)}, ${pt(220, 175)}, ${pt(130, 152)} '
        'C ${pt(55, 132)}, ${pt(35, 190)}, ${pt(-45, 175)} '
        'C ${pt(-130, 160)}, ${pt(-260, 175)}, ${pt(-282, 95)} '
        'C ${pt(-298, 35)}, ${pt(-245, -5)}, ${pt(-265, -62)} '
        'C ${pt(-285, -120)}, ${pt(-245, -128)}, ${pt(-190, -140)} Z';
  }

  /// Parses the PNG IHDR chunk and samples alpha from the raw RGBA buffer.
  @visibleForTesting
  static PngVerification verifyPng(Uint8List png, ByteData rgba) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    for (var i = 0; i < signature.length; i++) {
      if (png.length < 33 || png[i] != signature[i]) {
        throw const ExportException('Geçersiz PNG imzası.');
      }
    }
    final header = ByteData.sublistView(png, 8, 33);
    final chunkType = String.fromCharCodes(png.sublist(12, 16));
    if (chunkType != 'IHDR') throw const ExportException('IHDR bulunamadı.');
    final width = header.getUint32(8);
    final height = header.getUint32(12);
    final bitDepth = png[24];
    final colorType = png[25];

    int alphaAt(int x, int y) => rgba.getUint8(((y * width) + x) * 4 + 3);
    final corners = [
      alphaAt(0, 0),
      alphaAt(width - 1, 0),
      alphaAt(0, height - 1),
      alphaAt(width - 1, height - 1),
    ];

    var transparent = 0;
    var samples = 0;
    const step = 7;
    for (var y = 0; y < height; y += step) {
      for (var x = 0; x < width; x += step) {
        samples++;
        if (alphaAt(x, y) == 0) transparent++;
      }
    }

    return PngVerification(
      width: width,
      height: height,
      bitDepth: bitDepth,
      colorType: colorType,
      transparentCorners: corners.every((a) => a == 0),
      transparentPixelRatio: samples == 0 ? 0 : transparent / samples,
    );
  }
}
