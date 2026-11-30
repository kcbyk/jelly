import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../services/itunes_service.dart';
import '../../services/media_picker_service.dart';
import '../../widgets/glass_widgets.dart';
import 'editor_state.dart';
import 'song_search_controller.dart';

/// Full-screen #000000 Song Search Overlay backed 100% by real iTunes Search API
/// (`country=TR`) — automatically loads real Turkish hits on open.
Future<void> showSongSearchOverlay(BuildContext context) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: const Duration(milliseconds: 200),
      reverseTransitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (_, _, _) => const _SongSearchOverlay(),
      transitionsBuilder: (_, anim, _, child) => FadeTransition(opacity: anim, child: child),
    ),
  );
}

class _SongSearchOverlay extends StatefulWidget {
  const _SongSearchOverlay();

  @override
  State<_SongSearchOverlay> createState() => _SongSearchOverlayState();
}

class _SongSearchOverlayState extends State<_SongSearchOverlay> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  final _picker = MediaPickerService();

  static const _quickQueries = <String>[
    'Heijan',
    'Semicenk',
    'Blok3',
    'Lvbel C5',
    'Sezen Aksu',
    'Mabel Matiz',
    'Simge',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SongSearchController>().ensureFeaturedLoaded();
    });
  }

  void _runQuickQuery(String q) {
    _ctrl.text = q;
    _ctrl.selection = TextSelection.collapsed(offset: q.length);
    setState(() {});
    context.read<SongSearchController>().search(q);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    try {
      final bytes = await _picker.pickAlbumCover();
      if (bytes == null || !mounted) return;
      context.read<EditorState>().setCustomArt(bytes);
      Navigator.of(context).pop();
      showJellyToast(context, 'Albüm kapağı güncellendi');
    } catch (e) {
      if (mounted) showJellyToast(context, 'Kapak seçilemedi: $e', success: false);
    }
  }

  Future<void> _selectITunes(ITunesTrack t) async {
    final editor = context.read<EditorState>();
    editor.applyTrack(t);
    Navigator.of(context).pop();
    showJellyToast(context, '“${t.title}” seçildi');
    try {
      await precacheImage(NetworkImage(t.artworkUrl), context);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final search = context.watch<SongSearchController>();
    final editor = context.watch<EditorState>();
    final hasQuery = _ctrl.text.trim().length >= 2;
    final tracks = hasQuery ? search.results : search.featured;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _CircleCloseButton(onTap: () => Navigator.of(context).pop()),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0C0C0E),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.search_rounded, size: 19, color: AppColors.textSecondary),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _ctrl,
                                  focusNode: _focus,
                                  textInputAction: TextInputAction.search,
                                  onChanged: (v) {
                                    setState(() {});
                                    search.onQueryChanged(v);
                                  },
                                  onSubmitted: search.search,
                                  style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
                                  decoration: const InputDecoration(
                                    hintText: 'Şarkı veya sanatçı ara...',
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              if (_ctrl.text.isNotEmpty)
                                GestureDetector(
                                  onTap: () {
                                    _ctrl.clear();
                                    search.clear();
                                    setState(() {});
                                  },
                                  child: const Icon(Icons.close_rounded, size: 18, color: AppColors.textSecondary),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 32,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _quickQueries.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 6),
                      itemBuilder: (_, i) {
                        final tag = _quickQueries[i];
                        return InkWell(
                          onTap: () => _runQuickQuery(tag),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.panel,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Text(
                              tag,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Text(
                        hasQuery ? 'Arama Sonuçları' : 'Popüler Türkçe Şarkılar',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Text(
                        '${tracks.length} şarkı',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: _pickCover,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.panel,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Text('+ Kapak Seç',
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (search.loading)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: LinearProgressIndicator(minHeight: 2, color: Color(0xFFA1A1AA)),
                    ),
                  Expanded(
                    child: tracks.isEmpty
                        ? Center(
                            child: search.loading
                                ? const Text('Gerçek şarkılar yükleniyor...',
                                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5))
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        search.error ?? 'Aramanla eşleşen şarkı bulunamadı.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
                                      ),
                                      const SizedBox(height: 10),
                                      OutlinedButton(
                                        onPressed: () => hasQuery
                                            ? search.search(_ctrl.text)
                                            : search.ensureFeaturedLoaded(),
                                        child: const Text('Tekrar Dene'),
                                      ),
                                    ],
                                  ),
                          )
                        : ListView.builder(
                            itemCount: tracks.length,
                            itemBuilder: (_, i) {
                              final t = tracks[i];
                              return _SongRow(
                                title: t.title,
                                artist: t.artist,
                                duration: formatDuration(t.duration),
                                active: editor.title == t.title && editor.artist == t.artist,
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.network(
                                    t.thumbnailUrl,
                                    width: 52,
                                    height: 52,
                                    fit: BoxFit.cover,
                                    filterQuality: FilterQuality.medium,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 52,
                                      height: 52,
                                      color: AppColors.panelHigh,
                                      child: const Icon(Icons.music_note_rounded, color: Colors.white54),
                                    ),
                                  ),
                                ),
                                onTap: () => _selectITunes(t),
                              );
                            },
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

class _CircleCloseButton extends StatelessWidget {
  const _CircleCloseButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xD918181B),
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: const Icon(Icons.close_rounded, size: 20, color: AppColors.textPrimary),
      ),
    );
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.title,
    required this.artist,
    required this.duration,
    required this.active,
    required this.leading,
    required this.onTap,
  });

  final String title;
  final String artist;
  final String duration;
  final bool active;
  final Widget leading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
        decoration: BoxDecoration(
          color: active ? const Color(0x17FFFFFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(duration, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(width: 12),
            Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(color: Color(0x14FFFFFF), shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, size: 18, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
