import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

@immutable
class LyricLine {
  const LyricLine({required this.text, this.time});
  final String text;
  final Duration? time;
}

/// Free, keyless LRCLIB lyrics client (`https://lrclib.net`).
class LyricsService {
  LyricsService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const _host = 'lrclib.net';
  static const _timeout = Duration(seconds: 10);

  /// Fetches synced (preferred) or plain lyrics for [title] + [artist].
  Future<List<LyricLine>> fetchLyrics(String title, String artist) async {
    final q = '${title.trim()} ${artist.trim()}'.trim();
    if (q.isEmpty) return const [];

    final uri = Uri.https(_host, '/api/search', {'q': q});
    try {
      final res = await _client.get(uri).timeout(_timeout);
      if (res.statusCode != 200) return const [];
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! List || decoded.isEmpty) return const [];

      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final synced = item['syncedLyrics'] as String?;
        if (synced != null && synced.trim().isNotEmpty) {
          final parsed = parseLrc(synced);
          if (parsed.isNotEmpty) return parsed;
        }
        final plain = item['plainLyrics'] as String?;
        if (plain != null && plain.trim().isNotEmpty) {
          final parsed = parsePlain(plain);
          if (parsed.isNotEmpty) return parsed;
        }
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  static List<LyricLine> parseLrc(String lrc) {
    final re = RegExp(r'^\[(\d+):(\d+)(?:\.(\d+))?\]\s*(.*)$');
    final out = <LyricLine>[];
    for (final raw in lrc.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty) continue;
      final m = re.firstMatch(line);
      if (m != null) {
        final mins = int.tryParse(m.group(1) ?? '0') ?? 0;
        final secs = int.tryParse(m.group(2) ?? '0') ?? 0;
        final text = (m.group(4) ?? '').trim();
        if (text.isNotEmpty) {
          out.add(LyricLine(
            text: text,
            time: Duration(minutes: mins, seconds: secs),
          ));
        }
      }
    }
    return out;
  }

  static List<LyricLine> parsePlain(String text) {
    return text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => LyricLine(text: l))
        .toList(growable: false);
  }

  void dispose() => _client.close();
}
