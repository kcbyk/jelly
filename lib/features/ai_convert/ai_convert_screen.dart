import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../services/ai_jelly_service.dart';
import '../../services/export_service.dart';
import '../../services/media_picker_service.dart';
import '../../services/sticker_actions_service.dart';
import '../../shaders/jelly_blob.dart';
import '../../widgets/checkerboard.dart';
import '../../widgets/glass_widgets.dart';
import '../editor/tabs/colors_tab.dart';

/// "AI SS Dönüştür" — screenshot → jelly via a pluggable image-to-image API.
class AiConvertScreen extends StatefulWidget {
  const AiConvertScreen({super.key});

  @override
  State<AiConvertScreen> createState() => _AiConvertScreenState();
}

class _AiConvertScreenState extends State<AiConvertScreen> {
  final _picker = MediaPickerService();
  final _actions = const StickerActionsService();
  final _exporter = const ExportService();
  final _demoKey = GlobalKey(debugLabel: 'ai-demo-boundary');

  Uint8List? _screenshot;
  Color _c1 = JellyPresets.all.first.colorA;
  Color _c2 = JellyPresets.all.first.colorB;
  bool _loading = false;
  AiJellyResult? _result;
  bool _exporting = false;

  String get _prompt => AiJellyService.buildPrompt(colorToHex(_c1), colorToHex(_c2));

  Future<void> _pick() async {
    try {
      final bytes = await _picker.pickScreenshot();
      if (bytes == null) return;
      setState(() {
        _screenshot = bytes;
        _result = null;
      });
    } catch (e) {
      if (mounted) showJellyToast(context, 'Görsel seçilemedi: $e', success: false);
    }
  }

  Future<void> _transform() async {
    final shot = _screenshot;
    if (shot == null) {
      showJellyToast(context, 'Önce bir ekran görüntüsü seç', success: false);
      return;
    }
    final service = context.read<AiJellyService>();
    setState(() {
      _loading = true;
      _result = null;
    });
    try {
      final r = await service.transform(AiJellyRequest(
        screenshot: shot,
        color1: colorToHex(_c1),
        color2: colorToHex(_c2),
      ));
      if (!mounted) return;
      setState(() => _result = r);
      if (r.message != null) showJellyToast(context, r.message!);
    } on AiJellyException catch (e) {
      if (mounted) showJellyToast(context, e.message, success: false);
    } catch (e) {
      if (mounted) showJellyToast(context, 'Dönüştürme hatası: $e', success: false);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<Uint8List?> _resultPng() async {
    final r = _result;
    if (r == null) return null;
    if (r.imageBytes != null) return r.imageBytes;
    setState(() => _exporting = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final sticker = await _exporter.capture(_demoKey);
      return sticker.pngBytes;
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _act(Future<ActionOutcome> Function(Uint8List png) fn) async {
    try {
      final png = await _resultPng();
      if (png == null || !mounted) return;
      final outcome = await fn(png);
      if (mounted) showJellyToast(context, outcome.message, success: outcome.success);
    } catch (e) {
      if (mounted) showJellyToast(context, 'İşlem başarısız: $e', success: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final configured = context.read<AiJellyService>().isConfigured;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (!configured)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: GlassPanel(
              color: Color(0xFF1A1426),
              child: Row(
                children: [
                  Icon(Icons.science_rounded, color: AppColors.violet),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Demo modu — API anahtarı yok. --dart-define=JELLY_AI_ENDPOINT ve JELLY_AI_KEY ile gerçek servisi bağla.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        _buildPicker(),
        const SizedBox(height: 14),
        const SectionLabel('Jöle Renkleri'),
        _buildColors(),
        const SizedBox(height: 14),
        SectionLabel(
          'Prompt',
          trailing: TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _prompt));
              if (context.mounted) showJellyToast(context, 'Prompt kopyalandı');
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Kopyala'),
          ),
        ),
        GlassPanel(
          child: SelectableText(
            _prompt,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
          ),
        ),
        const SizedBox(height: 14),
        GradientButton(
          icon: Icons.auto_fix_high_rounded,
          label: 'Jöleye Dönüştür',
          subtitle: configured ? 'AI image-to-image' : 'Demo önizleme',
          busy: _loading,
          onTap: _transform,
        ),
        if (_result != null) ...[
          const SizedBox(height: 16),
          const SectionLabel('Sonuç'),
          _buildResult(_result!),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _act(_actions.copyToClipboard),
                  icon: const Icon(Icons.content_copy_rounded, size: 18),
                  label: const Text('Kopyala'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _act(_actions.saveToGallery),
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Kaydet'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _act(_actions.share),
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  label: const Text('Paylaş'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPicker() {
    final shot = _screenshot;
    return Material(
      color: AppColors.panel,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _pick,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 150,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: shot == null
              ? const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate_rounded, size: 34, color: AppColors.cyan),
                    SizedBox(height: 8),
                    Text('Kilit ekranı / Spotify ekran görüntüsü seç',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    SizedBox(height: 2),
                    Text('Metin, kapak ve süreler korunur',
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                  ],
                )
              : Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(shot, fit: BoxFit.cover, width: 90, height: 130),
                      ),
                    ),
                    const Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Ekran görüntüsü hazır ✓', style: TextStyle(fontWeight: FontWeight.w700)),
                          SizedBox(height: 4),
                          Text('Değiştirmek için dokun',
                              style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildColors() {
    Widget tile(String label, Color c, ValueChanged<Color> onPick) => Expanded(
          child: Material(
            color: AppColors.panel,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final picked = await pickJellyColor(context, c, label);
                if (picked != null) setState(() => onPick(picked));
              },
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Row(
                  children: [
                    CircleAvatar(radius: 14, backgroundColor: c),
                    const SizedBox(width: 8),
                    Text('$label  ${colorToHex(c)}', style: const TextStyle(fontSize: 12.5)),
                  ],
                ),
              ),
            ),
          ),
        );

    return Column(
      children: [
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: JellyPresets.all.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final p = JellyPresets.all[i];
              return ActionChip(
                avatar: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [p.colorA, p.colorB]),
                  ),
                ),
                label: Text(p.name, style: const TextStyle(fontSize: 12)),
                side: const BorderSide(color: AppColors.border),
                backgroundColor: AppColors.panel,
                onPressed: () => setState(() {
                  _c1 = p.colorA;
                  _c2 = p.colorB;
                }),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            tile('[color1]', _c1, (c) => _c1 = c),
            const SizedBox(width: 8),
            tile('[color2]', _c2, (c) => _c2 = c),
          ],
        ),
      ],
    );
  }

  Widget _buildResult(AiJellyResult r) {
    final program = context.read<ui.FragmentProgram>();
    return AspectRatio(
      aspectRatio: CanvasSpec.aspectRatio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_exporting) const Checkerboard(),
          if (r.imageBytes != null)
            Image.memory(r.imageBytes!, fit: BoxFit.contain)
          else
            FittedBox(
              child: RepaintBoundary(
                key: _demoKey,
                child: SizedBox(
                  width: CanvasSpec.logicalWidth,
                  height: CanvasSpec.logicalHeight,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      RepaintBoundary(
                        child: JellyBlob(
                          program: program,
                          colorA: _c1,
                          colorB: _c2,
                          seed: 42,
                          gloss: 0.9,
                          translucency: 0.4,
                          droplets: 4,
                          pixelScale: _exporting
                              ? CanvasSpec.exportPixelRatio
                              : MediaQuery.devicePixelRatioOf(context),
                        ),
                      ),
                      Center(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(18),
                          child: SizedBox(
                            width: CanvasSpec.overlayWidth,
                            height: CanvasSpec.overlayHeight,
                            child: Image.memory(_screenshot!, fit: BoxFit.cover),
                          ),
                        ),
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
