import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../features/editor/editor_state.dart';
import '../shaders/jelly_blob.dart';
import 'music_player_overlay.dart';

/// Pure 4:3 transparent jelly sticker stage.
///
/// The background (Siyah / Şeffaf Dama / Gradient) lives behind the whole
/// studio shell so this [RepaintBoundary] always captures a genuine 1600x1200
/// 32-bit RGBA PNG with zero background artifacts.
class JellyStage extends StatelessWidget {
  const JellyStage({super.key, this.boundaryKey, this.animate = true});

  final GlobalKey? boundaryKey;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<EditorState>();
    final program = context.read<ui.FragmentProgram>();
    final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);

    return AspectRatio(
      aspectRatio: CanvasSpec.aspectRatio,
      child: LayoutBuilder(
        builder: (context, c) {
          final displayScale = c.maxWidth / CanvasSpec.logicalWidth;
          final pixelScale = s.isExporting ? CanvasSpec.exportPixelRatio : displayScale * dpr;
          return FittedBox(
            fit: BoxFit.contain,
            child: RepaintBoundary(
              key: boundaryKey,
              child: SizedBox(
                width: CanvasSpec.logicalWidth,
                height: CanvasSpec.logicalHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RepaintBoundary(
                      child: JellyBlob(
                        program: program,
                        colorA: s.colorA,
                        colorB: s.colorB,
                        seed: s.seed,
                        gloss: s.gloss,
                        translucency: s.translucency,
                        droplets: s.droplets.toDouble(),
                        widthScale: s.shapeWidth,
                        heightScale: s.shapeHeight,
                        organic: s.organic,
                        roundness: s.roundness,
                        depth: s.depth,
                        splashMode: s.splashMode ? 1.0 : 0.0,
                        dropSize: s.dropSize,
                        dropWidth: s.dropWidth,
                        dropHeight: s.dropHeight,
                        dropSpread: s.dropSpread,
                        dropFluid: s.dropFluid,
                        pixelScale: pixelScale,
                        animate: animate,
                      ),
                    ),
                    // Isolated RepaintBoundary so text/icons never re-rasterize on shader ticks (120fps)
                    RepaintBoundary(
                      child: Center(
                        child: MusicPlayerOverlay(
                          title: s.title,
                          artist: s.artist,
                          art: s.art.provider,
                          elapsed: s.elapsed,
                          total: s.total,
                          progress: s.progress,
                          isPlaying: s.isPlaying,
                          isLiked: s.isLiked,
                          showHeader: s.showHeader,
                          colorA: s.colorA,
                          colorB: s.colorB,
                          titleColor: s.titleColor,
                          artistColor: s.artistColor,
                          heartColor: s.heartColor,
                          showLyrics: s.showLyrics,
                          activeLyric: s.activeLyricText,
                          nextLyric: s.nextLyricText,
                          lyricFont: s.lyricFont,
                          onTogglePlay: s.togglePlay,
                          onToggleLike: s.toggleLike,
                          onPrev: () => s.skip(-10),
                          onNext: () => s.skip(10),
                          onSeek: s.seekFraction,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
