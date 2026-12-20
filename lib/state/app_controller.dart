import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/database/app_database.dart';
import '../core/models/library_models.dart';
import '../core/models/media_models.dart';
import '../core/models/repository_models.dart';
import '../services/repository_aggregator.dart';

enum AppTab { home, search, myList, history, repositories, settings }

class AppController extends ChangeNotifier {
  AppController({
    required this.database,
    required this.aggregator,
  });

  final AppDatabase database;
  final RepositoryAggregator aggregator;

  AppDatabase get _db => database;
  RepositoryAggregator get _aggregator => aggregator;

  AppTab _currentTab = AppTab.home;
  bool _initialized = false;
  bool _loadingHome = false;
  bool _loadingSearch = false;
  bool _addingRepository = false;
  String? _lastError;

  List<RepositoryConfig> _repositories = const [];
  List<CatalogSection> _catalogSections = const [];
  List<MediaItem> _myList = const [];
  List<WatchProgress> _continueWatching = const [];
  List<HistoryEntry> _history = const [];
  List<MediaItem> _searchResults = const [];
  String _lastSearchQuery = '';
  AppSettings _settings = const AppSettings();

  AppTab get currentTab => _currentTab;
  bool get isInitialized => _initialized;
  bool get isLoadingHome => _loadingHome;
  bool get isLoadingSearch => _loadingSearch;
  bool get isAddingRepository => _addingRepository;
  String? get lastError => _lastError;

  List<RepositoryConfig> get repositories => _repositories;
  List<RepositoryConfig> get activeRepositories =>
      _repositories.where((r) => r.enabled).toList();
  List<CatalogSection> get catalogSections => _catalogSections;
  List<MediaItem> get myList => _myList;
  List<WatchProgress> get continueWatching => _continueWatching;
  List<HistoryEntry> get history => _history;
  List<MediaItem> get searchResults => _searchResults;
  String get lastSearchQuery => _lastSearchQuery;
  AppSettings get settings => _settings;

  MediaItem? get featuredItem {
    for (final section in _catalogSections) {
      for (final item in section.items) {
        if (item.backdropUrl != null || item.posterUrl != null) {
          return item;
        }
      }
    }
    if (_catalogSections.isNotEmpty && _catalogSections.first.items.isNotEmpty) {
      return _catalogSections.first.items.first;
    }
    if (_myList.isNotEmpty) return _myList.first;
    return null;
  }

  void selectTab(AppTab tab) {
    if (_currentTab == tab) return;
    _currentTab = tab;
    notifyListeners();
  }

  Future<void> initialize() async {
    await _db.open();
    await _reloadLocalData();
    _initialized = true;
    notifyListeners();
    if (activeRepositories.isNotEmpty) {
      unawaited(refreshHome());
    }
  }

  Future<void> _reloadLocalData() async {
    _repositories = await _db.getRepositories();
    _myList = await _db.getMyList();
    _continueWatching = await _db.getContinueWatching();
    _history = await _db.getHistory();
    _settings = await _db.getSettings();
  }

  Future<void> refreshHome() async {
    _loadingHome = true;
    _lastError = null;
    notifyListeners();

    try {
      _catalogSections = await _aggregator.fetchHomeCatalogs(_repositories);
    } catch (e) {
      _lastError = 'Não foi possível atualizar os catálogos: $e';
    } finally {
      _loadingHome = false;
      notifyListeners();
    }
  }

  Future<RepositoryConfig> addRepositoryFromUrl(String rawUrl) async {
    _addingRepository = true;
    _lastError = null;
    notifyListeners();

    try {
      final config = await _aggregator.inspectAndInstallUrl(rawUrl);
      await _db.upsertRepository(config);
      _repositories = await _db.getRepositories();
      _addingRepository = false;
      notifyListeners();

      // Fetch catalogs asynchronously so repository addition never blocks the UI
      if (config.hasCatalogs) {
        unawaited(refreshHome());
      }
      return config;
    } catch (e) {
      _addingRepository = false;
      _lastError = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      rethrow;
    }
  }

  Future<void> refreshRepository(RepositoryConfig repo) async {
    try {
      final updated = await _aggregator.inspectAndInstallUrl(repo.url);
      await _db.upsertRepository(
        updated.copyWith(enabled: repo.enabled, addedAt: repo.addedAt),
      );
      _repositories = await _db.getRepositories();
      notifyListeners();
      unawaited(refreshHome());
    } catch (e) {
      _lastError = 'Falha ao atualizar ${repo.name}: $e';
      notifyListeners();
    }
  }

  Future<void> toggleRepository(String id, bool enabled) async {
    await _db.setRepositoryEnabled(id, enabled);
    _repositories = await _db.getRepositories();
    notifyListeners();
    unawaited(refreshHome());
  }

  Future<void> removeRepository(String id) async {
    await _db.deleteRepository(id);
    _repositories = await _db.getRepositories();
    notifyListeners();
    unawaited(refreshHome());
  }

  bool isInMyList(String mediaId) => _myList.any((item) => item.id == mediaId);

  Future<void> toggleMyList(MediaItem item) async {
    if (isInMyList(item.id)) {
      await _db.removeFromMyList(item.id);
    } else {
      await _db.addToMyList(item);
    }
    _myList = await _db.getMyList();
    notifyListeners();
  }

  WatchProgress? progressFor(String mediaId, {String? episodeId}) {
    final key = WatchProgress.buildKey(mediaId, episodeId: episodeId);
    for (final entry in _continueWatching) {
      if (entry.key == key) return entry;
    }
    return null;
  }

  WatchProgress? latestProgressForMedia(String mediaId) {
    for (final entry in _continueWatching) {
      if (entry.mediaId == mediaId) return entry;
    }
    return null;
  }

  Future<void> recordPlaybackProgress({
    required MediaItem item,
    EpisodeItem? episode,
    required int positionSeconds,
    required int durationSeconds,
    String? streamUrl,
  }) async {
    final key = WatchProgress.buildKey(item.id, episodeId: episode?.id);
    final progress = WatchProgress(
      key: key,
      mediaId: item.id,
      episodeId: episode?.id,
      sourceId: item.sourceId,
      mediaType: item.type,
      rawType: item.rawType,
      posterShape: item.posterShape,
      title: item.title,
      subtitle: episode?.displaySubtitle ?? '',
      posterUrl: item.posterUrl,
      backdropUrl: episode?.thumbnailUrl ?? item.backdropUrl,
      positionSeconds: positionSeconds,
      durationSeconds: durationSeconds,
      streamUrl: streamUrl,
      updatedAt: DateTime.now(),
    );

    if (durationSeconds > 0 && item.type != MediaType.live) {
      await _db.upsertWatchProgress(progress);
      _continueWatching = await _db.getContinueWatching();
    }
    await _db.logHistory(progress);
    _history = await _db.getHistory();
    notifyListeners();
  }

  Future<void> removeContinueWatching(String key) async {
    await _db.removeContinueWatching(key);
    _continueWatching = await _db.getContinueWatching();
    notifyListeners();
  }

  Future<void> removeHistoryEntry(int id) async {
    await _db.deleteHistoryEntry(id);
    _history = await _db.getHistory();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    await _db.clearHistory();
    _history = const [];
    notifyListeners();
  }

  Future<void> clearAllUserData() async {
    await _db.clearAllUserData();
    _myList = const [];
    _continueWatching = const [];
    _history = const [];
    notifyListeners();
  }

  Future<void> search(String query) async {
    final trimmed = query.trim();
    _lastSearchQuery = trimmed;
    if (trimmed.isEmpty) {
      _searchResults = const [];
      _loadingSearch = false;
      notifyListeners();
      return;
    }

    _loadingSearch = true;
    notifyListeners();
    try {
      _searchResults = await _aggregator.searchAll(_repositories, trimmed);
    } catch (_) {
      _searchResults = const [];
    } finally {
      _loadingSearch = false;
      notifyListeners();
    }
  }

  Future<MediaItem> loadItemDetails(MediaItem item) async {
    return _aggregator.fetchDetails(_repositories, item);
  }

  Future<List<StreamSource>> loadStreamsFor(
    MediaItem item, {
    EpisodeItem? episode,
  }) async {
    final videoId = episode?.id ?? item.id;
    return _aggregator.fetchStreams(
      _repositories,
      item.type,
      videoId,
      rawType: item.rawType,
    );
  }

  Future<List<SubtitleTrackInfo>> loadSubtitlesFor(
    MediaItem item, {
    EpisodeItem? episode,
  }) async {
    final videoId = episode?.id ?? item.id;
    return _aggregator.fetchSubtitles(
      _repositories,
      item.type,
      videoId,
      rawType: item.rawType,
    );
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    _settings = newSettings;
    await _db.saveSettings(newSettings);
    notifyListeners();
  }

  @override
  void dispose() {
    _aggregator.dispose();
    super.dispose();
  }
}
