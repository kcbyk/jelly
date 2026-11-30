import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../services/itunes_service.dart';

/// Debounced live search over the iTunes Search API.
class SongSearchController extends ChangeNotifier {
  SongSearchController(this._service);

  final ITunesService _service;
  Timer? _debounce;
  int _requestId = 0;

  String _query = '';
  List<ITunesTrack> _results = const [];
  List<ITunesTrack> _featured = const [];
  bool _loading = false;
  bool _loadingFeatured = false;
  String? _error;

  String get query => _query;
  List<ITunesTrack> get results => _results;
  List<ITunesTrack> get featured => _featured;
  bool get loading => _loading || _loadingFeatured;
  String? get error => _error;

  /// Loads real Turkish iTunes songs once and caches them for instant reopen.
  Future<void> ensureFeaturedLoaded() async {
    if (_featured.isNotEmpty || _loadingFeatured) return;
    _loadingFeatured = true;
    _error = null;
    notifyListeners();
    try {
      _featured = await _service.fetchPopularTurkey();
    } on ITunesException catch (e) {
      _error = e.message;
    } finally {
      _loadingFeatured = false;
      notifyListeners();
    }
  }

  void onQueryChanged(String q) {
    _query = q;
    _debounce?.cancel();
    if (q.trim().length < 2) {
      _requestId++;
      _results = const [];
      _loading = false;
      _error = null;
      notifyListeners();
      return;
    }
    _loading = true;
    notifyListeners();
    _debounce = Timer(const Duration(milliseconds: 380), () => search(q));
  }

  Future<void> search(String q) async {
    final id = ++_requestId;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final r = await _service.searchSongs(q);
      if (id != _requestId) return;
      _results = r;
      _error = r.isEmpty ? 'Sonuç bulunamadı.' : null;
    } on ITunesException catch (e) {
      if (id != _requestId) return;
      _error = e.message;
      _results = const [];
    } finally {
      if (id == _requestId) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  void clear() {
    _debounce?.cancel();
    _requestId++;
    _query = '';
    _results = const [];
    _loading = false;
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}
