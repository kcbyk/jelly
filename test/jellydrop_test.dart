import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jellydrop/core/constants.dart';
import 'package:jellydrop/core/utils.dart';
import 'package:jellydrop/features/editor/editor_state.dart';
import 'package:jellydrop/services/ai_jelly_service.dart';
import 'package:jellydrop/services/export_service.dart';
import 'package:jellydrop/services/itunes_service.dart';

void main() {
  group('ITunesService', () {
    test('upgrades 100x100bb and 60x60bb artwork URLs to 600x600bb', () {
      expect(
        ITunesService.upgradeArtwork('https://is1-ssl.mzstatic.com/image/thumb/100x100bb.jpg'),
        'https://is1-ssl.mzstatic.com/image/thumb/600x600bb.jpg',
      );
      expect(
        ITunesService.upgradeArtwork('https://is1-ssl.mzstatic.com/image/thumb/60x60bb.jpg'),
        'https://is1-ssl.mzstatic.com/image/thumb/600x600bb.jpg',
      );
      expect(ITunesService.upgradeArtwork(''), '');
    });
  });

  group('AiJellyService', () {
    test('builds exact prompt template with color1 and color2', () {
      const expected =
          'Transform the screenshot into a premium Korean-inspired 3D jelly music player. '
          'Preserve all original text, album artwork, timestamps, progress, and icons exactly. '
          'Create an organic, asymmetrical, glossy translucent jelly blob with a seamless '
          'two-color gradient from #8B5CF6 to #06B6D4. Add 3-4 matching floating jelly droplets, '
          'realistic refraction, soft reflections, and liquid depth. Sharp readable UI. '
          'High-resolution 4:3 PNG, genuine transparent RGBA background PNG, centered, uncropped, '
          'no shadows or decorations.';
      expect(AiJellyService.buildPrompt('#8B5CF6', '#06B6D4'), expected);
    });
  });

  group('ExportService.verifyPng', () {
    test('validates 1600x1200 32-bit RGBA PNG with transparent corners', () {
      const w = CanvasSpec.exportWidth;
      const h = CanvasSpec.exportHeight;
      final png = Uint8List(33);
      // PNG signature
      png.setRange(0, 8, [137, 80, 78, 71, 13, 10, 26, 10]);
      final bd = ByteData.sublistView(png);
      bd.setUint32(8, 13); // IHDR length
      png.setRange(12, 16, 'IHDR'.codeUnits);
      bd.setUint32(16, w);
      bd.setUint32(20, h);
      png[24] = 8; // bit depth = 8
      png[25] = 6; // color type = 6 (RGBA)

      // Raw RGBA buffer: all transparent except center pixel
      final rgba = ByteData(w * h * 4);
      final centerOffset = ((h ~/ 2) * w + (w ~/ 2)) * 4;
      rgba.setUint8(centerOffset + 3, 220);

      final result = ExportService.verifyPng(png, rgba);
      expect(result.isValid, isTrue);
      expect(result.isRgba32, isTrue);
      expect(result.isExactSize, isTrue);
      expect(result.isAspect43, isTrue);
      expect(result.transparentCorners, isTrue);
    });
  });

  group('Utils & EditorState', () {
    test('duration formatting and parsing', () {
      expect(formatDuration(const Duration(minutes: 1, seconds: 12)), '1:12');
      expect(formatDuration(const Duration(minutes: 3, seconds: 5)), '3:05');
      expect(parseDuration('1:12'), const Duration(minutes: 1, seconds: 12));
      expect(parseDuration('invalid'), isNull);
    });

    test('auto-contrast switches ink for bright pastels vs deep neon', () {
      final neon = inkFor(const Color(0xFF8B5CF6), const Color(0xFF06B6D4));
      final pastel = inkFor(const Color(0xFFFDE68A), const Color(0xFFFBCFE8));
      expect(neon.isDarkInk, isFalse);
      expect(pastel.isDarkInk, isTrue);
    });

    test('EditorState updates seed, presets, droplets and playback', () {
      final state = EditorState();
      addTearDown(state.dispose);

      final initialSeed = state.seed;
      state.randomizeShape();
      expect(state.seed, isNot(initialSeed));

      state.applyPreset(1);
      expect(state.presetIndex, 1);
      expect(state.colorA, JellyPresets.all[1].colorA);

      state.setDroplets(99);
      expect(state.droplets, 4);
      state.setDroplets(-5);
      expect(state.droplets, 0);

      state.setShowHeader(false);
      expect(state.showHeader, isFalse);
    });
  });
}
