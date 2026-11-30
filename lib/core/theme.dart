import 'package:flutter/material.dart';

import 'constants.dart';

ThemeData buildJellyTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFFE4E4E7),
      secondary: Color(0xFFA1A1AA),
      surface: AppColors.panel,
      onSurface: AppColors.textPrimary,
      onPrimary: Color(0xFF09090B),
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.background,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: AppColors.sliderFill,
      inactiveTrackColor: AppColors.sliderTrack,
      thumbColor: const Color(0xFF18181B),
      overlayColor: const Color(0x22FFFFFF),
      trackHeight: 6,
      thumbShape: const _StudioSliderThumbShape(),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xE6101012),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      hintStyle: const TextStyle(color: AppColors.textMuted),
      labelStyle: const TextStyle(color: AppColors.textSecondary),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: Color(0x5CFFFFFF)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xF51A1A1E),
      contentTextStyle: const TextStyle(color: AppColors.textPrimary, fontSize: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: const BorderSide(color: Color(0x29FFFFFF)),
      ),
    ),
  );
}

/// Monochrome dark thumb with a subtle gray border, matching the HTML reference.
class _StudioSliderThumbShape extends SliderComponentShape {
  const _StudioSliderThumbShape();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size.fromRadius(11);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(
      center + const Offset(0, 2),
      11,
      Paint()
        ..color = const Color(0x99000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(center, 10.5, Paint()..color = const Color(0xFF18181B));
    canvas.drawCircle(
      center,
      10.5,
      Paint()
        ..color = const Color(0xFF8C8C94)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }
}
