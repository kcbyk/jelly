import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

@immutable
class ITunesTrack {
  const ITunesTrack({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.album,
    required this.artworkUrl,
    required this.thumbnailUrl,
    required this.duration,
    this.previewUrl = '',
  });

  final int trackId;
  final String title;
  final String artist;
  final String album;

  /// Upgraded 600x600 artwork for sharp album covers.
  final String artworkUrl;

  /// Original small artwork for list thumbnails.
  final String thumbnailUrl;
  final Duration duration;

  /// 30-second AAC/M4A audio preview URL from iTunes.
  final String previewUrl;

  factory ITunesTrack.fromJson(Map<String, dynamic> json) {
    final thumb = (json['artworkUrl100'] as String?) ?? (json['artworkUrl60'] as String?) ?? '';
    return ITunesTrack(
      trackId: (json['trackId'] as num?)?.toInt() ?? 0,
      title: (json['trackName'] as String?) ?? 'Bilinmeyen Şarkı',
      artist: (json['artistName'] as String?) ?? 'Bilinmeyen Sanatçı',
      album: (json['collectionName'] as String?) ?? '',
      artworkUrl: ITunesService.upgradeArtwork(thumb),
      thumbnailUrl: thumb,
      duration: Duration(milliseconds: (json['trackTimeMillis'] as num?)?.toInt() ?? 0),
      previewUrl: (json['previewUrl'] as String?) ?? '',
    );
  }
}

class ITunesException implements Exception {
  const ITunesException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Free, keyless iTunes Search API client configured for the Turkish catalog (`country=TR`).
class ITunesService {
  ITunesService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _host = 'itunes.apple.com';
  static const _timeout = Duration(seconds: 12);

  /// `.../100x100bb.jpg` → `.../600x600bb.jpg` (also handles 60x60 thumbs).
  static String upgradeArtwork(String url) {
    if (url.isEmpty) return url;
    return url.replaceFirst(RegExp(r'\d+x\d+bb'), '600x600bb');
  }

  Future<List<ITunesTrack>> searchSongs(
    String query, {
    int limit = 20,
    String country = 'TR',
  }) async {
    final term = query.trim();
    if (term.isEmpty) return const [];

    final uri = Uri.https(_host, '/search', {
      'term': term,
      'country': country,
      'media': 'music',
      'entity': 'song',
      'lang': 'tr_tr',
      'limit': '$limit',
    });

    final http.Response res;
    try {
      res = await _client.get(uri).timeout(_timeout);
    } catch (_) {
      throw const ITunesException('Bağlantı hatası. İnternetini kontrol et.');
    }
    if (res.statusCode != 200) {
      throw ITunesException('iTunes yanıt vermedi (${res.statusCode}).');
    }

    final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final results = (body['results'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((j) => j['kind'] == null || j['kind'] == 'song')
        .map(ITunesTrack.fromJson)
        .where((t) => t.artworkUrl.isNotEmpty)
        .toList(growable: false);
    return results;
  }

  /// Fetches real popular Turkish tracks on initial open (no fake placeholder songs).
  Future<List<ITunesTrack>> fetchPopularTurkey({int limit = 25}) =>
      searchSongs('türkçe hit 2024', limit: limit, country: 'TR');

  void dispose() => _client.close();
}
