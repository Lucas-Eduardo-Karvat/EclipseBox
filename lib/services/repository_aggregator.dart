import '../core/models/media_models.dart';
import '../core/models/repository_models.dart';
import 'js_plugin_engine.dart';
import 'stremio_client.dart';

class RepositoryAggregator {
  RepositoryAggregator({
    StremioClient? stremioClient,
    JsPluginEngine? jsPluginEngine,
  }) : _stremio = stremioClient ?? StremioClient(),
       _jsEngine = jsPluginEngine ?? JsPluginEngine();

  final StremioClient _stremio;
  final JsPluginEngine _jsEngine;

  /// Auto-detects whether [rawUrl] is a Stremio `manifest.json` or a JS plugin repo.
  Future<RepositoryConfig> inspectAndInstallUrl(String rawUrl) async {
    final lower = rawUrl.trim().toLowerCase();
    final looksLikeJs =
        lower.endsWith('.js') ||
        lower.endsWith('repo.json') ||
        lower.endsWith('index.json');

    if (looksLikeJs) {
      try {
        return await _jsEngine.fetchJsRepository(rawUrl);
      } catch (_) {
        return _stremio.fetchManifest(rawUrl);
      }
    }

    try {
      return await _stremio.fetchManifest(rawUrl);
    } catch (_) {
      return _jsEngine.fetchJsRepository(rawUrl);
    }
  }

  Future<List<CatalogSection>> fetchHomeCatalogs(
    List<RepositoryConfig> repositories,
  ) async {
    final active = repositories.where((r) => r.enabled).toList();
    if (active.isEmpty) return const [];

    final futures = active.map((repo) async {
      try {
        if (repo.kind == RepositoryKind.stremioManifest) {
          return await _stremio.fetchCatalogs(repo);
        }
        return await _jsEngine.fetchCatalogs(repo);
      } catch (_) {
        return const <CatalogSection>[];
      }
    });

    final batches = await Future.wait(futures);
    return batches.expand((s) => s).toList();
  }

  Future<List<MediaItem>> searchAll(
    List<RepositoryConfig> repositories,
    String query,
  ) async {
    final active = repositories.where((r) => r.enabled).toList();
    if (active.isEmpty || query.trim().isEmpty) return const [];

    final futures = active.map((repo) async {
      try {
        if (repo.kind == RepositoryKind.stremioManifest) {
          return await _stremio.searchCatalog(repo, query);
        }
        return await _jsEngine.search(repo, query);
      } catch (_) {
        return const <MediaItem>[];
      }
    });

    final batches = await Future.wait(futures);
    final dedup = <String, MediaItem>{};
    for (final item in batches.expand((list) => list)) {
      dedup.putIfAbsent('${item.effectiveStremioType}:${item.id}', () => item);
    }
    return dedup.values.toList();
  }

  Future<MediaItem> fetchDetails(
    List<RepositoryConfig> repositories,
    MediaItem baseItem,
  ) async {
    final active = repositories.where((r) => r.enabled).toList();
    active.sort((a, b) {
      if (a.id == baseItem.sourceId) return -1;
      if (b.id == baseItem.sourceId) return 1;
      return 0;
    });

    for (final repo in active) {
      try {
        final detailed = repo.kind == RepositoryKind.stremioManifest
            ? await _stremio.fetchMeta(
                repo,
                baseItem.type,
                baseItem.id,
                rawType: baseItem.rawType,
              )
            : await _jsEngine.fetchDetail(repo, baseItem.id);
        if (detailed != null) {
          return baseItem.copyWith(
            title: detailed.title.isNotEmpty ? detailed.title : baseItem.title,
            rawType: detailed.rawType ?? baseItem.rawType,
            posterShape: detailed.posterShape ?? baseItem.posterShape,
            posterUrl: detailed.posterUrl ?? baseItem.posterUrl,
            backdropUrl: detailed.backdropUrl ?? baseItem.backdropUrl,
            overview: detailed.overview.isNotEmpty
                ? detailed.overview
                : baseItem.overview,
            year: detailed.year ?? baseItem.year,
            rating: detailed.rating ?? baseItem.rating,
            genres: detailed.genres.isNotEmpty
                ? detailed.genres
                : baseItem.genres,
            runtime: detailed.runtime ?? baseItem.runtime,
            episodes: detailed.episodes.isNotEmpty
                ? detailed.episodes
                : baseItem.episodes,
          );
        }
      } catch (_) {}
    }

    return baseItem;
  }

  Future<List<StreamSource>> fetchStreams(
    List<RepositoryConfig> repositories,
    MediaType type,
    String videoId, {
    String? rawType,
  }) async {
    final active = repositories.where((r) => r.enabled).toList();
    if (active.isEmpty) return const [];

    final futures = active.map((repo) async {
      try {
        if (repo.kind == RepositoryKind.stremioManifest) {
          return await _stremio.fetchStreams(
            repo,
            type,
            videoId,
            rawType: rawType,
          );
        }
        return await _jsEngine.fetchStreams(repo, videoId);
      } catch (_) {
        return const <StreamSource>[];
      }
    });

    final batches = await Future.wait(futures);
    final all = batches.expand((s) => s).toList();
    // Direct playable HTTP/HLS streams first
    all.sort((a, b) {
      if (a.isDirectPlayable && !b.isDirectPlayable) return -1;
      if (!a.isDirectPlayable && b.isDirectPlayable) return 1;
      return 0;
    });
    return all;
  }

  Future<List<SubtitleTrackInfo>> fetchSubtitles(
    List<RepositoryConfig> repositories,
    MediaType type,
    String videoId, {
    String? rawType,
  }) async {
    final active = repositories
        .where((r) => r.enabled && r.kind == RepositoryKind.stremioManifest)
        .toList();
    if (active.isEmpty) return const [];

    final futures = active.map((repo) async {
      try {
        return await _stremio.fetchSubtitles(
          repo,
          type,
          videoId,
          rawType: rawType,
        );
      } catch (_) {
        return const <SubtitleTrackInfo>[];
      }
    });

    final batches = await Future.wait(futures);
    return batches.expand((s) => s).toList();
  }

  void dispose() {
    _jsEngine.dispose();
  }
}
