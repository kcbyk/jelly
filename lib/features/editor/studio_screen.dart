import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../services/export_service.dart';
import '../../services/lyrics_service.dart';
import '../../services/sticker_actions_service.dart';
import '../../services/video_export_service.dart';
import '../../widgets/checkerboard.dart';
import '../../widgets/glass_widgets.dart';
import '../../widgets/jelly_stage.dart';
import 'editor_state.dart';
import 'song_search_overlay.dart';
import 'studio_modals.dart';
import 'tabs/colors_tab.dart';

/// Main Jelly Player Studio screen matching the monochrome OLED reference UI,
/// powered by the real-time GLSL 3D jelly shader and 1600x1200 RGBA PNG export.
class StudioScreen extends StatefulWidget {
  const StudioScreen({super.key});

  @override
  State<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends State<StudioScreen> {
  final GlobalKey _boundaryKey = GlobalKey(debugLabel: 'studio-export-boundary');
  final _actions = const StickerActionsService();
  final _videoExport = const VideoExportService();

  late final EditorState _editor = context.read<EditorState>();
  late final TextEditingController _songCtrl = TextEditingController(text: _editor.title);
  late final TextEditingController _artistCtrl = TextEditingController(text: _editor.artist);
  final FocusNode _songFocus = FocusNode();
  final FocusNode _artistFocus = FocusNode();

  Timer? _inputHistoryTimer;
  bool _exportBusy = false;
  double? _videoProgress;

  // 3D gesture tracking
  double _startRotX = 0;
  double _startRotY = 0;
  double _startZoom = 1;
  Offset _startFocal = Offset.zero;

  @override
  void initState() {
    super.initState();
    _editor.addListener(_syncInputs);
  }

  void _syncInputs() {
    if (!mounted) return;
    if (!_songFocus.hasFocus && _songCtrl.text != _editor.title) {
      _songCtrl.text = _editor.title;
    }
    if (!_artistFocus.hasFocus && _artistCtrl.text != _editor.artist) {
      _artistCtrl.text = _editor.artist;
    }
  }

  void _scheduleInputHistory() {
    _inputHistoryTimer?.cancel();
    _inputHistoryTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _editor.pushHistory();
    });
  }

  Future<void> _exportAndRun(
    Future<ActionOutcome> Function(ExportedSticker sticker) fn, {
    bool ultraHd = false,
  }) async {
    if (_exportBusy) return;
    setState(() => _exportBusy = true);
    try {
      final art = _editor.art.provider;
      if (art != null) {
        try {
          await precacheImage(art, context);
        } catch (_) {}
      }
      final sticker = await _editor.exportSticker(_boundaryKey, ultraHd: ultraHd);
      if (!mounted) return;
      final outcome = await fn(sticker);
      if (mounted) showJellyToast(context, outcome.message, success: outcome.success);
    } on ExportException catch (e) {
      if (mounted) showJellyToast(context, e.message, success: false);
    } catch (e) {
      if (mounted) showJellyToast(context, 'İşlem hatası: $e', success: false);
    } finally {
      if (mounted) setState(() => _exportBusy = false);
    }
  }

  Future<void> _exportVideoAndRun({
    required bool saveToGallery,
    Future<ActionOutcome> Function(ExportedVideo video)? afterExport,
  }) async {
    if (_exportBusy) return;
    _editor.closeTool();
    setState(() {
      _exportBusy = true;
      _videoProgress = 0.0;
    });
    try {
      final art = _editor.art.provider;
      if (art != null) {
        try {
          await precacheImage(art, context);
        } catch (_) {}
      }
      final video = await _videoExport.exportFullHdMp4(
        boundaryKey: _boundaryKey,
        editor: _editor,
        saveToGallery: saveToGallery,
        onProgress: (p) {
          if (mounted) setState(() => _videoProgress = p);
        },
      );
      if (!mounted) return;
      if (afterExport != null) {
        final outcome = await afterExport(video);
        if (mounted) showJellyToast(context, outcome.message, success: outcome.success);
      } else {
        showJellyToast(
          context,
          'Full HD MP4 kaydedildi ✓ (${video.galleryPath ?? 'Movies/JellyDrop'})',
        );
      }
    } on VideoExportException catch (e) {
      if (mounted) showJellyToast(context, e.message, success: false);
    } catch (e) {
      if (mounted) showJellyToast(context, 'Video hatası: $e', success: false);
    } finally {
      if (mounted) {
        setState(() {
          _exportBusy = false;
          _videoProgress = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _inputHistoryTimer?.cancel();
    _editor.removeListener(_syncInputs);
    _songCtrl.dispose();
    _artistCtrl.dispose();
    _songFocus.dispose();
    _artistFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<EditorState>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-screen dynamic background layer (Siyah / Şeffaf Dama / Gradient)
          _StudioBackground(mode: s.bgMode),

          // Centered mobile studio shell (max 460px)
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    children: [
                      // 1. Top Bar
                      _TopBar(
                        canUndo: s.canUndo,
                        canRedo: s.canRedo,
                        busy: _exportBusy,
                        onCloseOrReset: () {
                          FocusScope.of(context).unfocus();
                          s.resetAll();
                          showJellyToast(context, 'Her şey sıfırlandı ✓ (Geri al ile dönebilirsin)');
                        },
                        onUndo: () {
                          if (s.undo()) showJellyToast(context, 'Geri alındı');
                        },
                        onRedo: () {
                          if (s.redo()) showJellyToast(context, 'İleri alındı');
                        },
                        onDownload: () => showDownloadFormatModal(
                          context,
                          onDownloadMp4: () => _exportVideoAndRun(saveToGallery: true),
                          onDownloadPng: () => _exportAndRun(
                            (st) => _actions.saveToGallery(st.pngBytes, slug: s.title),
                            ultraHd: true,
                          ),
                          onDownloadSvg: () async {
                            final ink = inkFor(s.colorA, s.colorB);
                            final svg = ExportService.buildVectorSvg(
                              title: s.title,
                              artist: s.artist,
                              elapsedText: formatDuration(s.elapsed),
                              totalText: formatDuration(s.total),
                              progress: s.progress,
                              colorA: s.colorA,
                              colorB: s.colorB,
                              titleColor: s.titleColor ?? ink.primary,
                              artistColor: s.artistColor ?? ink.secondary,
                              heartColor: s.heartColor ?? ink.primary,
                              isLiked: s.isLiked,
                              gloss: s.gloss,
                              translucency: s.translucency,
                              shapeWidth: s.shapeWidth,
                              shapeHeight: s.shapeHeight,
                              roundness: s.roundness,
                              splashMode: s.splashMode,
                              droplets: s.droplets,
                              dropSize: s.dropSize,
                              dropWidth: s.dropWidth,
                              dropHeight: s.dropHeight,
                            );
                            final outcome = await _actions.saveSvg(svg, slug: s.title);
                            if (context.mounted) {
                              showJellyToast(context, outcome.message, success: outcome.success);
                            }
                          },
                          onCopySticker: () => _exportAndRun((st) => _actions.copyToClipboard(st.pngBytes)),
                        ),
                        // Direct Instagram Story / WhatsApp (Video MP4 or PNG Sticker) / OS Share Sheet
                        onShare: () => showShareModal(
                          context,
                          songLabel: '${s.title} - ${s.artist}',
                          onInstagramVideo: () => _exportVideoAndRun(
                            saveToGallery: false,
                            afterExport: (v) => _actions.shareVideoToInstagram(
                              v.filePath,
                              title: s.title,
                              artist: s.artist,
                            ),
                          ),
                          onInstagramStory: () => _exportAndRun(
                            (st) => _actions.shareToInstagramStory(
                              st.pngBytes,
                              title: s.title,
                              artist: s.artist,
                            ),
                            ultraHd: true,
                          ),
                          onWhatsAppVideo: () => _exportVideoAndRun(
                            saveToGallery: false,
                            afterExport: (v) => _actions.shareVideoToWhatsApp(
                              v.filePath,
                              title: s.title,
                              artist: s.artist,
                            ),
                          ),
                          onWhatsApp: () => _exportAndRun(
                            (st) => _actions.shareToWhatsApp(
                              st.pngBytes,
                              title: s.title,
                              artist: s.artist,
                            ),
                            ultraHd: true,
                          ),
                          onSystemShare: () => _exportAndRun(
                            (st) => _actions.share(
                              st.pngBytes,
                              slug: s.title,
                              text: '${s.title} — ${s.artist}',
                            ),
                            ultraHd: true,
                          ),
                          onCopySticker: () => _exportAndRun(
                            (st) => _actions.copyToClipboard(st.pngBytes),
                          ),
                        ),
                      ),

                      // 2. Center Interactive 3D Jelly Stage
                      Expanded(
                        child: Listener(
                          onPointerSignal: (event) {
                            if (event is PointerScrollEvent) {
                              final delta = -event.scrollDelta.dy.sign * 0.06;
                              s.setZoom(s.zoom + delta);
                            }
                          },
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onScaleStart: (d) {
                              _startRotX = s.rotX;
                              _startRotY = s.rotY;
                              _startZoom = s.zoom;
                              _startFocal = d.focalPoint;
                            },
                            onScaleUpdate: (d) {
                              if (d.pointerCount >= 2 || (d.scale - 1.0).abs() > 0.01) {
                                s.setZoom(_startZoom * d.scale);
                              } else {
                                final delta = d.focalPoint - _startFocal;
                                s.setRotation(
                                  _startRotX - delta.dy * 0.22,
                                  _startRotY + delta.dx * 0.22,
                                );
                              }
                            },
                            child: Center(
                              child: Transform(
                                alignment: Alignment.center,
                                transform: Matrix4.identity()
                                  ..setEntry(3, 2, 0.0012)
                                  ..rotateX(s.rotX * math.pi / 180)
                                  ..rotateY(s.rotY * math.pi / 180)
                                  ..scaleByDouble(s.zoom, s.zoom, 1.0, 1.0),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxHeight: 280, maxWidth: 360),
                                  child: JellyStage(boundaryKey: _boundaryKey),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      // 3. Bottom Studio Controls
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Hint bar
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Row(
                              children: [
                                const Text(
                                  'Sürükle: döndür • Kıstır: yakınlaştır',
                                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                ),
                                const Spacer(),
                                InkWell(
                                  onTap: () {
                                    s.resetTransform();
                                    showJellyToast(context, 'Görünüm %100 olarak sıfırlandı');
                                  },
                                  borderRadius: BorderRadius.circular(6),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    child: Text(
                                      '%${(s.zoom * 100).round()}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Song & Artist pill inputs
                          Row(
                            children: [
                              Expanded(
                                child: _LabeledPillInput(
                                  label: 'ŞARKI ADI',
                                  controller: _songCtrl,
                                  focusNode: _songFocus,
                                  onChanged: (v) {
                                    s.setTitle(v);
                                    _scheduleInputHistory();
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _LabeledPillInput(
                                  label: 'SANATÇI',
                                  controller: _artistCtrl,
                                  focusNode: _artistFocus,
                                  onChanged: (v) {
                                    s.setArtist(v);
                                    _scheduleInputHistory();
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // 6-Button Circular Tool Dock
                          _ToolDock(
                            activeTool: s.activeTool,
                            onSelectTool: (tool) {
                              FocusScope.of(context).unfocus();
                              s.toggleTool(tool);
                            },
                            onOpenSongSearch: () {
                              FocusScope.of(context).unfocus();
                              s.closeTool();
                              showSongSearchOverlay(context);
                            },
                          ),
                          const SizedBox(height: 8),

                          // Saved designs footer button
                          InkWell(
                            onTap: () => showSavedDesignsModal(context),
                            borderRadius: BorderRadius.circular(999),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              child: Text(
                                '${s.savedDesigns.length} kayıtlı tasarım',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 4. Floating Popover Drawer (inside the FULL-SCREEN Stack so every button,
          //    swatch, chip, slider and × close button is 100% hit-testable!)
          if (s.activeTool != null)
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
                    child: _FloatingToolDrawer(
                      tool: s.activeTool!,
                      state: s,
                      onClose: s.closeTool,
                    ),
                  ),
                ),
              ),
            ),

          // 5. Live Full HD MP4 Export Progress Banner
          if (_videoProgress != null)
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  margin: const EdgeInsets.only(top: 66),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xF5141416),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: AppColors.borderStrong),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Full HD MP4 hazırlanıyor… %${(_videoProgress! * 100).round()}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StudioBackground extends StatelessWidget {
  const _StudioBackground({required this.mode});
  final StudioBgMode mode;

  @override
  Widget build(BuildContext context) {
    return switch (mode) {
      StudioBgMode.black => const ColoredBox(color: Color(0xFF000000)),
      StudioBgMode.checker => const Checkerboard(cell: 12, radius: 0),
      StudioBgMode.gradient => const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.32),
              radius: 0.9,
              colors: [Color(0xFF27272A), Color(0xFF111114), Color(0xFF000000)],
              stops: [0.0, 0.48, 1.0],
            ),
          ),
        ),
    };
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.canUndo,
    required this.canRedo,
    required this.busy,
    required this.onCloseOrReset,
    required this.onUndo,
    required this.onRedo,
    required this.onDownload,
    required this.onShare,
  });

  final bool canUndo;
  final bool canRedo;
  final bool busy;
  final VoidCallback onCloseOrReset;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onDownload;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _CircleIconBtn(icon: Icons.close_rounded, tooltip: 'Sıfırla / Kapat', onTap: onCloseOrReset),
        const Spacer(),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: const Color(0xD918181B),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _HistoryBtn(icon: Icons.undo_rounded, enabled: canUndo, onTap: onUndo),
              const SizedBox(width: 2),
              _HistoryBtn(icon: Icons.redo_rounded, enabled: canRedo, onTap: onRedo),
            ],
          ),
        ),
        const Spacer(),
        _CircleIconBtn(
          icon: Icons.download_rounded,
          tooltip: 'PNG İndir',
          busy: busy,
          onTap: onDownload,
        ),
        const SizedBox(width: 8),
        _CircleIconBtn(icon: Icons.share_rounded, tooltip: 'Paylaş & Kopyala', onTap: onShare),
      ],
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xD918181B),
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.border),
          ),
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Icon(icon, size: 19, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

class _HistoryBtn extends StatelessWidget {
  const _HistoryBtn({required this.icon, required this.enabled, required this.onTap});
  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.34,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          width: 44,
          height: 36,
          child: Icon(icon, size: 19, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

class _LabeledPillInput extends StatelessWidget {
  const _LabeledPillInput({
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 5),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        SizedBox(
          height: 44,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary),
            decoration: const InputDecoration(),
          ),
        ),
      ],
    );
  }
}

class _ToolDock extends StatelessWidget {
  const _ToolDock({
    required this.activeTool,
    required this.onSelectTool,
    required this.onOpenSongSearch,
  });

  final StudioTool? activeTool;
  final ValueChanged<StudioTool> onSelectTool;
  final VoidCallback onOpenSongSearch;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xF00E0E10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          _DockCircleBtn(
            icon: Icons.palette_outlined,
            label: 'Renk',
            selected: activeTool == StudioTool.color,
            onTap: () => onSelectTool(StudioTool.color),
          ),
          const SizedBox(width: 4),
          _DockCircleBtn(
            icon: Icons.music_note_rounded,
            label: 'Şarkı',
            selected: false,
            onTap: onOpenSongSearch,
          ),
          const SizedBox(width: 4),
          _DockCircleBtn(
            customTextIcon: 'Aa',
            label: 'Sözler',
            selected: activeTool == StudioTool.lyrics,
            onTap: () => onSelectTool(StudioTool.lyrics),
          ),
          const SizedBox(width: 4),
          _DockCircleBtn(
            icon: Icons.auto_awesome_outlined,
            label: 'Parlaklık',
            selected: activeTool == StudioTool.gloss,
            onTap: () => onSelectTool(StudioTool.gloss),
          ),
          const SizedBox(width: 4),
          _DockCircleBtn(
            icon: Icons.water_drop_outlined,
            label: 'Damla',
            selected: activeTool == StudioTool.drops,
            onTap: () => onSelectTool(StudioTool.drops),
          ),
          const SizedBox(width: 4),
          _DockCircleBtn(
            icon: Icons.interests_outlined,
            label: 'Şekil',
            selected: activeTool == StudioTool.shape,
            onTap: () => onSelectTool(StudioTool.shape),
          ),
          const SizedBox(width: 4),
          _DockCircleBtn(
            icon: Icons.image_outlined,
            label: 'Arka Plan',
            selected: activeTool == StudioTool.bg,
            onTap: () => onSelectTool(StudioTool.bg),
          ),
        ],
      ),
    );
  }
}

class _DockCircleBtn extends StatelessWidget {
  const _DockCircleBtn({
    this.icon,
    this.customTextIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData? icon;
  final String? customTextIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AspectRatio(
        aspectRatio: 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? const Color(0x29FFFFFF) : const Color(0x0FFFFFFF),
                border: Border.all(
                  color: selected ? const Color(0x5CFFFFFF) : Colors.transparent,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (customTextIcon != null)
                    Text(
                      customTextIcon!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                        color: selected ? Colors.white : const Color(0xE0FFFFFF),
                      ),
                    )
                  else
                    Icon(icon, size: 17, color: selected ? Colors.white : const Color(0xE0FFFFFF)),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingToolDrawer extends StatelessWidget {
  const _FloatingToolDrawer({
    required this.tool,
    required this.state,
    required this.onClose,
  });

  final StudioTool tool;
  final EditorState state;
  final VoidCallback onClose;

  String get _title => switch (tool) {
        StudioTool.color => 'Renk',
        StudioTool.lyrics => 'Sözler (Aa)',
        StudioTool.gloss => 'Parlaklık',
        StudioTool.drops => 'Damla',
        StudioTool.shape => 'Şekil',
        StudioTool.bg => 'Arka Plan',
      };

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(
          color: const Color(0xF7141416),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: const Color(0x17FFFFFF)),
          boxShadow: const [
            BoxShadow(color: Color(0xC7000000), blurRadius: 40, offset: Offset(0, -8)),
            BoxShadow(color: Color(0xB8000000), blurRadius: 32, offset: Offset(0, 12)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(_title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Spacer(),
                InkWell(
                  onTap: onClose,
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(color: Color(0x0FFFFFFF), shape: BoxShape.circle),
                    child: const Icon(Icons.close_rounded, size: 18, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildContent(context),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return switch (tool) {
      StudioTool.color => ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (var i = 0; i < JellyPresets.all.length; i++)
                      GestureDetector(
                        onTap: () => state.applyPreset(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [JellyPresets.all[i].colorA, JellyPresets.all[i].colorB],
                            ),
                            border: Border.all(
                              color: state.presetIndex == i ? Colors.white : const Color(0x29FFFFFF),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Text('Jöle rengi', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    const Spacer(),
                    _ColorChip(
                      label: 'A',
                      color: state.colorA,
                      onTap: () async {
                        final c = await pickJellyColor(context, state.colorA, 'Renk A');
                        if (c != null) {
                          state.setColorA(c);
                          state.pushHistory();
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    _ColorChip(
                      label: 'B',
                      color: state.colorB,
                      onTap: () async {
                        final c = await pickJellyColor(context, state.colorB, 'Renk B');
                        if (c != null) {
                          state.setColorB(c);
                          state.pushHistory();
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _ElementColorRow(
                  label: 'Şarkı Adı',
                  selected: state.titleColor,
                  swatches: const [
                    Color(0xFFFFFFFF),
                    Color(0xFF111114),
                    Color(0xFFF472B6),
                    Color(0xFF38BDF8),
                    Color(0xFFFACC15),
                  ],
                  onSelect: state.setTitleColor,
                  onPickCustom: () async {
                    final c = await pickJellyColor(context, state.titleColor ?? Colors.white, 'Şarkı Adı Rengi');
                    if (c != null) state.setTitleColor(c);
                  },
                ),
                const SizedBox(height: 10),
                _ElementColorRow(
                  label: 'Sanatçı',
                  selected: state.artistColor,
                  swatches: const [
                    Color(0xD9FFFFFF),
                    Color(0xFFA1A1AA),
                    Color(0xFF18181B),
                    Color(0xFFF9A8D4),
                    Color(0xFF7DD3FC),
                  ],
                  onSelect: state.setArtistColor,
                  onPickCustom: () async {
                    final c = await pickJellyColor(context, state.artistColor ?? Colors.white70, 'Sanatçı Rengi');
                    if (c != null) state.setArtistColor(c);
                  },
                ),
                const SizedBox(height: 10),
                _ElementColorRow(
                  label: 'Kalp',
                  selected: state.heartColor,
                  swatches: const [
                    Color(0xFFFF2D55),
                    Color(0xFFF472B6),
                    Color(0xFFFFFFFF),
                    Color(0xFFA78BFA),
                    Color(0xFFFACC15),
                  ],
                  onSelect: state.setHeartColor,
                  onPickCustom: () async {
                    final c = await pickJellyColor(context, state.heartColor ?? const Color(0xFFFF2D55), 'Kalp Rengi');
                    if (c != null) state.setHeartColor(c);
                  },
                ),
                const SizedBox(height: 12),
                _MonochromeSliderRow(
                  label: 'Saydamlık',
                  valueText: '%${(state.translucency * 100).round()}',
                  value: state.translucency,
                  onChanged: state.setTranslucency,
                  onChangeEnd: (_) => state.pushHistory(),
                ),
              ],
            ),
          ),
        ),
      StudioTool.lyrics => _LyricsDrawerBody(state: state),
      StudioTool.gloss => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _MonochromeSliderRow(
              label: 'Yüzey Parıltısı',
              valueText: '%${(state.gloss * 100).round()}',
              value: state.gloss,
              onChanged: state.setGloss,
              onChangeEnd: (_) => state.pushHistory(),
            ),
            const SizedBox(height: 10),
            _MonochromeSliderRow(
              label: 'Şeffaflık',
              valueText: '%${(state.translucency * 100).round()}',
              value: state.translucency,
              onChanged: state.setTranslucency,
              onChangeEnd: (_) => state.pushHistory(),
            ),
          ],
        ),
      StudioTool.drops => ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 330),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Quick droplet style presets
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _ShapePresetChip(
                        label: 'Baloncuk',
                        active: state.droplets > 0 && state.dropFluid < 0.15,
                        onTap: () => state.applyDropletPreset(
                          count: 4,
                          size: 1.00,
                          width: 1.00,
                          height: 1.00,
                          spread: 1.08,
                          fluid: 0.0,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Akışkan',
                        active: state.droplets > 0 && state.dropFluid > 0.75,
                        onTap: () => state.applyDropletPreset(
                          count: 5,
                          size: 1.08,
                          width: 1.18,
                          height: 0.88,
                          spread: 0.92,
                          fluid: 0.92,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'İnce Uzun',
                        onTap: () => state.applyDropletPreset(
                          count: 4,
                          size: 1.05,
                          width: 0.74,
                          height: 1.38,
                          spread: 1.05,
                          fluid: 0.50,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Büyük',
                        onTap: () => state.applyDropletPreset(
                          count: 3,
                          size: 1.38,
                          width: 1.06,
                          height: 1.00,
                          spread: 1.12,
                          fluid: 0.35,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Yok',
                        active: state.droplets == 0,
                        onTap: () => state.applyDropletPreset(
                          count: 0,
                          size: state.dropSize,
                          width: state.dropWidth,
                          height: state.dropHeight,
                          spread: state.dropSpread,
                          fluid: state.dropFluid,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _MonochromeSliderRow(
                  label: 'Damla Sayısı',
                  valueText: '${state.droplets}',
                  value: state.droplets / 6.0,
                  divisions: 6,
                  onChanged: (v) => state.setDroplets((v * 6).round()),
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: state.dropFluid < 0.35
                      ? 'Stil (Baloncuk)'
                      : (state.dropFluid > 0.65 ? 'Stil (Akışkan)' : 'Stil (Karma)'),
                  valueText: '%${(state.dropFluid * 100).round()}',
                  value: state.dropFluid,
                  onChanged: state.setDropFluid,
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: 'Damla Boyutu',
                  valueText: '%${(state.dropSize * 100).round()}',
                  value: (state.dropSize - 0.50) / (1.65 - 0.50),
                  onChanged: (v) => state.setDropSize(0.50 + v * (1.65 - 0.50)),
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: 'Damla Genişliği',
                  valueText: '%${(state.dropWidth * 100).round()}',
                  value: (state.dropWidth - 0.60) / (1.60 - 0.60),
                  onChanged: (v) => state.setDropWidth(0.60 + v * (1.60 - 0.60)),
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: 'Damla Uzunluğu',
                  valueText: '%${(state.dropHeight * 100).round()}',
                  value: (state.dropHeight - 0.60) / (1.60 - 0.60),
                  onChanged: (v) => state.setDropHeight(0.60 + v * (1.60 - 0.60)),
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: 'Uzaklık',
                  valueText: '%${(state.dropSpread * 100).round()}',
                  value: (state.dropSpread - 0.65) / (1.45 - 0.65),
                  onChanged: (v) => state.setDropSpread(0.65 + v * (1.45 - 0.65)),
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton(
                    onPressed: state.resetDroplets,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      minimumSize: const Size(0, 34),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    child: const Text('Damlaları Sıfırla', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      StudioTool.shape => ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // One-tap shape presets
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _ShapePresetChip(
                        label: 'Bulut',
                        onTap: () => state.applyShapePreset(
                          width: 1.00,
                          height: 1.00,
                          organic: 0.85,
                          roundness: 0.75,
                          depth: 0.70,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Yastık',
                        onTap: () => state.applyShapePreset(
                          width: 1.05,
                          height: 0.96,
                          organic: 0.30,
                          roundness: 0.82,
                          depth: 0.82,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Kart',
                        onTap: () => state.applyShapePreset(
                          width: 1.04,
                          height: 0.90,
                          organic: 0.00,
                          roundness: 0.35,
                          depth: 0.32,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Geniş',
                        onTap: () => state.applyShapePreset(
                          width: 1.18,
                          height: 0.86,
                          organic: 0.65,
                          roundness: 0.65,
                          depth: 0.60,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Kare',
                        onTap: () => state.applyShapePreset(
                          width: 0.84,
                          height: 1.16,
                          organic: 0.55,
                          roundness: 0.70,
                          depth: 0.75,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _ShapePresetChip(
                        label: 'Sıvı',
                        active: state.splashMode,
                        onTap: state.applyLiquidSplash,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _MonochromeSliderRow(
                  label: 'Genişlik',
                  valueText: '%${(state.shapeWidth * 100).round()}',
                  value: (state.shapeWidth - 0.70) / (1.22 - 0.70),
                  onChanged: (v) => state.setShapeWidth(0.70 + v * (1.22 - 0.70)),
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: 'Uzunluk',
                  valueText: '%${(state.shapeHeight * 100).round()}',
                  value: (state.shapeHeight - 0.72) / (1.25 - 0.72),
                  onChanged: (v) => state.setShapeHeight(0.72 + v * (1.25 - 0.72)),
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: 'Organiklik',
                  valueText: '%${(state.organic * 100).round()}',
                  value: state.organic,
                  onChanged: state.setOrganic,
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: 'Köşe Yumuşaklığı',
                  valueText: '%${(state.roundness * 100).round()}',
                  value: state.roundness,
                  onChanged: state.setRoundness,
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 6),
                _MonochromeSliderRow(
                  label: '3D Şişkinlik',
                  valueText: '%${(state.depth * 100).round()}',
                  value: state.depth,
                  onChanged: state.setDepth,
                  onChangeEnd: (_) => state.pushHistory(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text(
                      'Tohum #${state.seed.toInt()}',
                      style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                    const Spacer(),
                    OutlinedButton(
                      onPressed: state.resetShape,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        minimumSize: const Size(0, 34),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      child: const Text('Sıfırla', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: state.randomizeShape,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFE4E4E7),
                        foregroundColor: const Color(0xFF09090B),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        minimumSize: const Size(0, 34),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      icon: const Icon(Icons.casino_rounded, size: 16),
                      label: const Text('Zar At', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Bildirim Başlığı (Müzik Oynatıcısı)',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ),
                    Switch(value: state.showHeader, onChanged: state.setShowHeader),
                  ],
                ),
              ],
            ),
          ),
        ),
      StudioTool.bg => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _BgOptionCard(
                  label: 'Siyah',
                  active: state.bgMode == StudioBgMode.black,
                  onTap: () => state.setBgMode(StudioBgMode.black),
                ),
                const SizedBox(width: 10),
                _BgOptionCard(
                  label: 'Şeffaf Dama',
                  active: state.bgMode == StudioBgMode.checker,
                  onTap: () => state.setBgMode(StudioBgMode.checker),
                ),
                const SizedBox(width: 10),
                _BgOptionCard(
                  label: 'Gradient',
                  active: state.bgMode == StudioBgMode.gradient,
                  onTap: () => state.setBgMode(StudioBgMode.gradient),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Şeffaf Dama, saydam PNG görünümü için dama desenini gösterir.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.4),
            ),
          ],
        ),
    };
  }
}

class _MonochromeSliderRow extends StatelessWidget {
  const _MonochromeSliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.divisions,
  });

  final String label;
  final String valueText;
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final int? divisions;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(label, style: const TextStyle(fontSize: 14, color: Color(0xB8FFFFFF))),
            const Spacer(),
            Text(valueText, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 4),
        Slider(
          value: value.clamp(0.0, 1.0),
          divisions: divisions,
          onChanged: onChanged,
          onChangeEnd: onChangeEnd,
        ),
      ],
    );
  }
}

class _BgOptionCard extends StatelessWidget {
  const _BgOptionCard({required this.label, required this.active, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
          decoration: BoxDecoration(
            color: active ? const Color(0xFF141417) : const Color(0xFF101012),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: active ? const Color(0x52FFFFFF) : const Color(0x12FFFFFF),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _ShapePresetChip extends StatelessWidget {
  const _ShapePresetChip({required this.label, required this.onTap, this.active = false});
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF27272A) : const Color(0xFF101012),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? const Color(0x57FFFFFF) : const Color(0x14FFFFFF),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _LyricsDrawerBody extends StatefulWidget {
  const _LyricsDrawerBody({required this.state});
  final EditorState state;

  @override
  State<_LyricsDrawerBody> createState() => _LyricsDrawerBodyState();
}

class _LyricsDrawerBodyState extends State<_LyricsDrawerBody> {
  bool _manualEdit = false;
  late final TextEditingController _manualCtrl = TextEditingController(
    text: widget.state.lyricLines.map((e) => e.text).join('\n'),
  );

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final service = context.read<LyricsService>();
    final ok = await widget.state.fetchLyricsForCurrentTrack(service);
    if (!mounted) return;
    if (ok) {
      _manualCtrl.text = widget.state.lyricLines.map((e) => e.text).join('\n');
      showJellyToast(context, 'Şarkı sözleri yüklendi — istediğin satıra dokun 🎵');
    } else {
      showJellyToast(context, 'Söz bulunamadı — “Kendin Yaz” ile ekleyebilirsin', success: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 330),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Toggle row: Show Lyrics + Auto Flow
          Row(
            children: [
              const Text('Göster', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(width: 4),
              Transform.scale(
                scale: 0.85,
                child: Switch(value: s.showLyrics, onChanged: s.setShowLyrics),
              ),
              const SizedBox(width: 8),
              const Text('Akış', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              const SizedBox(width: 4),
              Transform.scale(
                scale: 0.85,
                child: Switch(value: s.lyricsFlowing, onChanged: s.setLyricsFlowing),
              ),
              const Spacer(),
              InkWell(
                onTap: s.lyricsLoading ? null : _fetch,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4E4E7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    s.lyricsLoading ? 'Aranıyor...' : 'Sözleri Getir',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF09090B),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Instagram Aa Font style selector + Manual toggle
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ShapePresetChip(
                  label: 'Aa Modern',
                  active: s.lyricFont == LyricFontStyle.modern,
                  onTap: () => s.setLyricFont(LyricFontStyle.modern),
                ),
                const SizedBox(width: 6),
                _ShapePresetChip(
                  label: 'Aa Klasik',
                  active: s.lyricFont == LyricFontStyle.classic,
                  onTap: () => s.setLyricFont(LyricFontStyle.classic),
                ),
                const SizedBox(width: 6),
                _ShapePresetChip(
                  label: 'Aa Daktilo',
                  active: s.lyricFont == LyricFontStyle.typewriter,
                  onTap: () => s.setLyricFont(LyricFontStyle.typewriter),
                ),
                const SizedBox(width: 6),
                _ShapePresetChip(
                  label: 'Aa Neon',
                  active: s.lyricFont == LyricFontStyle.neon,
                  onTap: () => s.setLyricFont(LyricFontStyle.neon),
                ),
                const SizedBox(width: 6),
                _ShapePresetChip(
                  label: _manualEdit ? 'Liste' : 'Kendin Yaz',
                  active: _manualEdit,
                  onTap: () => setState(() => _manualEdit = !_manualEdit),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_manualEdit)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _manualCtrl,
                  maxLines: 4,
                  style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'Her satıra bir söz yaz...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.borderStrong),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      s.setManualLyrics(_manualCtrl.text);
                      setState(() => _manualEdit = false);
                      showJellyToast(context, 'Sözler eklendi ✓');
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFE4E4E7),
                      foregroundColor: const Color(0xFF09090B),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Sözleri Uygula', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            )
          else
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Akacak başlangıç satırını seç (4 satırlık bölüm döner):',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 165),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: s.lyricLines.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 4),
                      itemBuilder: (_, i) {
                        final line = s.lyricLines[i];
                        final isSelected = i == s.selectedLyricIndex;
                        final isActive = s.showLyrics && i == s.activeLyricIndex;
                        return InkWell(
                          onTap: () => s.selectLyricLine(i),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0x24FFFFFF)
                                  : (isActive ? const Color(0x12FFFFFF) : const Color(0xFF101012)),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? const Color(0x66FFFFFF) : const Color(0x12FFFFFF),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    line.text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                      color: isSelected ? Colors.white : AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                if (isSelected)
                                  const Text('Başlangıç',
                                      style: TextStyle(fontSize: 10.5, color: Color(0xFFA1A1AA))),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ElementColorRow extends StatelessWidget {
  const _ElementColorRow({
    required this.label,
    required this.selected,
    required this.swatches,
    required this.onSelect,
    required this.onPickCustom,
  });

  final String label;
  final Color? selected;
  final List<Color> swatches;
  final ValueChanged<Color?> onSelect;
  final VoidCallback onPickCustom;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
        ),
        // "Oto" auto-contrast reset chip
        GestureDetector(
          onTap: () => onSelect(null),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: selected == null ? const Color(0xFF27272A) : const Color(0xFF101012),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected == null ? const Color(0x66FFFFFF) : const Color(0x18FFFFFF),
              ),
            ),
            child: Text(
              'Oto',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: selected == null ? Colors.white : AppColors.textMuted,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        for (final c in swatches) ...[
          GestureDetector(
            onTap: () => onSelect(c),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected?.toARGB32() == c.toARGB32() ? Colors.white : const Color(0x33FFFFFF),
                  width: selected?.toARGB32() == c.toARGB32() ? 2 : 1,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        const Spacer(),
        InkWell(
          onTap: onPickCustom,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF101012),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: const Icon(Icons.colorize_rounded, size: 13, color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _ColorChip extends StatelessWidget {
  const _ColorChip({required this.label, required this.color, required this.onTap});
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF101012),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white38),
              ),
            ),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
