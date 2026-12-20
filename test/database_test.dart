import 'package:eclipse_box/core/database/app_database.dart';
import 'package:eclipse_box/core/models/library_models.dart';
import 'package:eclipse_box/core/models/media_models.dart';
import 'package:eclipse_box/core/models/repository_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    db = AppDatabase(customPath: inMemoryDatabasePath);
    await db.open();
  });

  tearDown(() async {
    await db.close();
  });

  test('starts completely empty with no bundled repositories or media', () async {
    expect(await db.getRepositories(), isEmpty);
    expect(await db.getMyList(), isEmpty);
    expect(await db.getContinueWatching(), isEmpty);
    expect(await db.getHistory(), isEmpty);
  });

  test('persists, toggles, and deletes repositories', () async {
    final repo = RepositoryConfig(
      id: 'org.example.addon',
      name: 'Example Addon',
      url: 'https://example.com/manifest.json',
      kind: RepositoryKind.stremioManifest,
      description: 'Test addon',
      version: '1.2.0',
      enabled: true,
      addedAt: DateTime(2026, 12, 20),
    );

    await db.upsertRepository(repo);
    var repos = await db.getRepositories();
    expect(repos, hasLength(1));
    expect(repos.first.name, 'Example Addon');
    expect(repos.first.enabled, isTrue);

    await db.setRepositoryEnabled(repo.id, false);
    repos = await db.getRepositories();
    expect(repos.first.enabled, isFalse);

    await db.deleteRepository(repo.id);
    expect(await db.getRepositories(), isEmpty);
  });

  test('manages My List bookmarks accurately', () async {
    const item = MediaItem(
      id: 'tt2861424',
      sourceId: 'cinemeta',
      title: 'Rick and Morty',
      type: MediaType.series,
      rawType: 'series',
      posterShape: 'poster',
      year: '2013',
      rating: 9.1,
      genres: ['Animação', 'Ficção científica'],
    );

    expect(await db.isInMyList(item.id), isFalse);
    await db.addToMyList(item);
    expect(await db.isInMyList(item.id), isTrue);

    final list = await db.getMyList();
    expect(list, hasLength(1));
    expect(list.first.title, 'Rick and Morty');
    expect(list.first.rawType, 'series');
    expect(list.first.posterShape, 'poster');
    expect(list.first.genres, ['Animação', 'Ficção científica']);

    await db.removeFromMyList(item.id);
    expect(await db.isInMyList(item.id), isFalse);
  });

  test('tracks Continue Watching progress and deduplicates History', () async {
    final progress1 = WatchProgress(
      key: WatchProgress.buildKey('tt2861424', episodeId: 'tt2861424:1:1'),
      mediaId: 'tt2861424',
      episodeId: 'tt2861424:1:1',
      sourceId: 'cinemeta',
      mediaType: MediaType.series,
      title: 'Rick and Morty',
      subtitle: 'T1:E1 • Pilot',
      positionSeconds: 600,
      durationSeconds: 1320,
      streamUrl: 'https://example.com/s1e1.m3u8',
      updatedAt: DateTime(2026, 12, 20, 18, 0),
    );

    await db.upsertWatchProgress(progress1);
    await db.logHistory(progress1);

    final saved = await db.getProgressFor('tt2861424', episodeId: 'tt2861424:1:1');
    expect(saved, isNotNull);
    expect(saved!.positionSeconds, 600);
    expect(saved.progressRatio, closeTo(600 / 1320, 0.001));

    // Update progress on same episode — history should deduplicate
    final progress2 = WatchProgress(
      key: progress1.key,
      mediaId: progress1.mediaId,
      episodeId: progress1.episodeId,
      sourceId: progress1.sourceId,
      mediaType: progress1.mediaType,
      title: progress1.title,
      subtitle: progress1.subtitle,
      positionSeconds: 950,
      durationSeconds: 1320,
      streamUrl: progress1.streamUrl,
      updatedAt: DateTime(2026, 12, 20, 18, 10),
    );
    await db.upsertWatchProgress(progress2);
    await db.logHistory(progress2);

    final history = await db.getHistory();
    expect(history, hasLength(1));
    expect(history.first.positionSeconds, 950);

    await db.clearHistory();
    expect(await db.getHistory(), isEmpty);
  });

  test('persists and loads AppSettings', () async {
    const custom = AppSettings(
      hardwareAcceleration: false,
      preferredLanguage: 'en',
      subtitleSize: 26.0,
      autoNextEpisode: false,
    );
    await db.saveSettings(custom);
    final loaded = await db.getSettings();
    expect(loaded.hardwareAcceleration, isFalse);
    expect(loaded.preferredLanguage, 'en');
    expect(loaded.subtitleSize, 26.0);
    expect(loaded.autoNextEpisode, isFalse);
  });
}
