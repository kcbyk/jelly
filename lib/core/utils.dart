import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Formats a duration as `m:ss` (or `h:mm:ss`).
String formatDuration(Duration d) {
  final totalSeconds = d.inSeconds.clamp(0, 359999);
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  final ss = s.toString().padLeft(2, '0');
  if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
  return '$m:$ss';
}

/// Parses `m:ss`, `mm:ss`, `h:mm:ss` or plain seconds. Returns null if invalid.
Duration? parseDuration(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;
  final parts = text.split(':');
  if (parts.length > 3) return null;
  final nums = <int>[];
  for (final p in parts) {
    final v = int.tryParse(p);
    if (v == null || v < 0) return null;
    nums.add(v);
  }
  var seconds = 0;
  for (final n in nums) {
    seconds = seconds * 60 + n;
  }
  return Duration(seconds: seconds);
}

/// `#RRGGBB` hex string for prompts and labels.
String colorToHex(Color c) {
  final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
  final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
  final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
  return '#$r$g$b'.toUpperCase();
}

/// Readable ink for the music overlay given the jelly gradient.
@immutable
class InkStyle {
  const InkStyle({
    required this.primary,
    required this.secondary,
    required this.shadows,
    required this.track,
    required this.isDarkInk,
  });

  final Color primary;
  final Color secondary;
  final List<Shadow> shadows;
  final Color track;
  final bool isDarkInk;
}

InkStyle inkFor(Color a, Color b) {
  final lum = (a.computeLuminance() + b.computeLuminance()) / 2;
  final brightest = math.max(a.computeLuminance(), b.computeLuminance());
  // Bright pastel jelly → deep tinted ink with a soft white halo.
  if (lum > 0.52 || brightest > 0.72) {
    final hsl = HSLColor.fromColor(Color.lerp(a, b, 0.5)!);
    final deep = hsl.withLightness(0.14).withSaturation(math.min(hsl.saturation, 0.55)).toColor();
    return InkStyle(
      primary: deep,
      secondary: deep.withValues(alpha: 0.72),
      shadows: const [
        Shadow(color: Color(0x66FFFFFF), blurRadius: 6),
        Shadow(color: Color(0x33FFFFFF), blurRadius: 1, offset: Offset(0, 0.5)),
      ],
      track: deep.withValues(alpha: 0.22),
      isDarkInk: true,
    );
  }
  // Deep neon jelly → crisp white ink with a feathered dark halo (no boxes).
  return const InkStyle(
    primary: Colors.white,
    secondary: Color(0xD9FFFFFF),
    shadows: [
      Shadow(color: Color(0x40000000), blurRadius: 6),
      Shadow(color: Color(0x33000000), blurRadius: 1.5, offset: Offset(0, 0.5)),
    ],
    track: Color(0x40FFFFFF),
    isDarkInk: false,
  );
}
