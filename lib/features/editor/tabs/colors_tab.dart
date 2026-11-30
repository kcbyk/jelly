import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart' hide colorToHex;
import 'package:provider/provider.dart';

import '../../../core/constants.dart';
import '../../../core/utils.dart';
import '../../../widgets/glass_widgets.dart';
import '../editor_state.dart';

/// Opens a bottom-sheet HSV colour picker and returns the chosen colour.
Future<Color?> pickJellyColor(BuildContext context, Color initial, String title) {
  var current = initial;
  return showModalBottomSheet<Color>(
    context: context,
    backgroundColor: AppColors.panel,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 12),
            ColorPicker(
              pickerColor: initial,
              onColorChanged: (c) => current = c,
              enableAlpha: false,
              displayThumbColor: true,
              portraitOnly: true,
              pickerAreaHeightPercent: 0.55,
              labelTypes: const [ColorLabelType.hex],
              pickerAreaBorderRadius: BorderRadius.circular(14),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx, current),
                child: const Text('Uygula'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

enum _ColorTool { palettes, colorA, colorB }

/// "Renkler" controls: a single active setting panel above a horizontal strip
/// of tool buttons pinned right above the bottom navigation bar (matching JellyTab).
class ColorsTab extends StatefulWidget {
  const ColorsTab({super.key});

  @override
  State<ColorsTab> createState() => _ColorsTabState();
}

class _ColorsTabState extends State<ColorsTab> {
  _ColorTool? _active = _ColorTool.palettes;

  static const _quickSwatches = <Color>[
    Color(0xFF8B5CF6),
    Color(0xFF06B6D4),
    Color(0xFFF472B6),
    Color(0xFFFDBA74),
    Color(0xFF4ADE80),
    Color(0xFFE879F9),
    Color(0xFFFB923C),
    Color(0xFF38BDF8),
  ];

  void _toggle(_ColorTool tool) {
    setState(() => _active = _active == tool ? null : tool);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<EditorState>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Active tool setting panel right above the tool buttons
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: _active == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: _buildPanel(context, s, _active!),
                  ),
                ),
        ),
        // Tool pill strip sitting right above the bottom bar
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: const BoxDecoration(
            color: Color(0xFF0E0E12),
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ColorToolButton(
                  leading: Icon(
                    Icons.palette_rounded,
                    size: 18,
                    color: _active == _ColorTool.palettes ? AppColors.cyan : AppColors.textSecondary,
                  ),
                  label: 'Paletler',
                  selected: _active == _ColorTool.palettes,
                  onTap: () => _toggle(_ColorTool.palettes),
                ),
                const SizedBox(width: 10),
                _ColorToolButton(
                  leading: _ColorDot(color: s.colorA),
                  label: 'Renk A',
                  selected: _active == _ColorTool.colorA,
                  onTap: () => _toggle(_ColorTool.colorA),
                ),
                const SizedBox(width: 10),
                _ColorToolButton(
                  leading: _ColorDot(color: s.colorB),
                  label: 'Renk B',
                  selected: _active == _ColorTool.colorB,
                  onTap: () => _toggle(_ColorTool.colorB),
                ),
                const SizedBox(width: 10),
                _ColorToolButton(
                  leading: const Icon(Icons.swap_horiz_rounded, size: 18, color: AppColors.textSecondary),
                  label: 'Değiştir',
                  selected: false,
                  onTap: s.swapColors,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPanel(BuildContext context, EditorState s, _ColorTool tool) {
    return switch (tool) {
      _ColorTool.palettes => GlassPanel(
          key: const ValueKey('palettes'),
          radius: 15,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: JellyPresets.all.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final p = JellyPresets.all[i];
                final selected = s.presetIndex == i;
                return GestureDetector(
                  onTap: () => s.applyPreset(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.violet.withValues(alpha: 0.22) : AppColors.panelHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? AppColors.cyan : AppColors.border,
                        width: selected ? 1.3 : 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(colors: [p.colorA, p.colorB]),
                            border: Border.all(color: Colors.white24, width: 1.5),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(p.name,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, height: 1.1)),
                            Text(p.subtitle,
                                style: const TextStyle(
                                    color: AppColors.textSecondary, fontSize: 10, height: 1.15)),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      _ColorTool.colorA => _SingleColorPanel(
          key: const ValueKey('colorA'),
          label: 'Renk A',
          color: s.colorA,
          swatches: _quickSwatches,
          onSelect: s.setColorA,
          onOpenPicker: () async {
            final c = await pickJellyColor(context, s.colorA, 'Renk A');
            if (c != null) s.setColorA(c);
          },
        ),
      _ColorTool.colorB => _SingleColorPanel(
          key: const ValueKey('colorB'),
          label: 'Renk B',
          color: s.colorB,
          swatches: _quickSwatches,
          onSelect: s.setColorB,
          onOpenPicker: () async {
            final c = await pickJellyColor(context, s.colorB, 'Renk B');
            if (c != null) s.setColorB(c);
          },
        ),
    };
  }
}

class _SingleColorPanel extends StatelessWidget {
  const _SingleColorPanel({
    super.key,
    required this.label,
    required this.color,
    required this.swatches,
    required this.onSelect,
    required this.onOpenPicker,
  });

  final String label;
  final Color color;
  final List<Color> swatches;
  final ValueChanged<Color> onSelect;
  final VoidCallback onOpenPicker;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      radius: 15,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          _ColorDot(color: color, size: 22),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, height: 1.1)),
              Text(colorToHex(color),
                  style: const TextStyle(color: AppColors.textMuted, fontSize: 10.5, height: 1.15)),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 28,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: swatches.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final c = swatches[i];
                  final active = c.toARGB32() == color.toARGB32();
                  return GestureDetector(
                    onTap: () => onSelect(c),
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: active ? Colors.white : Colors.white24,
                          width: active ? 2 : 1,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: onOpenPicker,
            icon: const Icon(Icons.colorize_rounded, size: 15),
            label: const Text('Özel', style: TextStyle(fontSize: 12.5)),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              minimumSize: const Size(0, 34),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({required this.color, this.size = 16});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white54, width: 1.4),
      ),
    );
  }
}

class _ColorToolButton extends StatelessWidget {
  const _ColorToolButton({
    required this.leading,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? AppColors.violet.withValues(alpha: 0.25) : AppColors.panel,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.cyan : AppColors.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leading,
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
