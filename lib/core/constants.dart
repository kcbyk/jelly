import 'package:flutter/material.dart';

/// Canvas geometry. The sticker composition is laid out at a fixed logical
/// 4:3 size and rasterised at [exportPixelRatio] for a 1600x1200 PNG.
abstract final class CanvasSpec {
  static const double logicalWidth = 400;
  static const double logicalHeight = 300;
  static const double aspectRatio = 4 / 3;
  static const int exportWidth = 1600;
  static const int exportHeight = 1200;
  static const double exportPixelRatio = exportWidth / logicalWidth; // 4.0

  /// Safe area (logical px) for the music UI, centred inside the jelly core.
  static const double overlayWidth = 236;
  static const double overlayHeight = 146;
}

/// Pure monochrome OLED Studio palette (matching Jelly Player Studio).
abstract final class AppColors {
  static const Color background = Color(0xFF000000);
  static const Color panel = Color(0xFF141416);
  static const Color panelHigh = Color(0xFF18181B);
  static const Color panelHover = Color(0xFF222226);
  static const Color border = Color(0x1CFFFFFF); // rgba(255,255,255,0.11)
  static const Color borderStrong = Color(0x3DFFFFFF); // rgba(255,255,255,0.24)
  static const Color cyan = Color(0xFFE4E4E7); // monochrome light accent
  static const Color violet = Color(0xFF3F3F46); // monochrome mid accent
  static const Color textPrimary = Color(0xFFF5F5F7);
  static const Color textSecondary = Color(0x8FFFFFFF); // 56% white
  static const Color textMuted = Color(0x61FFFFFF); // 38% white
  static const Color sliderTrack = Color(0xFF26262A);
  static const Color sliderFill = Color(0xFFA1A1AA);
  static const Color success = Color(0xFF34D399);
  static const Color danger = Color(0xFFFCA5A5);

  static const LinearGradient accent = LinearGradient(
    colors: [Color(0xFF3F3F46), Color(0xFFA1A1AA)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );
}

@immutable
class JellyPalette {
  const JellyPalette({
    required this.name,
    required this.subtitle,
    required this.colorA,
    required this.colorB,
  });

  final String name;
  final String subtitle;
  final Color colorA;
  final Color colorB;
}

abstract final class JellyPresets {
  static const List<JellyPalette> all = [
    JellyPalette(
      name: 'Obsidyen',
      subtitle: 'Koyu Cam',
      colorA: Color(0xFF565864),
      colorB: Color(0xFF23242B),
    ),
    JellyPalette(
      name: 'Grafit',
      subtitle: 'Füme',
      colorA: Color(0xFF52525B),
      colorB: Color(0xFF18181B),
    ),
    JellyPalette(
      name: 'Gümüş Cam',
      subtitle: 'Buz Gri',
      colorA: Color(0xFFA1A1AA),
      colorB: Color(0xFF27272A),
    ),
    JellyPalette(
      name: 'Okyanus',
      subtitle: 'Derin Mavi',
      colorA: Color(0xFF0284C7),
      colorB: Color(0xFF0C2742),
    ),
    JellyPalette(
      name: 'Zümrüt',
      subtitle: 'Yeşil Cam',
      colorA: Color(0xFF10B981),
      colorB: Color(0xFF063329),
    ),
    JellyPalette(
      name: 'Şeftali',
      subtitle: 'Turuncu',
      colorA: Color(0xFFF97316),
      colorB: Color(0xFF431407),
    ),
    JellyPalette(
      name: 'Gül Cam',
      subtitle: 'Kızıl',
      colorA: Color(0xFFE11D48),
      colorB: Color(0xFF3F0A1D),
    ),
    JellyPalette(
      name: 'Cyber Jelly',
      subtitle: 'Mor → Mavi',
      colorA: Color(0xFF8B5CF6),
      colorB: Color(0xFF06B6D4),
    ),
  ];
}

abstract final class AppStrings {
  static const String appName = 'JellyDrop';
  static const String headerTitle = 'Müzik Oynatıcısı';
  static const String headerTime = 'şimdi';
  static const String defaultTitle = 'Dünya';
  static const String defaultArtist = 'Heijan30';
}
