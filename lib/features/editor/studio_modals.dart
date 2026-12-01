import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../widgets/glass_widgets.dart';
import 'editor_state.dart';

/// Bottom sheet showing saved designs (load, delete, save current).
Future<void> showSavedDesignsModal(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _ModalFrame(
      title: 'Kayıtlı Tasarımlar',
      child: Consumer<EditorState>(
        builder: (context, s, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: s.savedDesigns.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final item = s.savedDesigns[i];
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: const Color(0x0AFFFFFF),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0x3DFFFFFF)),
                            gradient: LinearGradient(colors: [item.colorA, item.colorB]),
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                              Text('${item.title} • ${item.artist}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _SmallPill(
                          label: 'Yükle',
                          onTap: () {
                            s.applySnapshot(item, recordHistory: true);
                            Navigator.of(ctx).pop();
                            showJellyToast(context, '“${item.title}” tasarımı yüklendi');
                          },
                        ),
                        const SizedBox(width: 6),
                        _SmallPill(
                          label: 'Sil',
                          danger: true,
                          onTap: () {
                            s.deleteSavedDesign(item.id);
                            showJellyToast(context, 'Tasarım silindi');
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            _PrimaryModalButton(
              label: 'Mevcut Tasarımı Kaydet',
              onTap: () {
                s.saveCurrentDesign();
                showJellyToast(context, 'Tasarım kaydedildi');
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Download format picker modal (1080p MP4 Video, Ultra HD PNG & lightweight SVG).
Future<void> showDownloadFormatModal(
  BuildContext context, {
  required VoidCallback onDownloadMp4,
  required VoidCallback onDownloadPng,
  required VoidCallback onDownloadSvg,
  required VoidCallback onCopySticker,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _ModalFrame(
      title: 'Format Seç ve İndir',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FormatOptionCard(
            icon: Icons.videocam_rounded,
            title: 'MP4 Video İndir (1080×1920 Full HD)',
            subtitle: 'Akan Aa sözleri + canlı 3D jöle • 12 Mbps Story/Reels',
            primary: true,
            onTap: () {
              Navigator.of(ctx).pop();
              onDownloadMp4();
            },
          ),
          const SizedBox(height: 10),
          _FormatOptionCard(
            icon: Icons.high_quality_rounded,
            title: 'PNG İndir (2000×1500 Şeffaf)',
            subtitle: 'Gerçek 32-bit şeffaf RGBA • Galeriye kaydedilir',
            onTap: () {
              Navigator.of(ctx).pop();
              onDownloadPng();
            },
          ),
          const SizedBox(height: 10),
          _FormatOptionCard(
            icon: Icons.polyline_rounded,
            title: 'SVG İndir (Hafif Vektör)',
            subtitle: '~5 KB saf vektör • Downloads/JellyDrop klasörüne iner',
            onTap: () {
              Navigator.of(ctx).pop();
              onDownloadSvg();
            },
          ),
          const SizedBox(height: 10),
          _SecondaryModalButton(
            label: 'Panoya Sticker Kopyala (Instagram Hikaye)',
            onTap: () {
              Navigator.of(ctx).pop();
              onCopySticker();
            },
          ),
        ],
      ),
    ),
  );
}

class _FormatOptionCard extends StatelessWidget {
  const _FormatOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.primary = false,
    this.trailingIcon = Icons.download_rounded,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool primary;
  final IconData trailingIcon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: primary ? const Color(0xFFE4E4E7) : const Color(0x0FFFFFFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: primary ? Colors.transparent : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 22, color: primary ? const Color(0xFF09090B) : AppColors.textPrimary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: primary ? const Color(0xFF09090B) : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: primary ? const Color(0xB309090B) : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                trailingIcon,
                size: 19,
                color: primary ? const Color(0xFF09090B) : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Direct social share sheet: Full HD MP4 Video for Instagram Story / WhatsApp,
/// plus transparent PNG Sticker & OS Share Sheet.
Future<void> showShareModal(
  BuildContext context, {
  required String songLabel,
  required VoidCallback onInstagramVideo,
  required VoidCallback onInstagramStory,
  required VoidCallback onWhatsAppVideo,
  required VoidCallback onWhatsApp,
  required VoidCallback onSystemShare,
  required VoidCallback onCopySticker,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) => _ModalFrame(
      title: 'Paylaş',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FormatOptionCard(
            icon: Icons.videocam_rounded,
            title: 'Instagram Hikaye — Akan Sözlü Video',
            subtitle: '1080×1920 Full HD MP4 • Müzik için “$songLabel” kopyalanır',
            primary: true,
            trailingIcon: Icons.chevron_right_rounded,
            onTap: () {
              Navigator.of(ctx).pop();
              onInstagramVideo();
            },
          ),
          const SizedBox(height: 10),
          _FormatOptionCard(
            icon: Icons.auto_awesome_rounded,
            title: 'Instagram Hikaye — Şeffaf Sticker (PNG)',
            subtitle: 'Sabit şeffaf jöle sticker olarak aç',
            trailingIcon: Icons.chevron_right_rounded,
            onTap: () {
              Navigator.of(ctx).pop();
              onInstagramStory();
            },
          ),
          const SizedBox(height: 10),
          _FormatOptionCard(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'WhatsApp — Akan Sözlü Video (MP4)',
            subtitle: '1080p MP4 ile direkt WhatsApp Durum/Sohbet aç',
            trailingIcon: Icons.chevron_right_rounded,
            onTap: () {
              Navigator.of(ctx).pop();
              onWhatsAppVideo();
            },
          ),
          const SizedBox(height: 10),
          _SecondaryModalButton(
            label: 'WhatsApp — Şeffaf PNG Sticker',
            onTap: () {
              Navigator.of(ctx).pop();
              onWhatsApp();
            },
          ),
          const SizedBox(height: 8),
          _SecondaryModalButton(
            label: 'Diğer Uygulamalar (Sistem Paylaşım Menüsü)',
            onTap: () {
              Navigator.of(ctx).pop();
              onSystemShare();
            },
          ),
          const SizedBox(height: 8),
          _SecondaryModalButton(
            label: 'Panoya Sticker Kopyala',
            onTap: () {
              Navigator.of(ctx).pop();
              onCopySticker();
            },
          ),
        ],
      ),
    ),
  );
}

class _ModalFrame extends StatelessWidget {
  const _ModalFrame({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        heightFactor: 1,
        child: SingleChildScrollView(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 430),
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.panel,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: AppColors.borderStrong),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    const Spacer(),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(color: Color(0x0FFFFFFF), shape: BoxShape.circle),
                        child: const Icon(Icons.close_rounded, size: 17, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrimaryModalButton extends StatelessWidget {
  const _PrimaryModalButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFE4E4E7),
          foregroundColor: const Color(0xFF09090B),
          padding: const EdgeInsets.symmetric(vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _SecondaryModalButton extends StatelessWidget {
  const _SecondaryModalButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0x0FFFFFFF),
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.border),
          padding: const EdgeInsets.symmetric(vertical: 11),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.label, required this.onTap, this.danger = false});
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: danger ? const Color(0x40F87171) : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: danger ? AppColors.danger : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
