import 'dart:convert';

import 'package:flutter_js/flutter_js.dart';
import 'package:http/http.dart' as http;

import '../core/models/media_models.dart';
import '../core/models/repository_models.dart';

abstract class JsEvaluator {
  Future<String> evaluate(String scriptCode, String expression);
  void dispose();
}

class QuickJsEvaluator implements JsEvaluator {
  JavascriptRuntime? _runtime;

  JavascriptRuntime _ensureRuntime() {
    _runtime ??= getJavascriptRuntime(xhr: true);
    return _runtime!;
  }

  @override
  Future<String> evaluate(String scriptCode, String expression) async {
    final runtime = _ensureRuntime();
    final wrapped = '''
(function() {
  var module = { exports: {} };
  var exports = module.exports;
  $scriptCode
  var __result = (function() {
    return $expression;
  })();
  if (typeof __result === 'string') return __result;
  return JSON.stringify(__result === undefined ? null : __result);
})();
''';
    final evalResult = runtime.evaluate(wrapped);
    if (evalResult.isError) {
      throw Exception('Erro QuickJS: ${evalResult.stringResult}');
    }
    return evalResult.stringResult;
  }

  @override
  void dispose() {
    _runtime?.dispose();
    _runtime = null;
  }
}

class JsPluginEngine {
  JsPluginEngine({http.Client? httpClient, JsEvaluator? evaluator})
    : _http = httpClient ?? http.Client(),
      _evaluator = evaluator ?? QuickJsEvaluator();

  final http.Client _http;
  final JsEvaluator _evaluator;
  static const Duration _timeout = Duration(seconds: 12);

  Future<RepositoryConfig> fetchJsRepository(String rawUrl) async {
    var url = rawUrl.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }

    final response = await _http
        .get(Uri.parse(url), headers: {'User-Agent': 'EclipseBox/0.1.0'})
        .timeout(_timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Falha ao baixar repositório JS (HTTP ${response.statusCode})',
      );
    }

    final body = utf8.decode(response.bodyBytes, allowMalformed: true);

    // Case 1: Direct single .js plugin URL
    if (url.endsWith('.js') || !_looksLikeJson(body)) {
      final fileName = Uri.parse(url).pathSegments.isNotEmpty
          ? Uri.parse(url).pathSegments.last
          : 'plugin.js';
      final pluginName = fileName.replaceAll('.js', '');
      final entry = JsPluginEntry(
        id: url,
        name: pluginName,
        version: '1.0.0',
        scriptUrl: url,
        scriptCode: body,
      );
      return RepositoryConfig(
        id: 'js:$url',
        name: pluginName,
        url: url,
        kind: RepositoryKind.jsPluginRepo,
        description: 'Plugin JavaScript local',
        version: '1.0.0',
        enabled: true,
        plugins: [entry],
        addedAt: DateTime.now(),
      );
    }

    // Case 2: repo.json / index.json listing plugins
    final decoded = jsonDecode(body);
    String repoName = 'Repositório JS';
    String repoId = 'js:$url';
    String repoDesc = '';
    String repoVersion = '1.0.0';
    String? iconUrl;
    List<dynamic> rawPlugins = const [];

    if (decoded is Map) {
      repoName = (decoded['name'] ?? repoName).toString();
      repoId = (decoded['id'] ?? repoId).toString();
      repoDesc = (decoded['description'] ?? '').toString();
      repoVersion = (decoded['version'] ?? '1.0.0').toString();
      iconUrl = decoded['icon']?.toString() ?? decoded['logo']?.toString();
      final list = decoded['plugins'] ?? decoded['extensions'] ?? decoded['repos'];
      if (list is List) rawPlugins = list;
    } else if (decoded is List) {
      rawPlugins = decoded;
    }

    final baseUri = Uri.parse(url);
    final loadedPlugins = <JsPluginEntry>[];

    for (final raw in rawPlugins.whereType<Map>()) {
      final map = Map<String, dynamic>.from(raw);
      final rawScriptUrl = (map['scriptUrl'] ?? map['url'] ?? '').toString();
      String code = (map['scriptCode'] ?? map['code'] ?? '').toString();

      final resolvedUrl = rawScriptUrl.isNotEmpty
          ? baseUri.resolve(rawScriptUrl).toString()
          : '';

      if (code.isEmpty && resolvedUrl.isNotEmpty) {
        try {
          final scriptRes = await _http
              .get(Uri.parse(resolvedUrl))
              .timeout(_timeout);
          if (scriptRes.statusCode == 200) {
            code = utf8.decode(scriptRes.bodyBytes);
          }
        } catch (_) {}
      }

      if (code.isNotEmpty) {
        loadedPlugins.add(
          JsPluginEntry(
            id: (map['id'] ?? map['name'] ?? resolvedUrl).toString(),
            name: (map['name'] ?? map['id'] ?? 'Plugin JS').toString(),
            version: (map['version'] ?? '1.0.0').toString(),
            scriptUrl: resolvedUrl,
            scriptCode: code,
          ),
        );
      }
    }

    return RepositoryConfig(
      id: repoId,
      name: repoName,
      url: url,
      kind: RepositoryKind.jsPluginRepo,
      description: repoDesc,
      iconUrl: iconUrl,
      version: repoVersion,
      enabled: true,
      plugins: loadedPlugins,
      addedAt: DateTime.now(),
    );
  }

  Future<List<CatalogSection>> fetchCatalogs(RepositoryConfig repo) async {
    final sections = <CatalogSection>[];
    for (final plugin in repo.plugins) {
      if (plugin.scriptCode.trim().isEmpty) continue;
      try {
        final raw = await _evaluator
            .evaluate(
              plugin.scriptCode,
              '(typeof getCatalog === "function" ? getCatalog(1) : (module.exports && typeof module.exports.getCatalog === "function" ? module.exports.getCatalog(1) : []))',
            )
            .timeout(_timeout);

        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          final items = decoded
              .whereType<Map>()
              .map(
                (m) => MediaItem.fromJson(
                  Map<String, dynamic>.from(m),
                  sourceId: repo.id,
                ),
              )
              .where((i) => i.id.isNotEmpty)
              .toList();

          if (items.isNotEmpty) {
            sections.add(
              CatalogSection(
                id: '${repo.id}:${plugin.id}',
                title: plugin.name,
                sourceName: repo.name,
                type: items.first.type,
                items: items,
              ),
            );
          }
        }
      } catch (_) {
        // Isolate failing JS plugin
      }
    }
    return sections;
  }

  Future<List<MediaItem>> search(RepositoryConfig repo, String query) async {
    final results = <MediaItem>[];
    final safeQuery = jsonEncode(query);
    for (final plugin in repo.plugins) {
      if (plugin.scriptCode.trim().isEmpty) continue;
      try {
        final raw = await _evaluator
            .evaluate(
              plugin.scriptCode,
              '(typeof search === "function" ? search($safeQuery, 1) : (module.exports && typeof module.exports.search === "function" ? module.exports.search($safeQuery, 1) : []))',
            )
            .timeout(_timeout);
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final m in decoded.whereType<Map>()) {
            final item = MediaItem.fromJson(
              Map<String, dynamic>.from(m),
              sourceId: repo.id,
            );
            if (item.id.isNotEmpty) results.add(item);
          }
        }
      } catch (_) {}
    }
    return results;
  }

  Future<MediaItem?> fetchDetail(RepositoryConfig repo, String id) async {
    final safeId = jsonEncode(id);
    for (final plugin in repo.plugins) {
      if (plugin.scriptCode.trim().isEmpty) continue;
      try {
        final raw = await _evaluator
            .evaluate(
              plugin.scriptCode,
              '(typeof getDetail === "function" ? getDetail($safeId) : (module.exports && typeof module.exports.getDetail === "function" ? module.exports.getDetail($safeId) : null))',
            )
            .timeout(_timeout);
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return MediaItem.fromJson(
            Map<String, dynamic>.from(decoded),
            sourceId: repo.id,
          );
        }
      } catch (_) {}
    }
    return null;
  }

  Future<List<StreamSource>> fetchStreams(
    RepositoryConfig repo,
    String videoId,
  ) async {
    final streams = <StreamSource>[];
    final safeId = jsonEncode(videoId);
    for (final plugin in repo.plugins) {
      if (plugin.scriptCode.trim().isEmpty) continue;
      try {
        final raw = await _evaluator
            .evaluate(
              plugin.scriptCode,
              '(typeof getStreams === "function" ? getStreams($safeId) : (module.exports && typeof module.exports.getStreams === "function" ? module.exports.getStreams($safeId) : []))',
            )
            .timeout(_timeout);
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final entry in decoded.whereType<Map>()) {
            final map = Map<String, dynamic>.from(entry);
            final headers = <String, String>{};
            if (map['headers'] is Map) {
              (map['headers'] as Map).forEach((k, v) {
                if (k != null && v != null) {
                  headers[k.toString()] = v.toString();
                }
              });
            }
            final subs = <SubtitleTrackInfo>[];
            if (map['subtitles'] is List) {
              for (final s in (map['subtitles'] as List).whereType<Map>()) {
                subs.add(
                  SubtitleTrackInfo.fromJson(Map<String, dynamic>.from(s)),
                );
              }
            }
            streams.add(
              StreamSource(
                url: map['url']?.toString(),
                infoHash: map['infoHash']?.toString(),
                name: (map['name'] ?? map['title'] ?? plugin.name).toString(),
                description: (map['description'] ?? '').toString(),
                addonName: '${repo.name} • ${plugin.name}',
                headers: headers,
                subtitles: subs,
              ),
            );
          }
        }
      } catch (_) {}
    }
    return streams;
  }

  bool _looksLikeJson(String body) {
    final trimmed = body.trimLeft();
    return trimmed.startsWith('{') || trimmed.startsWith('[');
  }

  void dispose() {
    _evaluator.dispose();
  }
}
