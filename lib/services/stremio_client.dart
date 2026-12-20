import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models/media_models.dart';
import '../core/models/repository_models.dart';

class StremioClient {
  StremioClient({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;
  static const Duration _manifestTimeout = Duration(seconds: 12);
  static const Duration _catalogTimeout = Duration(seconds: 10);
  static const Duration _metaTimeout = Duration(seconds: 12);
  static const Duration _streamTimeout = Duration(seconds: 25);

  static String normalizeManifestUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    // Strip surrounding quotes if pasted from JSON/text
    if ((trimmed.startsWith('"') && trimmed.endsWith('"')) ||
        (trimmed.startsWith("'") && trimmed.endsWith("'"))) {
      trimmed = trimmed.substring(1, trimmed.length - 1).trim();
    }
    if (trimmed.startsWith('stremio://')) {
      trimmed = trimmed.replaceFirst('stremio://', 'https://');
    }
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    // Auto-fix common Cinemeta domain typo
    trimmed = trimmed.replaceFirst(
      'v3-cinemeta.stremio.io',
      'v3-cinemeta.strem.io',
    );
    // Strip trailing /configure or /configure/ copied from addon directories
    if (trimmed.endsWith('/configure/')) {
      trimmed = trimmed.substring(0, trimmed.length - '/configure/'.length);
    } else if (trimmed.endsWith('/configure')) {
      trimmed = trimmed.substring(0, trimmed.length - '/configure'.length);
    }
    if (!trimmed.endsWith('/manifest.json') && !trimmed.endsWith('.json')) {
      trimmed = trimmed.endsWith('/')
          ? '${trimmed}manifest.json'
          : '$trimmed/manifest.json';
    }
    return trimmed;
  }

  static String baseUrlFromManifest(String manifestUrl) {
    final normalized = normalizeManifestUrl(manifestUrl);
    if (normalized.endsWith('/manifest.json')) {
      return normalized.substring(
        0,
        normalized.length - '/manifest.json'.length,
      );
    }
    final uri = Uri.parse(normalized);
    final segments = List<String>.from(uri.pathSegments);
    if (segments.isNotEmpty) {
      segments.removeLast();
    }
    return uri.replace(pathSegments: segments, query: null).toString();
  }

  Future<RepositoryConfig> fetchManifest(String rawUrl) async {
    final manifestUrl = normalizeManifestUrl(rawUrl);
    final response = await _http
        .get(Uri.parse(manifestUrl), headers: _defaultHeaders)
        .timeout(_manifestTimeout);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Falha ao carregar manifest.json (HTTP ${response.statusCode}) em $manifestUrl',
      );
    }

    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (decoded is! Map) {
      throw Exception('Manifesto inválido: JSON não é um objeto.');
    }
    final map = Map<String, dynamic>.from(decoded);
    final id = (map['id'] ?? manifestUrl).toString().trim();
    final name = (map['name'] ?? id).toString().trim();

    final effectiveUrl = response.request?.url.toString() ?? manifestUrl;

    return RepositoryConfig(
      id: id.isEmpty ? effectiveUrl : id,
      name: name.isEmpty ? 'Add-on Stremio' : name,
      url: effectiveUrl,
      kind: RepositoryKind.stremioManifest,
      description: (map['description'] ?? '').toString(),
      iconUrl: _cleanNullable(map['logo'] ?? map['icon']),
      version: (map['version'] ?? '1.0.0').toString(),
      enabled: true,
      manifestJson: jsonEncode(map),
      addedAt: DateTime.now(),
    );
  }

  Future<List<CatalogSection>> fetchCatalogs(
    RepositoryConfig repo, {
    int maxCatalogs = 6,
  }) async {
    final manifest = repo.parsedManifest;
    if (manifest == null) return const [];

    final rawCatalogs = manifest['catalogs'];
    if (rawCatalogs is! List || rawCatalogs.isEmpty) return const [];

    final baseUrl = baseUrlFromManifest(repo.url);
    final eligible = <Map<String, dynamic>>[];

    for (final entry in rawCatalogs.whereType<Map>()) {
      if (eligible.length >= maxCatalogs) break;
      final catalogId = (entry['id'] ?? '').toString();
      if (catalogId.isEmpty) continue;
      if (_isSearchRequired(entry['extra'])) continue;
      eligible.add(Map<String, dynamic>.from(entry));
    }

    if (eligible.isEmpty) return const [];

    final futures = eligible.map((entry) async {
      final typeStr = (entry['type'] ?? 'movie').toString();
      final catalogId = (entry['id'] ?? '').toString();
      final catalogName = (entry['name'] ?? catalogId).toString();
      final url =
          '$baseUrl/catalog/${Uri.encodeComponent(typeStr)}/${Uri.encodeComponent(catalogId)}.json';

      try {
        final response = await _http
            .get(Uri.parse(url), headers: _defaultHeaders)
            .timeout(_catalogTimeout);
        if (response.statusCode != 200) return null;

        final decoded = jsonDecode(
          utf8.decode(response.bodyBytes, allowMalformed: true),
        );
        if (decoded is! Map) return null;
        final metas = decoded['metas'];
        if (metas is! List || metas.isEmpty) return null;

        final mediaType = MediaType.fromString(typeStr);
        final items = metas
            .whereType<Map>()
            .take(50)
            .map(
              (m) => _parseMetaPreview(
                Map<String, dynamic>.from(m),
                repo.id,
                fallbackType: mediaType,
                fallbackRawType: typeStr,
              ),
            )
            .where((item) => item.id.isNotEmpty)
            .toList();

        if (items.isEmpty) return null;

        final formattedTitle =
            catalogName.toLowerCase().contains(
                  mediaType.labelPtBr.toLowerCase(),
                ) ||
                mediaType == MediaType.live
            ? catalogName
            : '$catalogName • ${mediaType.labelPtBr}';

        return CatalogSection(
          id: '${repo.id}:$typeStr:$catalogId',
          title: formattedTitle,
          sourceName: repo.name,
          type: mediaType,
          items: items,
        );
      } catch (_) {
        return null;
      }
    });

    final results = await Future.wait(futures);
    return results.whereType<CatalogSection>().toList();
  }

  Future<List<MediaItem>> searchCatalog(
    RepositoryConfig repo,
    String query,
  ) async {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return const [];

    final manifest = repo.parsedManifest;
    if (manifest == null) return const [];
    final rawCatalogs = manifest['catalogs'];
    if (rawCatalogs is! List) return const [];

    final baseUrl = baseUrlFromManifest(repo.url);
    final searchable = rawCatalogs
        .whereType<Map>()
        .where(_supportsSearch)
        .take(6)
        .toList();
    if (searchable.isEmpty) return const [];

    final futures = searchable.map((entry) async {
      final typeStr = (entry['type'] ?? 'movie').toString();
      final catalogId = (entry['id'] ?? '').toString();
      if (catalogId.isEmpty) return const <MediaItem>[];

      final url =
          '$baseUrl/catalog/${Uri.encodeComponent(typeStr)}/${Uri.encodeComponent(catalogId)}/search=${Uri.encodeComponent(trimmedQuery)}.json';
      try {
        final response = await _http
            .get(Uri.parse(url), headers: _defaultHeaders)
            .timeout(_catalogTimeout);
        if (response.statusCode != 200) return const <MediaItem>[];

        final decoded = jsonDecode(
          utf8.decode(response.bodyBytes, allowMalformed: true),
        );
        if (decoded is! Map) return const <MediaItem>[];
        final metas = decoded['metas'];
        if (metas is! List) return const <MediaItem>[];

        final fallbackType = MediaType.fromString(typeStr);
        return metas
            .whereType<Map>()
            .map(
              (rawMeta) => _parseMetaPreview(
                Map<String, dynamic>.from(rawMeta),
                repo.id,
                fallbackType: fallbackType,
                fallbackRawType: typeStr,
              ),
            )
            .where((item) => item.id.isNotEmpty)
            .toList();
      } catch (_) {
        return const <MediaItem>[];
      }
    });

    final batches = await Future.wait(futures);
    final results = <MediaItem>[];
    final seenIds = <String>{};
    for (final item in batches.expand((b) => b)) {
      if (seenIds.add('${item.effectiveStremioType}:${item.id}')) {
        results.add(item);
      }
    }
    return results;
  }

  Future<MediaItem?> fetchMeta(
    RepositoryConfig repo,
    MediaType type,
    String id, {
    String? rawType,
  }) async {
    final resolvedType = resolveResourceType(
      repo.parsedManifest,
      'meta',
      type,
      rawType: rawType,
      id: id,
    );
    if (resolvedType == null) return null;

    final baseUrl = baseUrlFromManifest(repo.url);
    final url =
        '$baseUrl/meta/${Uri.encodeComponent(resolvedType)}/${Uri.encodeComponent(id)}.json';

    final response = await _http
        .get(Uri.parse(url), headers: _defaultHeaders)
        .timeout(_metaTimeout);
    if (response.statusCode != 200) return null;

    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (decoded is! Map || decoded['meta'] is! Map) return null;

    final meta = Map<String, dynamic>.from(decoded['meta'] as Map);
    final rawVideos = meta['videos'];
    final episodes = <EpisodeItem>[];

    if (rawVideos is List) {
      for (final rawVideo in rawVideos.whereType<Map>()) {
        final v = Map<String, dynamic>.from(rawVideo);
        final season = _parseIntOr(v['season'], 1);
        final episode = _parseIntOr(v['episode'] ?? v['number'], 1);
        episodes.add(
          EpisodeItem(
            id: (v['id'] ?? '$id:$season:$episode').toString(),
            season: season,
            episode: episode,
            title: (v['title'] ?? v['name'] ?? 'Episódio $episode').toString(),
            overview: (v['overview'] ?? v['description'] ?? '').toString(),
            thumbnailUrl: _cleanNullable(v['thumbnail']),
            released: _cleanNullable(v['released']),
          ),
        );
      }
      episodes.sort((a, b) {
        final sCmp = a.season.compareTo(b.season);
        return sCmp != 0 ? sCmp : a.episode.compareTo(b.episode);
      });
    }

    final baseItem = _parseMetaPreview(
      meta,
      repo.id,
      fallbackType: type,
      fallbackRawType: resolvedType,
    );
    return baseItem.copyWith(episodes: episodes);
  }

  Future<List<StreamSource>> fetchStreams(
    RepositoryConfig repo,
    MediaType type,
    String videoId, {
    String? rawType,
  }) async {
    final resolvedType = resolveResourceType(
      repo.parsedManifest,
      'stream',
      type,
      rawType: rawType,
      id: videoId,
    );
    if (resolvedType == null) return const [];

    final baseUrl = baseUrlFromManifest(repo.url);
    final url =
        '$baseUrl/stream/${Uri.encodeComponent(resolvedType)}/${Uri.encodeComponent(videoId)}.json';

    final response = await _http
        .get(Uri.parse(url), headers: _defaultHeaders)
        .timeout(_streamTimeout);
    if (response.statusCode != 200) return const [];

    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (decoded is! Map || decoded['streams'] is! List) return const [];

    final streams = <StreamSource>[];
    for (final rawStream in (decoded['streams'] as List).whereType<Map>()) {
      final s = Map<String, dynamic>.from(rawStream);
      final streamUrl = _cleanNullable(s['url'] ?? s['externalUrl']);
      final infoHash = _cleanNullable(s['infoHash']);
      if (streamUrl == null && infoHash == null) continue;

      final headers = <String, String>{};
      String? filename;
      final hints = s['behaviorHints'];
      if (hints is Map) {
        filename = _cleanNullable(hints['filename']);
        if (hints['proxyHeaders'] is Map) {
          final proxyHeaders = hints['proxyHeaders'] as Map;
          if (proxyHeaders['request'] is Map) {
            (proxyHeaders['request'] as Map).forEach((k, v) {
              if (k != null && v != null) {
                headers[k.toString()] = v.toString();
              }
            });
          }
        }
      }

      final trackers = <String>[];
      if (s['sources'] is List) {
        for (final src in s['sources'] as List) {
          final text = src?.toString().trim() ?? '';
          if (text.startsWith('tracker:')) {
            trackers.add(text.substring('tracker:'.length));
          }
        }
      }

      final subtitles = <SubtitleTrackInfo>[];
      if (s['subtitles'] is List) {
        for (final rawSub in (s['subtitles'] as List).whereType<Map>()) {
          final sub = SubtitleTrackInfo.fromJson(
            Map<String, dynamic>.from(rawSub),
          );
          if (sub.url.isNotEmpty) subtitles.add(sub);
        }
      }

      streams.add(
        StreamSource(
          url: streamUrl,
          infoHash: infoHash,
          fileIdx: s['fileIdx'] is num ? (s['fileIdx'] as num).toInt() : null,
          filename: filename,
          trackers: trackers,
          name: (s['name'] ?? repo.name).toString(),
          description: (s['title'] ?? s['description'] ?? '').toString(),
          addonName: repo.name,
          headers: headers,
          subtitles: subtitles,
        ),
      );
    }

    return streams;
  }

  Future<List<SubtitleTrackInfo>> fetchSubtitles(
    RepositoryConfig repo,
    MediaType type,
    String videoId, {
    String? rawType,
  }) async {
    final resolvedType = resolveResourceType(
      repo.parsedManifest,
      'subtitles',
      type,
      rawType: rawType,
      id: videoId,
    );
    if (resolvedType == null) return const [];

    final baseUrl = baseUrlFromManifest(repo.url);
    final url =
        '$baseUrl/subtitles/${Uri.encodeComponent(resolvedType)}/${Uri.encodeComponent(videoId)}.json';

    final response = await _http
        .get(Uri.parse(url), headers: _defaultHeaders)
        .timeout(_metaTimeout);
    if (response.statusCode != 200) return const [];

    final decoded = jsonDecode(
      utf8.decode(response.bodyBytes, allowMalformed: true),
    );
    if (decoded is! Map || decoded['subtitles'] is! List) return const [];

    return (decoded['subtitles'] as List)
        .whereType<Map>()
        .map((m) => SubtitleTrackInfo.fromJson(Map<String, dynamic>.from(m)))
        .where((s) => s.url.isNotEmpty)
        .toList();
  }

  /// Resolves the exact Stremio type string accepted by [manifest] for
  /// [resourceName], respecting both `types` and `idPrefixes`.
  /// Returns `null` if the addon does not handle this resource/type/idPrefix.
  static String? resolveResourceType(
    Map<String, dynamic>? manifest,
    String resourceName,
    MediaType type, {
    String? rawType,
    required String id,
  }) {
    final candidates = <String>[
      if (rawType != null && rawType.trim().isNotEmpty) rawType.trim(),
      type.stremioType,
      if (type == MediaType.live) ...['channel', 'tv'],
      if (type == MediaType.anime) ...['anime', 'series', 'movie'],
    ];
    final uniqueCandidates = <String>[];
    for (final c in candidates) {
      if (!uniqueCandidates.contains(c)) uniqueCandidates.add(c);
    }

    if (manifest == null) return uniqueCandidates.first;
    final resources = manifest['resources'];
    if (resources is! List) return null;

    final manifestTypes = _stringList(manifest['types']);
    final manifestPrefixes = _stringList(manifest['idPrefixes']);

    for (final r in resources) {
      if (r is String && r == resourceName) {
        if (!_matchesPrefixes(id, manifestPrefixes)) continue;
        final matched = _pickMatchingType(uniqueCandidates, manifestTypes);
        if (matched != null) return matched;
      } else if (r is Map && r['name'] == resourceName) {
        final resourcePrefixes = _stringList(r['idPrefixes']);
        final effectivePrefixes = resourcePrefixes.isNotEmpty
            ? resourcePrefixes
            : manifestPrefixes;
        if (!_matchesPrefixes(id, effectivePrefixes)) continue;

        final resourceTypes = _stringList(r['types']);
        final effectiveTypes = resourceTypes.isNotEmpty
            ? resourceTypes
            : manifestTypes;
        final matched = _pickMatchingType(uniqueCandidates, effectiveTypes);
        if (matched != null) return matched;
      }
    }

    return null;
  }

  static bool _matchesPrefixes(String id, List<String> prefixes) {
    if (prefixes.isEmpty) return true;
    return prefixes.any((prefix) => id.startsWith(prefix));
  }

  static String? _pickMatchingType(
    List<String> candidates,
    List<String> supportedTypes,
  ) {
    if (supportedTypes.isEmpty) return candidates.first;
    for (final candidate in candidates) {
      if (supportedTypes.contains(candidate)) return candidate;
    }
    return null;
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value
        .map((e) => e?.toString().trim() ?? '')
        .where((e) => e.isNotEmpty)
        .toList();
  }

  MediaItem _parseMetaPreview(
    Map<String, dynamic> meta,
    String sourceId, {
    required MediaType fallbackType,
    required String fallbackRawType,
  }) {
    final genres = <String>[];
    final rawGenres = meta['genres'] ?? meta['genre'];
    if (rawGenres is List) {
      genres.addAll(
        rawGenres.map((g) => g.toString()).where((g) => g.isNotEmpty),
      );
    }

    final rawRelease = _cleanNullable(meta['releaseInfo'] ?? meta['year']);
    final year = rawRelease != null && rawRelease.length >= 4
        ? rawRelease.substring(0, 4)
        : rawRelease;

    final rawTypeValue = _cleanNullable(meta['type']) ?? fallbackRawType;

    return MediaItem(
      id: (meta['id'] ?? meta['imdb_id'] ?? '').toString(),
      sourceId: sourceId,
      title: (meta['name'] ?? meta['title'] ?? 'Sem título').toString(),
      type: MediaType.fromString(rawTypeValue),
      rawType: rawTypeValue,
      posterShape: _cleanNullable(meta['posterShape']),
      logoUrl: _cleanNullable(meta['logo']),
      posterUrl: _cleanNullable(meta['poster']),
      backdropUrl: _cleanNullable(meta['background'] ?? meta['banner']),
      overview: (meta['description'] ?? meta['overview'] ?? '').toString(),
      year: year,
      rating: double.tryParse(
        (meta['imdbRating'] ?? meta['rating'] ?? '').toString(),
      ),
      genres: genres,
      runtime: _cleanNullable(meta['runtime']),
    );
  }

  bool _isSearchRequired(dynamic extra) {
    if (extra is! List) return false;
    for (final item in extra.whereType<Map>()) {
      if (item['name'] == 'search' && item['isRequired'] == true) {
        return true;
      }
    }
    return false;
  }

  bool _supportsSearch(Map catalogEntry) {
    final extra = catalogEntry['extra'];
    if (extra is List) {
      for (final item in extra.whereType<Map>()) {
        if (item['name'] == 'search') return true;
      }
    }
    final extraSupported = catalogEntry['extraSupported'];
    if (extraSupported is List && extraSupported.contains('search')) {
      return true;
    }
    return false;
  }

  static int _parseIntOr(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static String? _cleanNullable(dynamic value) {
    if (value == null) return null;
    final str = value.toString().trim();
    return str.isEmpty ? null : str;
  }

  static const Map<String, String> _defaultHeaders = {
    'Accept': 'application/json',
    'User-Agent': 'EclipseBox/0.1.1',
  };
}
