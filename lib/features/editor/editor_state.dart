import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../services/export_service.dart';
import '../../services/itunes_service.dart';
import '../../services/lyrics_service.dart';

/// Album cover source.
sealed class AlbumArt {
  const AlbumArt();
  ImageProvider? get provider;
}

class NoAlbumArt extends AlbumArt {
  const NoAlbumArt();
  @override
  ImageProvider? get provider => null;
}

class NetworkAlbumArt extends AlbumArt {
  const NetworkAlbumArt(this.url);
  final String url;
  @override
  ImageProvider get provider => NetworkImage(url);
}

class MemoryAlbumArt extends AlbumArt {
  MemoryAlbumArt(this.bytes) : _provider = MemoryImage(bytes);
  final Uint8List bytes;
  final MemoryImage _provider;
  @override
  ImageProvider get provider => _provider;
}

enum StudioBgMode { black, checker, gradient }

enum StudioTool { color, lyrics, gloss, drops, shape, bg }

enum LyricFontStyle { modern, classic, typewriter, neon }

/// Immutable snapshot for Undo/Redo and Saved Designs.
@immutable
class DesignSnapshot {
  const DesignSnapshot({
    required this.id,
    required this.name,
    required this.title,
    required this.artist,
    required this.colorA,
    required this.colorB,
    required this.seed,
    required this.gloss,
    required this.translucency,
    required this.droplets,
    required this.bgMode,
    this.shapeWidth = 1.0,
    this.shapeHeight = 1.0,
    this.organic = 0.75,
    this.roundness = 0.65,
    this.depth = 0.60,
    this.splashMode = false,
    this.dropSize = 1.0,
    this.dropWidth = 1.0,
    this.dropHeight = 1.0,
    this.dropSpread = 1.0,
    this.dropFluid = 0.35,
    this.titleColor,
    this.artistColor,
    this.heartColor,
  });

  final String id;
  final String name;
  final String title;
  final String artist;
  final Color colorA;
  final Color colorB;
  final double seed;
  final double gloss;
  final double translucency;
  final int droplets;
  final StudioBgMode bgMode;
  final double shapeWidth;
  final double shapeHeight;
  final double organic;
  final double roundness;
  final double depth;
  final bool splashMode;
  final double dropSize;
  final double dropWidth;
  final double dropHeight;
  final double dropSpread;
  final double dropFluid;
  final Color? titleColor;
  final Color? artistColor;
  final Color? heartColor;

  Map<String, Object> toJson() => {
        'song': title,
        'artist': artist,
        'colorA': '#${colorA.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
        'colorB': '#${colorB.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
        'seed': seed.toInt(),
        'width': (shapeWidth * 100).round(),
        'height': (shapeHeight * 100).round(),
        'organic': (organic * 100).round(),
        'roundness': (roundness * 100).round(),
        'depth': (depth * 100).round(),
        'gloss': (gloss * 100).round(),
        'translucency': (translucency * 100).round(),
        'droplets': droplets,
        'bgMode': bgMode.name,
      };
}

/// Built-in offline quick tracks (instant search without internet, alongside live iTunes).
@immutable
class LocalTrackPreset {
  const LocalTrackPreset({
    required this.title,
    required this.artist,
    required this.duration,
    required this.gradA,
    required this.gradB,
  });

  final String title;
  final String artist;
  final Duration duration;
  final Color gradA;
  final Color gradB;
}

const List<LocalTrackPreset> kLocalTracks = [
  LocalTrackPreset(title: 'Dünya', artist: 'Heijan30', duration: Duration(seconds: 125), gradA: Color(0xFF27272A), gradB: Color(0xFF09090B)),
  LocalTrackPreset(title: 'FLU', artist: 'NOIRE ve KahnFLU', duration: Duration(seconds: 160), gradA: Color(0xFF6366F1), gradB: Color(0xFF3B0764)),
  LocalTrackPreset(title: 'Yıldızlar', artist: 'Gece', duration: Duration(seconds: 190), gradA: Color(0xFF06B6D4), gradB: Color(0xFF083344)),
  LocalTrackPreset(title: 'Rüya', artist: 'Deniz', duration: Duration(seconds: 175), gradA: Color(0xFFEC4899), gradB: Color(0xFF701A75)),
  LocalTrackPreset(title: 'Gece Yolculuğu', artist: 'Atlas', duration: Duration(seconds: 202), gradA: Color(0xFF67E8F9), gradB: Color(0xFF818CF8)),
  LocalTrackPreset(title: 'Kristal', artist: 'Su', duration: Duration(seconds: 168), gradA: Color(0xFF1E293B), gradB: Color(0xFF60A5FA)),
  LocalTrackPreset(title: 'Sessiz', artist: 'Ada', duration: Duration(seconds: 185), gradA: Color(0xFF27272A), gradB: Color(0xFF09090B)),
  LocalTrackPreset(title: 'Denizaltı', artist: 'Derin', duration: Duration(seconds: 198), gradA: Color(0xFF0EA5E9), gradB: Color(0xFF0C4A6E)),
  LocalTrackPreset(title: 'Ay Işığı', artist: 'Vera', duration: Duration(seconds: 154), gradA: Color(0xFF52525B), gradB: Color(0xFF18181B)),
  LocalTrackPreset(title: 'Gölge', artist: 'Kuzey', duration: Duration(seconds: 172), gradA: Color(0xFF3F3F46), gradB: Color(0xFF09090B)),
  LocalTrackPreset(title: 'Bulutlar', artist: 'Mira', duration: Duration(seconds: 184), gradA: Color(0xFF64748B), gradB: Color(0xFF1E293B)),
  LocalTrackPreset(title: 'Yağmur', artist: 'Demir', duration: Duration(seconds: 166), gradA: Color(0xFF0F766E), gradB: Color(0xFF042F2E)),
];

/// Single source of truth for Jelly Player Studio.
class EditorState extends ChangeNotifier {
  EditorState({ExportService exportService = const ExportService()})
      : _exportService = exportService {
    _savedDesigns = [
      DesignSnapshot(
        id: 'preset-1',
        name: 'Dünya • Obsidyen',
        title: 'Dünya',
        artist: 'Heijan30',
        colorA: JellyPresets.all[0].colorA,
        colorB: JellyPresets.all[0].colorB,
        seed: 7,
        gloss: 0.90,
        translucency: 0.35,
        droplets: 0,
        bgMode: StudioBgMode.black,
      ),
      DesignSnapshot(
        id: 'preset-2',
        name: 'FLU • Grafit',
        title: 'FLU',
        artist: 'NOIRE ve KahnFLU',
        colorA: JellyPresets.all[1].colorA,
        colorB: JellyPresets.all[1].colorB,
        seed: 24,
        gloss: 0.95,
        translucency: 0.40,
        droplets: 3,
        bgMode: StudioBgMode.gradient,
      ),
      DesignSnapshot(
        id: 'preset-3',
        name: 'Yıldızlar • Okyanus',
        title: 'Yıldızlar',
        artist: 'Gece',
        colorA: JellyPresets.all[3].colorA,
        colorB: JellyPresets.all[3].colorB,
        seed: 51,
        gloss: 0.92,
        translucency: 0.42,
        droplets: 4,
        bgMode: StudioBgMode.checker,
      ),
      DesignSnapshot(
        id: 'preset-4',
        name: 'Kristal • Gümüş Cam',
        title: 'Kristal',
        artist: 'Su',
        colorA: JellyPresets.all[2].colorA,
        colorB: JellyPresets.all[2].colorB,
        seed: 88,
        gloss: 0.88,
        translucency: 0.52,
        droplets: 2,
        bgMode: StudioBgMode.black,
      ),
    ];
    pushHistory();
  }

  final ExportService _exportService;
  final math.Random _rng = math.Random();

  // ---------------------------------------------------------------- track ---
  String _title = AppStrings.defaultTitle;
  String _artist = AppStrings.defaultArtist;
  AlbumArt _art = const NoAlbumArt();
  Duration _elapsed = const Duration(seconds: 4);
  Duration _total = const Duration(minutes: 2, seconds: 5);
  bool _isPlaying = false;
  bool _isLiked = false;
  bool _showHeader = false;
  Timer? _ticker;

  // --------------------------------------------------------------- lyrics ---
  bool _showLyrics = false;
  bool _lyricsFlowing = true;
  LyricFontStyle _lyricFont = LyricFontStyle.modern;
  List<LyricLine> _lyricLines = const [
    LyricLine(text: 'Geceler uzun ama yıldızlar yakın'),
    LyricLine(text: 'Bu dünya dönüyor biz durdukça'),
    LyricLine(text: 'Sesini duyarım her rüzgarda'),
    LyricLine(text: 'Kalbimde saklı en güzel nakarat'),
  ];
  int _selectedLyricIndex = 0;
  int _flowOffset = 0;
  bool _lyricsLoading = false;
  Timer? _lyricFlowTimer;

  String get title => _title;
  String get artist => _artist;
  AlbumArt get art => _art;
  Duration get elapsed => _elapsed;
  Duration get total => _total;
  bool get isPlaying => _isPlaying;
  bool get isLiked => _isLiked;
  bool get showHeader => _showHeader;
  bool get showLyrics => _showLyrics;
  bool get lyricsFlowing => _lyricsFlowing;
  LyricFontStyle get lyricFont => _lyricFont;
  List<LyricLine> get lyricLines => _lyricLines;
  int get selectedLyricIndex => _selectedLyricIndex;
  bool get lyricsLoading => _lyricsLoading;

  /// Active lyric line currently shown (starts at the user's selected section
  /// and flows smoothly through the next 3 lines when flowing is enabled).
  int get activeLyricIndex {
    if (_lyricLines.isEmpty) return 0;
    final base = _selectedLyricIndex.clamp(0, _lyricLines.length - 1);
    if (!_lyricsFlowing) return base;
    return (base + _flowOffset) % _lyricLines.length;
  }

  String get activeLyricText =>
      _lyricLines.isEmpty ? '' : _lyricLines[activeLyricIndex].text;

  String get nextLyricText {
    if (_lyricLines.length < 2) return '';
    return _lyricLines[(activeLyricIndex + 1) % _lyricLines.length].text;
  }
  double get progress =>
      _total.inMilliseconds == 0 ? 0 : (_elapsed.inMilliseconds / _total.inMilliseconds).clamp(0.0, 1.0);

  // ---------------------------------------------------------------- jelly ---
  Color _colorA = JellyPresets.all.first.colorA;
  Color _colorB = JellyPresets.all.first.colorB;
  int? _presetIndex = 0;
  double _seed = 7;
  double _gloss = 0.90;
  double _translucency = 0.35;
  int _droplets = 0;
  double _shapeWidth = 1.0;
  double _shapeHeight = 1.0;
  double _organic = 0.75;
  double _roundness = 0.65;
  double _depth = 0.60;
  bool _splashMode = false;
  double _dropSize = 1.0;
  double _dropWidth = 1.0;
  double _dropHeight = 1.0;
  double _dropSpread = 1.0;
  double _dropFluid = 0.35;
  Color? _titleColor;
  Color? _artistColor;
  Color? _heartColor;
  StudioBgMode _bgMode = StudioBgMode.gradient;

  Color get colorA => _colorA;
  Color get colorB => _colorB;
  int? get presetIndex => _presetIndex;
  double get seed => _seed;
  double get gloss => _gloss;
  double get translucency => _translucency;
  int get droplets => _droplets;
  double get shapeWidth => _shapeWidth;
  double get shapeHeight => _shapeHeight;
  double get organic => _organic;
  double get roundness => _roundness;
  double get depth => _depth;
  bool get splashMode => _splashMode;
  double get dropSize => _dropSize;
  double get dropWidth => _dropWidth;
  double get dropHeight => _dropHeight;
  double get dropSpread => _dropSpread;
  double get dropFluid => _dropFluid;
  Color? get titleColor => _titleColor;
  Color? get artistColor => _artistColor;
  Color? get heartColor => _heartColor;
  StudioBgMode get bgMode => _bgMode;

  // ----------------------------------------------------------- 3D & tools ---
  StudioTool? _activeTool;
  double _rotX = 0;
  double _rotY = 0;
  double _zoom = 1.0;

  StudioTool? get activeTool => _activeTool;
  double get rotX => _rotX;
  double get rotY => _rotY;
  double get zoom => _zoom;

  // ---------------------------------------------------- history & presets ---
  final List<DesignSnapshot> _history = [];
  int _historyIndex = -1;
  late List<DesignSnapshot> _savedDesigns;

  bool get canUndo => _historyIndex > 0;
  bool get canRedo => _historyIndex < _history.length - 1;
  List<DesignSnapshot> get savedDesigns => List.unmodifiable(_savedDesigns);

  // --------------------------------------------------------------- export ---
  bool _isExporting = false;
  ExportedSticker? _lastExport;

  bool get isExporting => _isExporting;
  ExportedSticker? get lastExport => _lastExport;

  // ============================================================== mutators ===

  void toggleTool(StudioTool tool) {
    _activeTool = _activeTool == tool ? null : tool;
    notifyListeners();
  }

  void closeTool() {
    if (_activeTool == null) return;
    _activeTool = null;
    notifyListeners();
  }

  void setRotation(double rx, double ry) {
    _rotX = rx.clamp(-30.0, 30.0);
    _rotY = ry.clamp(-35.0, 35.0);
    notifyListeners();
  }

  void setZoom(double z) {
    _zoom = z.clamp(0.65, 1.65);
    notifyListeners();
  }

  void resetTransform() {
    _rotX = 0;
    _rotY = 0;
    _zoom = 1.0;
    notifyListeners();
  }

  /// Resets EVERY setting (song, art, colors, shape, droplets, background, 3D view)
  /// back to factory defaults while keeping Undo history so it can be reverted.
  void resetAll() {
    _ticker?.cancel();
    _title = AppStrings.defaultTitle;
    _artist = AppStrings.defaultArtist;
    _art = const NoAlbumArt();
    _elapsed = const Duration(seconds: 4);
    _total = const Duration(minutes: 2, seconds: 5);
    _isPlaying = false;
    _isLiked = false;
    _showHeader = false;

    _colorA = JellyPresets.all.first.colorA;
    _colorB = JellyPresets.all.first.colorB;
    _presetIndex = 0;
    _titleColor = null;
    _artistColor = null;
    _heartColor = null;

    _seed = 7;
    _gloss = 0.90;
    _translucency = 0.35;
    _shapeWidth = 1.0;
    _shapeHeight = 1.0;
    _organic = 0.75;
    _roundness = 0.65;
    _depth = 0.60;
    _splashMode = false;

    _droplets = 0;
    _dropSize = 1.0;
    _dropWidth = 1.0;
    _dropHeight = 1.0;
    _dropSpread = 1.0;
    _dropFluid = 0.35;

    _bgMode = StudioBgMode.gradient;
    _rotX = 0;
    _rotY = 0;
    _zoom = 1.0;
    _activeTool = null;
    _showLyrics = false;
    _flowOffset = 0;
    _lyricFlowTimer?.cancel();

    pushHistory();
    _invalidateExport();
  }

  void setBgMode(StudioBgMode mode) {
    if (_bgMode == mode) return;
    _bgMode = mode;
    pushHistory();
    _invalidateExport();
  }

  void applyTrack(ITunesTrack track) {
    _title = track.title;
    _artist = track.artist;
    _art = NetworkAlbumArt(track.artworkUrl);
    if (track.duration > Duration.zero) _total = track.duration;
    _elapsed = const Duration(seconds: 4);
    if (_elapsed > _total) _elapsed = Duration.zero;
    pushHistory();
    _invalidateExport();
  }

  void applyLocalTrack(LocalTrackPreset track) {
    _title = track.title;
    _artist = track.artist;
    _art = const NoAlbumArt();
    _total = track.duration;
    _elapsed = const Duration(seconds: 4);
    pushHistory();
    _invalidateExport();
  }

  void setTitle(String v) {
    _title = v;
    _invalidateExport();
  }

  void setArtist(String v) {
    _artist = v;
    _invalidateExport();
  }

  void setCustomArt(Uint8List bytes) {
    _art = MemoryAlbumArt(bytes);
    _invalidateExport();
  }

  void clearArt() {
    _art = const NoAlbumArt();
    _invalidateExport();
  }

  void setTotal(Duration d) {
    _total = d <= Duration.zero ? const Duration(seconds: 1) : d;
    if (_elapsed > _total) _elapsed = _total;
    _invalidateExport();
  }

  void setElapsed(Duration d) {
    _elapsed = d < Duration.zero ? Duration.zero : (d > _total ? _total : d);
    _invalidateExport();
  }

  void seekFraction(double f) {
    setElapsed(Duration(milliseconds: (_total.inMilliseconds * f.clamp(0.0, 1.0)).round()));
  }

  void togglePlay() {
    _isPlaying = !_isPlaying;
    _ticker?.cancel();
    if (_isPlaying) {
      if (_elapsed >= _total) _elapsed = Duration.zero;
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        final next = _elapsed + const Duration(seconds: 1);
        if (next >= _total) {
          _elapsed = _total;
          _isPlaying = false;
          _ticker?.cancel();
        } else {
          _elapsed = next;
        }
        _invalidateExport();
      });
    }
    _invalidateExport();
  }

  void skip(int seconds) {
    setElapsed(_elapsed + Duration(seconds: seconds));
  }

  void toggleLike() {
    _isLiked = !_isLiked;
    _invalidateExport();
  }

  void setShowHeader(bool v) {
    _showHeader = v;
    _invalidateExport();
  }

  // --------------------------------------------------------------- lyrics ---

  void _syncLyricFlowTimer() {
    _lyricFlowTimer?.cancel();
    if (_showLyrics && _lyricsFlowing && _lyricLines.length > 1) {
      _lyricFlowTimer = Timer.periodic(const Duration(milliseconds: 2400), (_) {
        // Loop smoothly within a 4-line window starting at the user's selected section
        final window = math.min(4, _lyricLines.length);
        _flowOffset = (_flowOffset + 1) % window;
        notifyListeners();
      });
    }
  }

  void setShowLyrics(bool v) {
    _showLyrics = v;
    _flowOffset = 0;
    _syncLyricFlowTimer();
    _invalidateExport();
  }

  void setLyricsFlowing(bool v) {
    _lyricsFlowing = v;
    _flowOffset = 0;
    _syncLyricFlowTimer();
    notifyListeners();
  }

  void setLyricFont(LyricFontStyle style) {
    _lyricFont = style;
    _invalidateExport();
  }

  /// Used by [VideoExportService] to step lyrics & elapsed time per video frame.
  void setExportFrameState({required int flowOffset, required Duration elapsed}) {
    _flowOffset = flowOffset;
    _elapsed = elapsed > _total ? _total : elapsed;
    notifyListeners();
  }

  void selectLyricLine(int index) {
    if (_lyricLines.isEmpty) return;
    _selectedLyricIndex = index.clamp(0, _lyricLines.length - 1);
    _flowOffset = 0;
    _showLyrics = true;
    _syncLyricFlowTimer();
    _invalidateExport();
  }

  void setManualLyrics(String rawText) {
    final parsed = LyricsService.parsePlain(rawText);
    _lyricLines = parsed;
    _selectedLyricIndex = 0;
    _flowOffset = 0;
    if (parsed.isNotEmpty) _showLyrics = true;
    _syncLyricFlowTimer();
    _invalidateExport();
  }

  Future<bool> fetchLyricsForCurrentTrack(LyricsService service) async {
    _lyricsLoading = true;
    notifyListeners();
    try {
      final fetched = await service.fetchLyrics(_title, _artist);
      if (fetched.isEmpty) return false;
      _lyricLines = fetched;
      _selectedLyricIndex = 0;
      _flowOffset = 0;
      _showLyrics = true;
      _syncLyricFlowTimer();
      _invalidateExport();
      return true;
    } finally {
      _lyricsLoading = false;
      notifyListeners();
    }
  }

  void applyPreset(int index) {
    final p = JellyPresets.all[index];
    _colorA = p.colorA;
    _colorB = p.colorB;
    _presetIndex = index;
    pushHistory();
    _invalidateExport();
  }

  void setColorA(Color c) {
    _colorA = c;
    _presetIndex = null;
    _invalidateExport();
  }

  void setColorB(Color c) {
    _colorB = c;
    _presetIndex = null;
    _invalidateExport();
  }

  void setTitleColor(Color? c) {
    _titleColor = c;
    pushHistory();
    _invalidateExport();
  }

  void setArtistColor(Color? c) {
    _artistColor = c;
    pushHistory();
    _invalidateExport();
  }

  void setHeartColor(Color? c) {
    _heartColor = c;
    pushHistory();
    _invalidateExport();
  }

  void swapColors() {
    final a = _colorA;
    _colorA = _colorB;
    _colorB = a;
    _presetIndex = null;
    pushHistory();
    _invalidateExport();
  }

  void randomizeShape() {
    double next;
    do {
      next = (_rng.nextDouble() * 997).floorToDouble() + 1;
    } while (next == _seed);
    _seed = next;
    _splashMode = false;
    pushHistory();
    _invalidateExport();
  }

  void setGloss(double v) {
    _gloss = v.clamp(0.0, 1.0);
    _invalidateExport();
  }

  void setTranslucency(double v) {
    _translucency = v.clamp(0.0, 1.0);
    _invalidateExport();
  }

  void setDroplets(int v) {
    _droplets = v.clamp(0, 6);
    _invalidateExport();
  }

  void setDropSize(double v) {
    _dropSize = v.clamp(0.50, 1.65);
    _invalidateExport();
  }

  void setDropWidth(double v) {
    _dropWidth = v.clamp(0.60, 1.60);
    _invalidateExport();
  }

  void setDropHeight(double v) {
    _dropHeight = v.clamp(0.60, 1.60);
    _invalidateExport();
  }

  void setDropSpread(double v) {
    _dropSpread = v.clamp(0.65, 1.45);
    _invalidateExport();
  }

  void setDropFluid(double v) {
    _dropFluid = v.clamp(0.0, 1.0);
    _invalidateExport();
  }

  void applyDropletPreset({
    required int count,
    required double size,
    required double width,
    required double height,
    required double spread,
    required double fluid,
  }) {
    _droplets = count.clamp(0, 6);
    _dropSize = size.clamp(0.50, 1.65);
    _dropWidth = width.clamp(0.60, 1.60);
    _dropHeight = height.clamp(0.60, 1.60);
    _dropSpread = spread.clamp(0.65, 1.45);
    _dropFluid = fluid.clamp(0.0, 1.0);
    pushHistory();
    _invalidateExport();
  }

  void resetDroplets() {
    applyDropletPreset(count: 4, size: 1.0, width: 1.0, height: 1.0, spread: 1.0, fluid: 0.35);
  }

  void setShapeWidth(double v) {
    _shapeWidth = v.clamp(0.70, 1.22);
    _invalidateExport();
  }

  void setShapeHeight(double v) {
    _shapeHeight = v.clamp(0.72, 1.25);
    _invalidateExport();
  }

  void setOrganic(double v) {
    _organic = v.clamp(0.0, 1.0);
    _invalidateExport();
  }

  void setRoundness(double v) {
    _roundness = v.clamp(0.0, 1.0);
    _invalidateExport();
  }

  void setDepth(double v) {
    _depth = v.clamp(0.0, 1.0);
    _invalidateExport();
  }

  void applyShapePreset({
    required double width,
    required double height,
    required double organic,
    required double roundness,
    required double depth,
    bool splashMode = false,
  }) {
    _shapeWidth = width.clamp(0.70, 1.22);
    _shapeHeight = height.clamp(0.72, 1.25);
    _organic = organic.clamp(0.0, 1.0);
    _roundness = roundness.clamp(0.0, 1.0);
    _depth = depth.clamp(0.0, 1.0);
    _splashMode = splashMode;
    pushHistory();
    _invalidateExport();
  }

  void applyLiquidSplash() {
    _shapeWidth = 1.05;
    _shapeHeight = 1.02;
    _organic = 1.0;
    _roundness = 0.78;
    _depth = 0.78;
    _splashMode = true;
    if (_droplets == 0) _droplets = 5;
    _dropFluid = 0.70;
    pushHistory();
    _invalidateExport();
  }

  void resetShape() {
    applyShapePreset(width: 1.0, height: 1.0, organic: 0.75, roundness: 0.65, depth: 0.60);
  }

  // ---------------------------------------------------- history & saved ---

  DesignSnapshot snapshot({String? id, String? name}) {
    final cleanTitle = _title.trim().isEmpty ? 'Tasarım' : _title.trim();
    return DesignSnapshot(
      id: id ?? 'saved-${DateTime.now().millisecondsSinceEpoch}',
      name: name ?? '$cleanTitle • #${_seed.toInt()}',
      title: _title,
      artist: _artist,
      colorA: _colorA,
      colorB: _colorB,
      seed: _seed,
      gloss: _gloss,
      translucency: _translucency,
      droplets: _droplets,
      bgMode: _bgMode,
      shapeWidth: _shapeWidth,
      shapeHeight: _shapeHeight,
      organic: _organic,
      roundness: _roundness,
      depth: _depth,
      splashMode: _splashMode,
      dropSize: _dropSize,
      dropWidth: _dropWidth,
      dropHeight: _dropHeight,
      dropSpread: _dropSpread,
      dropFluid: _dropFluid,
      titleColor: _titleColor,
      artistColor: _artistColor,
      heartColor: _heartColor,
    );
  }

  void pushHistory() {
    if (_historyIndex < _history.length - 1) {
      _history.removeRange(_historyIndex + 1, _history.length);
    }
    _history.add(snapshot(id: 'hist-${_history.length}'));
    if (_history.length > 40) _history.removeAt(0);
    _historyIndex = _history.length - 1;
    notifyListeners();
  }

  void applySnapshot(DesignSnapshot snap, {bool recordHistory = false}) {
    _title = snap.title;
    _artist = snap.artist;
    _colorA = snap.colorA;
    _colorB = snap.colorB;
    _presetIndex = null;
    _seed = snap.seed;
    _gloss = snap.gloss;
    _translucency = snap.translucency;
    _droplets = snap.droplets;
    _bgMode = snap.bgMode;
    _shapeWidth = snap.shapeWidth;
    _shapeHeight = snap.shapeHeight;
    _organic = snap.organic;
    _roundness = snap.roundness;
    _depth = snap.depth;
    _splashMode = snap.splashMode;
    _dropSize = snap.dropSize;
    _dropWidth = snap.dropWidth;
    _dropHeight = snap.dropHeight;
    _dropSpread = snap.dropSpread;
    _dropFluid = snap.dropFluid;
    _titleColor = snap.titleColor;
    _artistColor = snap.artistColor;
    _heartColor = snap.heartColor;
    if (recordHistory) pushHistory();
    _invalidateExport();
  }

  bool undo() {
    if (!canUndo) return false;
    _historyIndex--;
    applySnapshot(_history[_historyIndex]);
    return true;
  }

  bool redo() {
    if (!canRedo) return false;
    _historyIndex++;
    applySnapshot(_history[_historyIndex]);
    return true;
  }

  void saveCurrentDesign() {
    _savedDesigns = [snapshot(), ..._savedDesigns];
    notifyListeners();
  }

  void deleteSavedDesign(String id) {
    _savedDesigns = _savedDesigns.where((d) => d.id != id).toList();
    notifyListeners();
  }

  // --------------------------------------------------------------- export ---

  Future<ExportedSticker> exportSticker(
    GlobalKey boundaryKey, {
    bool ultraHd = false,
  }) async {
    if (!ultraHd && _lastExport != null) return _lastExport!;

    _isExporting = true;
    notifyListeners();
    try {
      await WidgetsBinding.instance.endOfFrame;
      await WidgetsBinding.instance.endOfFrame;
      final result = await _exportService.capture(
        boundaryKey,
        targetWidth: ultraHd ? ExportService.ultraHdWidth : CanvasSpec.exportWidth,
        targetHeight: ultraHd ? ExportService.ultraHdHeight : CanvasSpec.exportHeight,
      );
      if (!ultraHd) _lastExport = result;
      return result;
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  void _invalidateExport() {
    _lastExport = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _lyricFlowTimer?.cancel();
    super.dispose();
  }
}
