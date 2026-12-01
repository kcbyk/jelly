import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/utils.dart';
import '../features/editor/editor_state.dart';

/// Pixel-sharp music player UI laid out at a fixed logical size
/// ([CanvasSpec.overlayWidth] x [CanvasSpec.overlayHeight]) so it scales
/// identically in the editor and in the 1600x1200 export.
class MusicPlayerOverlay extends StatelessWidget {
  const MusicPlayerOverlay({
    super.key,
    required this.title,
    required this.artist,
    required this.art,
    required this.elapsed,
    required this.total,
    required this.progress,
    required this.isPlaying,
    required this.isLiked,
    required this.showHeader,
    required this.colorA,
    required this.colorB,
    this.titleColor,
    this.artistColor,
    this.heartColor,
    this.showLyrics = false,
    this.activeLyric = '',
    this.nextLyric = '',
    this.lyricFont = LyricFontStyle.modern,
    this.onTogglePlay,
    this.onToggleLike,
    this.onPrev,
    this.onNext,
    this.onSeek,
  });

  final String title;
  final String artist;
  final ImageProvider? art;
  final Duration elapsed;
  final Duration total;
  final double progress;
  final bool isPlaying;
  final bool isLiked;
  final bool showHeader;
  final Color colorA;
  final Color colorB;
  final Color? titleColor;
  final Color? artistColor;
  final Color? heartColor;
  final bool showLyrics;
  final String activeLyric;
  final String nextLyric;
  final LyricFontStyle lyricFont;
  final VoidCallback? onTogglePlay;
  final VoidCallback? onToggleLike;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final ValueChanged<double>? onSeek;

  @override
  Widget build(BuildContext context) {
    final ink = inkFor(colorA, colorB);
    TextStyle style(double size, FontWeight w, Color c, {double spacing = 0}) => TextStyle(
          fontSize: size,
          fontWeight: w,
          color: c,
          letterSpacing: spacing,
          height: 1.15,
          shadows: ink.shadows,
        );

    return SizedBox(
      width: CanvasSpec.overlayWidth,
      height: CanvasSpec.overlayHeight,
      child: DefaultTextStyle(
        style: style(10, FontWeight.w500, ink.primary),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: showHeader
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: SizedBox(
                        height: 12,
                        child: Row(
                          children: [
                            Icon(Icons.notifications_rounded, size: 10, color: ink.secondary, shadows: ink.shadows),
                            const SizedBox(width: 4),
                            Text(AppStrings.headerTitle,
                                style: style(8.5, FontWeight.w600, ink.secondary, spacing: 0.1)),
                            const Spacer(),
                            Text(AppStrings.headerTime, style: style(8, FontWeight.w500, ink.secondary)),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            Row(
              children: [
                _AlbumArt(provider: art, colorA: colorA, colorB: colorB),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title.isEmpty ? ' ' : title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style(13.5, FontWeight.w800, titleColor ?? ink.primary, spacing: -0.1),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        artist.isEmpty ? ' ' : artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style(10.5, FontWeight.w500, artistColor ?? ink.secondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onToggleLike,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                      child: Icon(
                        isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        key: ValueKey(isLiked),
                        size: 18,
                        color: heartColor ?? ink.primary,
                        shadows: ink.shadows,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (showLyrics && activeLyric.isNotEmpty) ...[
              const SizedBox(height: 5),
              _InstagramLyricsStrip(
                currentLine: activeLyric,
                nextLine: nextLyric,
                font: lyricFont,
                color: titleColor ?? ink.primary,
                secondaryColor: artistColor ?? ink.secondary,
                shadows: ink.shadows,
              ),
              const SizedBox(height: 3),
            ] else
              const SizedBox(height: 9),
            _ProgressBar(progress: progress, ink: ink, onSeek: onSeek),
            const SizedBox(height: 1),
            Row(
              children: [
                Text(formatDuration(elapsed), style: style(8.5, FontWeight.w600, ink.secondary)),
                const Spacer(),
                Text(formatDuration(total), style: style(8.5, FontWeight.w600, ink.secondary)),
              ],
            ),
            const SizedBox(height: 1),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _CtrlIcon(icon: Icons.skip_previous_rounded, size: 22, ink: ink, onTap: onPrev),
                const SizedBox(width: 20),
                _CtrlIcon(
                  icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 30,
                  ink: ink,
                  onTap: onTogglePlay,
                ),
                const SizedBox(width: 20),
                _CtrlIcon(icon: Icons.skip_next_rounded, size: 22, ink: ink, onTap: onNext),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InstagramLyricsStrip extends StatelessWidget {
  const _InstagramLyricsStrip({
    required this.currentLine,
    required this.nextLine,
    required this.font,
    required this.color,
    required this.secondaryColor,
    required this.shadows,
  });

  final String currentLine;
  final String nextLine;
  final LyricFontStyle font;
  final Color color;
  final Color secondaryColor;
  final List<Shadow> shadows;

  TextStyle _lyricStyle(bool primary) {
    final c = primary ? color : secondaryColor.withValues(alpha: 0.55);
    return switch (font) {
      LyricFontStyle.modern => TextStyle(
          fontSize: primary ? 10.5 : 8.5,
          fontWeight: primary ? FontWeight.w800 : FontWeight.w500,
          color: c,
          height: 1.15,
          letterSpacing: -0.1,
          shadows: shadows,
        ),
      LyricFontStyle.classic => TextStyle(
          fontFamily: 'serif',
          fontSize: primary ? 11.0 : 8.5,
          fontWeight: primary ? FontWeight.w700 : FontWeight.w400,
          fontStyle: FontStyle.italic,
          color: c,
          height: 1.15,
          shadows: shadows,
        ),
      LyricFontStyle.typewriter => TextStyle(
          fontFamily: 'monospace',
          fontSize: primary ? 9.5 : 8.0,
          fontWeight: primary ? FontWeight.w700 : FontWeight.w400,
          color: c,
          height: 1.15,
          letterSpacing: 0.2,
          shadows: shadows,
        ),
      LyricFontStyle.neon => TextStyle(
          fontSize: primary ? 10.8 : 8.5,
          fontWeight: primary ? FontWeight.w700 : FontWeight.w500,
          fontStyle: FontStyle.italic,
          color: c,
          height: 1.15,
          shadows: primary
              ? [
                  Shadow(color: color.withValues(alpha: 0.85), blurRadius: 10),
                  ...shadows,
                ]
              : shadows,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 25,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 360),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.35),
              end: Offset.zero,
            ).animate(anim),
            child: child,
          ),
        ),
        child: Column(
          key: ValueKey('$currentLine|${font.name}'),
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              currentLine,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _lyricStyle(true),
            ),
            if (nextLine.isNotEmpty)
              Text(
                nextLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _lyricStyle(false),
              ),
          ],
        ),
      ),
    );
  }
}

class _CtrlIcon extends StatelessWidget {
  const _CtrlIcon({required this.icon, required this.size, required this.ink, this.onTap});
  final IconData icon;
  final double size;
  final InkStyle ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Icon(icon, size: size, color: ink.primary, shadows: ink.shadows),
    );
  }
}

class _AlbumArt extends StatelessWidget {
  const _AlbumArt({required this.provider, required this.colorA, required this.colorB});
  final ImageProvider? provider;
  final Color colorA;
  final Color colorB;

  static const double size = 56;
  static const double radius = 14;

  @override
  Widget build(BuildContext context) {
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(colorA, Colors.white, 0.25)!,
            Color.lerp(colorB, Colors.black, 0.15)!,
          ],
        ),
      ),
      child: const Center(child: Icon(Icons.music_note_rounded, color: Colors.white, size: 24)),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (provider == null)
              placeholder
            else
              Image(
                image: provider!,
                fit: BoxFit.cover,
                // Mipmapped trilinear filtering avoids aliasing when downscaling
                // 600x600 artwork to 56x56 logical pixels.
                filterQuality: FilterQuality.medium,
                isAntiAlias: true,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => placeholder,
              ),
            // Clean crisp 1px glass edge without washing out the cover art.
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: const Color(0x40FFFFFF), width: 1.0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.progress, required this.ink, this.onSeek});
  final double progress;
  final InkStyle ink;
  final ValueChanged<double>? onSeek;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        void seek(Offset local) => onSeek?.call((local.dx / w).clamp(0.0, 1.0));
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => seek(d.localPosition),
          onHorizontalDragUpdate: (d) => seek(d.localPosition),
          child: SizedBox(
            height: 14,
            child: CustomPaint(
              painter: _ProgressPainter(progress: progress, ink: ink),
              size: Size(w, 14),
            ),
          ),
        );
      },
    );
  }
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter({required this.progress, required this.ink});
  final double progress;
  final InkStyle ink;

  @override
  void paint(Canvas canvas, Size size) {
    const trackH = 3.2;
    const knobR = 4.6;
    final cy = size.height / 2;
    final left = knobR;
    final right = size.width - knobR;
    final x = left + (right - left) * progress;

    final track = RRect.fromLTRBR(left, cy - trackH / 2, right, cy + trackH / 2, const Radius.circular(2));
    canvas.drawRRect(track, Paint()..color = ink.track);

    final fill = RRect.fromLTRBR(left, cy - trackH / 2, x, cy + trackH / 2, const Radius.circular(2));
    canvas.drawRRect(fill, Paint()..color = ink.primary);

    // White glowing knob.
    canvas.drawCircle(
      Offset(x, cy),
      knobR + 2.4,
      Paint()
        ..color = const Color(0x8CFFFFFF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawCircle(Offset(x, cy), knobR, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ProgressPainter old) =>
      old.progress != progress || old.ink.primary != ink.primary;
}
