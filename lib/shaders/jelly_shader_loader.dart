import 'dart:ui' as ui;

/// Loads and caches the compiled `shaders/jelly_blob.frag` program.
abstract final class JellyShaderLoader {
  static const String assetKey = 'shaders/jelly_blob.frag';
  static Future<ui.FragmentProgram>? _future;

  static Future<ui.FragmentProgram> load() =>
      _future ??= ui.FragmentProgram.fromAsset(assetKey);
}

/// Uniform layout of `jelly_blob.frag` (float slot indices, declaration order).
abstract final class JellyUniform {
  static const int sizeW = 0;
  static const int sizeH = 1;
  static const int time = 2;
  static const int seedPrev = 3;
  static const int seed = 4;
  static const int morph = 5;
  static const int colorA = 6; // 6..9
  static const int colorB = 10; // 10..13
  static const int gloss = 14;
  static const int translucency = 15;
  static const int droplets = 16;
  static const int pixelScale = 17;
  static const int width = 18;
  static const int height = 19;
  static const int organic = 20;
  static const int roundness = 21;
  static const int depth = 22;
  static const int splashMode = 23;
  static const int dropSize = 24;
  static const int dropWidth = 25;
  static const int dropHeight = 26;
  static const int dropSpread = 27;
  static const int dropFluid = 28;
}
