import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/library_models.dart';
import '../models/media_models.dart';
import '../models/repository_models.dart';

class AppDatabase {
  AppDatabase({this.customPath});

  final String? customPath;
  Database? _db;

  static bool _ffiInitialized = false;

  static void _ensureFfiInitialized() {
    if (_ffiInitialized) return;
    if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    _ffiInitialized = true;
  }

  Future<Database> open() async {
    if (_db != null && _db!.isOpen) return _db!;
    _ensureFfiInitialized();

    final String dbPath;
    if (customPath != null) {
      dbPath = customPath!;
    } else {
      final dir = await getApplicationSupportDirectory();
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
      dbPath = p.join(dir.path, 'eclipse_box.db');
    }

    _db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE repositories (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              url TEXT NOT NULL,
              kind TEXT NOT NULL,
              description TEXT NOT NULL,
              icon_url TEXT,
              version TEXT NOT NULL,
              enabled INTEGER NOT NULL DEFAULT 1,
              plugins_json TEXT NOT NULL DEFAULT '[]',
              manifest_json TEXT NOT NULL DEFAULT '',
              added_at INTEGER NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE my_list (
              media_id TEXT PRIMARY KEY,
              source_id TEXT NOT NULL,
              media_type TEXT NOT NULL,
              raw_type TEXT,
              poster_shape TEXT,
              title TEXT NOT NULL,
              poster_url TEXT,
              backdrop_url TEXT,
              overview TEXT NOT NULL,
              year TEXT,
              rating REAL,
              genres_json TEXT NOT NULL DEFAULT '[]',
              runtime TEXT,
              added_at INTEGER NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE watch_progress (
              key TEXT PRIMARY KEY,
              media_id TEXT NOT NULL,
              episode_id TEXT,
              source_id TEXT NOT NULL,
              media_type TEXT NOT NULL,
              raw_type TEXT,
              poster_shape TEXT,
              title TEXT NOT NULL,
              subtitle TEXT NOT NULL DEFAULT '',
              poster_url TEXT,
              backdrop_url TEXT,
              position_sec INTEGER NOT NULL DEFAULT 0,
              duration_sec INTEGER NOT NULL DEFAULT 0,
              stream_url TEXT,
              updated_at INTEGER NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE watch_history (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              media_id TEXT NOT NULL,
              episode_id TEXT,
              source_id TEXT NOT NULL,
              media_type TEXT NOT NULL,
              raw_type TEXT,
              poster_shape TEXT,
              title TEXT NOT NULL,
              subtitle TEXT NOT NULL DEFAULT '',
              poster_url TEXT,
              backdrop_url TEXT,
              position_sec INTEGER NOT NULL DEFAULT 0,
              duration_sec INTEGER NOT NULL DEFAULT 0,
              watched_at INTEGER NOT NULL
            )
          ''');

          await db.execute('''
            CREATE TABLE app_settings (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            const statements = [
              'ALTER TABLE my_list ADD COLUMN raw_type TEXT',
              'ALTER TABLE my_list ADD COLUMN poster_shape TEXT',
              'ALTER TABLE watch_progress ADD COLUMN raw_type TEXT',
              'ALTER TABLE watch_progress ADD COLUMN poster_shape TEXT',
              'ALTER TABLE watch_history ADD COLUMN raw_type TEXT',
              'ALTER TABLE watch_history ADD COLUMN poster_shape TEXT',
            ];
            for (final sql in statements) {
              try {
                await db.execute(sql);
              } catch (_) {}
            }
          }
        },
      ),
    );

    return _db!;
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  // ---------------- Repositories ----------------

  Future<List<RepositoryConfig>> getRepositories() async {
    final db = await open();
    final rows = await db.query('repositories', orderBy: 'added_at DESC');
    return rows.map(_mapRowToRepository).toList();
  }

  Future<void> upsertRepository(RepositoryConfig repo) async {
    final db = await open();
    await db.insert('repositories', {
      'id': repo.id,
      'name': repo.name,
      'url': repo.url,
      'kind': repo.kind.name,
      'description': repo.description,
      'icon_url': repo.iconUrl,
      'version': repo.version,
      'enabled': repo.enabled ? 1 : 0,
      'plugins_json': repo.encodePluginsJson(),
      'manifest_json': repo.manifestJson,
      'added_at': repo.addedAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> setRepositoryEnabled(String id, bool enabled) async {
    final db = await open();
    await db.update(
      'repositories',
      {'enabled': enabled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteRepository(String id) async {
    final db = await open();
    await db.delete('repositories', where: 'id = ?', whereArgs: [id]);
  }

  RepositoryConfig _mapRowToRepository(Map<String, Object?> row) {
    return RepositoryConfig(
      id: (row['id'] ?? '').toString(),
      name: (row['name'] ?? '').toString(),
      url: (row['url'] ?? '').toString(),
      kind: RepositoryKind.fromString(row['kind']?.toString()),
      description: (row['description'] ?? '').toString(),
      iconUrl: row['icon_url']?.toString(),
      version: (row['version'] ?? '1.0.0').toString(),
      enabled: (row['enabled'] as int? ?? 1) == 1,
      plugins: RepositoryConfig.decodePluginsJson(row['plugins_json']?.toString()),
      manifestJson: (row['manifest_json'] ?? '').toString(),
      addedAt: DateTime.fromMillisecondsSinceEpoch(
        row['added_at'] as int? ?? 0,
      ),
    );
  }

  // ---------------- My List ----------------

  Future<List<MediaItem>> getMyList() async {
    final db = await open();
    final rows = await db.query('my_list', orderBy: 'added_at DESC');
    return rows.map((row) {
      List<String> genres = const [];
      try {
        final decoded = jsonDecode((row['genres_json'] ?? '[]').toString());
        if (decoded is List) {
          genres = decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {}

      return MediaItem(
        id: (row['media_id'] ?? '').toString(),
        sourceId: (row['source_id'] ?? '').toString(),
        type: MediaType.fromString(row['media_type']?.toString()),
        rawType: row['raw_type']?.toString(),
        posterShape: row['poster_shape']?.toString(),
        title: (row['title'] ?? '').toString(),
        posterUrl: row['poster_url']?.toString(),
        backdropUrl: row['backdrop_url']?.toString(),
        overview: (row['overview'] ?? '').toString(),
        year: row['year']?.toString(),
        rating: (row['rating'] as num?)?.toDouble(),
        genres: genres,
        runtime: row['runtime']?.toString(),
      );
    }).toList();
  }

  Future<bool> isInMyList(String mediaId) async {
    final db = await open();
    final rows = await db.query(
      'my_list',
      columns: ['media_id'],
      where: 'media_id = ?',
      whereArgs: [mediaId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> addToMyList(MediaItem item) async {
    final db = await open();
    await db.insert('my_list', {
      'media_id': item.id,
      'source_id': item.sourceId,
      'media_type': item.type.name,
      'raw_type': item.rawType,
      'poster_shape': item.posterShape,
      'title': item.title,
      'poster_url': item.posterUrl,
      'backdrop_url': item.backdropUrl,
      'overview': item.overview,
      'year': item.year,
      'rating': item.rating,
      'genres_json': jsonEncode(item.genres),
      'runtime': item.runtime,
      'added_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removeFromMyList(String mediaId) async {
    final db = await open();
    await db.delete('my_list', where: 'media_id = ?', whereArgs: [mediaId]);
  }

  // ---------------- Watch Progress (Continue Watching) ----------------

  Future<List<WatchProgress>> getContinueWatching() async {
    final db = await open();
    final rows = await db.query(
      'watch_progress',
      orderBy: 'updated_at DESC',
    );
    return rows.map(_mapRowToWatchProgress).toList();
  }

  Future<WatchProgress?> getProgressFor(
    String mediaId, {
    String? episodeId,
  }) async {
    final db = await open();
    final key = WatchProgress.buildKey(mediaId, episodeId: episodeId);
    final rows = await db.query(
      'watch_progress',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapRowToWatchProgress(rows.first);
  }

  Future<void> upsertWatchProgress(WatchProgress progress) async {
    final db = await open();
    await db.insert('watch_progress', {
      'key': progress.key,
      'media_id': progress.mediaId,
      'episode_id': progress.episodeId,
      'source_id': progress.sourceId,
      'media_type': progress.mediaType.name,
      'raw_type': progress.rawType,
      'poster_shape': progress.posterShape,
      'title': progress.title,
      'subtitle': progress.subtitle,
      'poster_url': progress.posterUrl,
      'backdrop_url': progress.backdropUrl,
      'position_sec': progress.positionSeconds,
      'duration_sec': progress.durationSeconds,
      'stream_url': progress.streamUrl,
      'updated_at': progress.updatedAt.millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> removeContinueWatching(String key) async {
    final db = await open();
    await db.delete('watch_progress', where: 'key = ?', whereArgs: [key]);
  }

  WatchProgress _mapRowToWatchProgress(Map<String, Object?> row) {
    return WatchProgress(
      key: (row['key'] ?? '').toString(),
      mediaId: (row['media_id'] ?? '').toString(),
      episodeId: row['episode_id']?.toString(),
      sourceId: (row['source_id'] ?? '').toString(),
      mediaType: MediaType.fromString(row['media_type']?.toString()),
      rawType: row['raw_type']?.toString(),
      posterShape: row['poster_shape']?.toString(),
      title: (row['title'] ?? '').toString(),
      subtitle: (row['subtitle'] ?? '').toString(),
      posterUrl: row['poster_url']?.toString(),
      backdropUrl: row['backdrop_url']?.toString(),
      positionSeconds: row['position_sec'] as int? ?? 0,
      durationSeconds: row['duration_sec'] as int? ?? 0,
      streamUrl: row['stream_url']?.toString(),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        row['updated_at'] as int? ?? 0,
      ),
    );
  }

  // ---------------- Watch History ----------------

  Future<List<HistoryEntry>> getHistory({int limit = 100}) async {
    final db = await open();
    final rows = await db.query(
      'watch_history',
      orderBy: 'watched_at DESC',
      limit: limit,
    );
    return rows.map((row) {
      return HistoryEntry(
        id: row['id'] as int? ?? 0,
        mediaId: (row['media_id'] ?? '').toString(),
        episodeId: row['episode_id']?.toString(),
        sourceId: (row['source_id'] ?? '').toString(),
        mediaType: MediaType.fromString(row['media_type']?.toString()),
        rawType: row['raw_type']?.toString(),
        posterShape: row['poster_shape']?.toString(),
        title: (row['title'] ?? '').toString(),
        subtitle: (row['subtitle'] ?? '').toString(),
        posterUrl: row['poster_url']?.toString(),
        backdropUrl: row['backdrop_url']?.toString(),
        positionSeconds: row['position_sec'] as int? ?? 0,
        durationSeconds: row['duration_sec'] as int? ?? 0,
        watchedAt: DateTime.fromMillisecondsSinceEpoch(
          row['watched_at'] as int? ?? 0,
        ),
      );
    }).toList();
  }

  Future<void> logHistory(WatchProgress progress) async {
    final db = await open();
    await db.delete(
      'watch_history',
      where: progress.episodeId == null
          ? 'media_id = ? AND episode_id IS NULL'
          : 'media_id = ? AND episode_id = ?',
      whereArgs: progress.episodeId == null
          ? [progress.mediaId]
          : [progress.mediaId, progress.episodeId],
    );

    await db.insert('watch_history', {
      'media_id': progress.mediaId,
      'episode_id': progress.episodeId,
      'source_id': progress.sourceId,
      'media_type': progress.mediaType.name,
      'raw_type': progress.rawType,
      'poster_shape': progress.posterShape,
      'title': progress.title,
      'subtitle': progress.subtitle,
      'poster_url': progress.posterUrl,
      'backdrop_url': progress.backdropUrl,
      'position_sec': progress.positionSeconds,
      'duration_sec': progress.durationSeconds,
      'watched_at': progress.updatedAt.millisecondsSinceEpoch,
    });
  }

  Future<void> deleteHistoryEntry(int id) async {
    final db = await open();
    await db.delete('watch_history', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearHistory() async {
    final db = await open();
    await db.delete('watch_history');
  }

  Future<void> clearAllUserData() async {
    final db = await open();
    await db.delete('my_list');
    await db.delete('watch_progress');
    await db.delete('watch_history');
  }

  // ---------------- App Settings ----------------

  Future<AppSettings> getSettings() async {
    final db = await open();
    final rows = await db.query('app_settings');
    final map = <String, String>{};
    for (final row in rows) {
      map[(row['key'] ?? '').toString()] = (row['value'] ?? '').toString();
    }
    return AppSettings(
      hardwareAcceleration: map['hardware_acceleration'] != 'false',
      preferredLanguage: map['preferred_language'] ?? 'pt-BR',
      subtitleSize: double.tryParse(map['subtitle_size'] ?? '') ?? 20.0,
      autoNextEpisode: map['auto_next_episode'] != 'false',
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    final db = await open();
    final entries = <String, String>{
      'hardware_acceleration': settings.hardwareAcceleration.toString(),
      'preferred_language': settings.preferredLanguage,
      'subtitle_size': settings.subtitleSize.toStringAsFixed(1),
      'auto_next_episode': settings.autoNextEpisode.toString(),
    };
    final batch = db.batch();
    for (final e in entries.entries) {
      batch.insert('app_settings', {
        'key': e.key,
        'value': e.value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }
}
