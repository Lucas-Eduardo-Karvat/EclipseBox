import 'dart:convert';

import 'package:eclipse_box/core/database/app_database.dart';
import 'package:eclipse_box/core/models/library_models.dart';
import 'package:eclipse_box/core/models/media_models.dart';
import 'package:eclipse_box/core/models/repository_models.dart';
import 'package:eclipse_box/core/widgets/media_poster_card.dart';
import 'package:eclipse_box/main.dart';
import 'package:eclipse_box/services/js_plugin_engine.dart';
import 'package:eclipse_box/services/repository_aggregator.dart';
import 'package:eclipse_box/services/stremio_client.dart';
import 'package:eclipse_box/state/app_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _NoOpJsEvaluator implements JsEvaluator {
  @override
  Future<String> evaluate(String scriptCode, String expression) async => '[]';

  @override
  void dispose() {}
}

class _MemoryAppDatabase extends AppDatabase {
  final Map<String, RepositoryConfig> _repos = {};
  final Map<String, MediaItem> _myList = {};
  final Map<String, WatchProgress> _progress = {};
  final List<HistoryEntry> _history = [];
  AppSettings _settings = const AppSettings();
  int _nextHistoryId = 1;

  @override
  Future<Database> open() async => throw UnimplementedError('Memory mock');

  @override
  Future<void> close() async {}

  @override
  Future<List<RepositoryConfig>> getRepositories() async =>
      _repos.values.toList();

  @override
  Future<void> upsertRepository(RepositoryConfig repo) async =>
      _repos[repo.id] = repo;

  @override
  Future<void> setRepositoryEnabled(String id, bool enabled) async {
    final existing = _repos[id];
    if (existing != null) _repos[id] = existing.copyWith(enabled: enabled);
  }

  @override
  Future<void> deleteRepository(String id) async => _repos.remove(id);

  @override
  Future<List<MediaItem>> getMyList() async => _myList.values.toList();

  @override
  Future<bool> isInMyList(String mediaId) async => _myList.containsKey(mediaId);

  @override
  Future<void> addToMyList(MediaItem item) async => _myList[item.id] = item;

  @override
  Future<void> removeFromMyList(String mediaId) async => _myList.remove(mediaId);

  @override
  Future<List<WatchProgress>> getContinueWatching() async =>
      _progress.values.toList();

  @override
  Future<WatchProgress?> getProgressFor(String mediaId, {String? episodeId}) async =>
      _progress[WatchProgress.buildKey(mediaId, episodeId: episodeId)];

  @override
  Future<void> upsertWatchProgress(WatchProgress progress) async =>
      _progress[progress.key] = progress;

  @override
  Future<void> removeContinueWatching(String key) async => _progress.remove(key);

  @override
  Future<List<HistoryEntry>> getHistory({int limit = 100}) async =>
      List.unmodifiable(_history);

  @override
  Future<void> logHistory(WatchProgress progress) async {
    _history.removeWhere(
      (e) => e.mediaId == progress.mediaId && e.episodeId == progress.episodeId,
    );
    _history.insert(
      0,
      HistoryEntry(
        id: _nextHistoryId++,
        mediaId: progress.mediaId,
        episodeId: progress.episodeId,
        sourceId: progress.sourceId,
        mediaType: progress.mediaType,
        rawType: progress.rawType,
        posterShape: progress.posterShape,
        title: progress.title,
        subtitle: progress.subtitle,
        posterUrl: progress.posterUrl,
        backdropUrl: progress.backdropUrl,
        positionSeconds: progress.positionSeconds,
        durationSeconds: progress.durationSeconds,
        watchedAt: progress.updatedAt,
      ),
    );
  }

  @override
  Future<void> deleteHistoryEntry(int id) async =>
      _history.removeWhere((e) => e.id == id);

  @override
  Future<void> clearHistory() async => _history.clear();

  @override
  Future<void> clearAllUserData() async {
    _myList.clear();
    _progress.clear();
    _history.clear();
  }

  @override
  Future<AppSettings> getSettings() async => _settings;

  @override
  Future<void> saveSettings(AppSettings settings) async => _settings = settings;
}

class _TestAppController extends AppController {
  _TestAppController({
    required super.database,
    required super.aggregator,
  });

  @override
  Future<void> initialize() async {
    await refreshHome();
  }
}

void main() {
  testWidgets('EclipseBox Netflix top bar, adding repo via URL, My List, and floating Details modal', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mockHttp = MockClient((request) async {
      http.Response jsonOk(Object data) => http.Response(
        jsonEncode(data),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      final path = request.url.path;
      if (path.endsWith('/manifest.json')) {
        return jsonOk({
          'id': 'org.eclipse.demo',
          'name': 'Demo Catalog',
          'version': '1.0.0',
          'types': ['series'],
          'resources': ['catalog', 'meta', 'stream'],
          'catalogs': [
            {
              'type': 'series',
              'id': 'featured',
              'name': 'Em Alta',
              'extra': [
                {'name': 'search', 'isRequired': false},
              ],
            },
          ],
        });
      }
      if (path.endsWith('/catalog/series/featured.json')) {
        return jsonOk({
          'metas': [
            {
              'id': 'demo:rm',
              'type': 'series',
              'name': 'Rick and Morty',
              'releaseInfo': '2013',
              'imdbRating': '9.1',
              'description': 'Aventuras interdimensionais.',
            },
          ],
        });
      }
      if (path.endsWith('/meta/series/demo%3Arm.json') ||
          path.endsWith('/meta/series/demo:rm.json')) {
        return jsonOk({
          'meta': {
            'id': 'demo:rm',
            'type': 'series',
            'name': 'Rick and Morty',
            'description': 'Aventuras interdimensionais.',
            'videos': [
              {
                'id': 'demo:rm:1:1',
                'season': 1,
                'episode': 1,
                'title': 'Pilot',
                'overview': 'Primeiro episódio.',
              },
            ],
          },
        });
      }
      return jsonOk({});
    });

    final db = _MemoryAppDatabase();
    final aggregator = RepositoryAggregator(
      stremioClient: StremioClient(httpClient: mockHttp),
      jsPluginEngine: JsPluginEngine(
        httpClient: mockHttp,
        evaluator: _NoOpJsEvaluator(),
      ),
    );
    final controller = _TestAppController(database: db, aggregator: aggregator);
    await controller.initialize();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      EclipseBoxApp(
        controller: controller,
        showSplashAnimation: false,
      ),
    );
    await tester.pump();

    // 1. Starts empty with minimalist Eclipse Horizon welcome hero
    expect(find.text('Seu cinema modular começa aqui'), findsOneWidget);
    expect(find.text('Adicionar Primeiro Repositório'), findsOneWidget);

    // 2. Navigate to Repositories tab via Netflix top bar and add a Stremio manifest URL
    await tester.tap(find.byKey(const Key('nav_repositories')));
    await tester.pump();
    expect(find.text('Repositórios & Extensões'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('repo_url_input')),
      'https://demo.example.com/manifest.json',
    );
    await tester.tap(find.byKey(const Key('add_repo_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('Demo Catalog'), findsOneWidget);

    // 3. Return to Home — Netflix Hero Billboard & Carousel must render
    await tester.tap(find.byKey(const Key('nav_home')));
    await tester.pump();
    expect(find.text('Rick and Morty'), findsWidgets);

    // 4. Add featured item to My List via Hero button and verify Minha Lista tab
    await tester.tap(find.byKey(const Key('hero_mylist_button')));
    await tester.pump();

    await tester.tap(find.byKey(const Key('nav_mylist')));
    await tester.pump();
    expect(find.text('1 salvos'), findsOneWidget);

    // 5. Tap poster card to open floating Netflix Details Modal and verify episodes load
    await tester.tap(find.byType(MediaPosterCard).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Episódios'), findsOneWidget);
    expect(find.text('Pilot'), findsOneWidget);

    // Close modal & check remaining tabs
    await tester.tap(find.byKey(const Key('modal_close_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const Key('nav_history')));
    await tester.pump();
    expect(find.text('Nenhum filme ou episódio assistido ainda.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_settings')));
    await tester.pump();
    expect(find.text('Aceleração por Hardware (GPU)'), findsOneWidget);
  });
}
