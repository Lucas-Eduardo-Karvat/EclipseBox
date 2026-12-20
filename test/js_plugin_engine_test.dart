import 'dart:convert';

import 'package:eclipse_box/core/models/repository_models.dart';
import 'package:eclipse_box/services/js_plugin_engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeJsEvaluator implements JsEvaluator {
  @override
  Future<String> evaluate(String scriptCode, String expression) async {
    if (expression.contains('getCatalog')) {
      return jsonEncode([
        {
          'id': 'bbb',
          'title': 'Big Buck Bunny',
          'type': 'movie',
          'year': '2008',
          'rating': 8.4,
        },
      ]);
    }
    if (expression.contains('search(')) {
      return jsonEncode([
        {'id': 'bbb', 'title': 'Big Buck Bunny', 'type': 'movie'},
      ]);
    }
    if (expression.contains('getDetail(')) {
      return jsonEncode({
        'id': 'bbb',
        'title': 'Big Buck Bunny',
        'type': 'movie',
        'overview': 'Open-source animated short.',
      });
    }
    if (expression.contains('getStreams(')) {
      return jsonEncode([
        {
          'name': '1080p MP4',
          'url': 'https://media.example.com/bbb.mp4',
          'headers': {'User-Agent': 'EclipseBox'},
        },
      ]);
    }
    return '[]';
  }

  @override
  void dispose() {}
}

void main() {
  test('loads repo.json + JS plugin script and executes catalog, search, detail, and streams', () async {
    final mockHttp = MockClient((request) async {
      if (request.url.path.endsWith('/repo.json')) {
        return http.Response(
          jsonEncode({
            'id': 'test-js-repo',
            'name': 'Eclipse JS Test Repo',
            'version': '1.0.0',
            'plugins': [
              {
                'id': 'open-movies',
                'name': 'Filmes Livres',
                'version': '1.0.0',
                'scriptUrl': 'plugins/open.js',
              },
            ],
          }),
          200,
        );
      }
      if (request.url.path.endsWith('/plugins/open.js')) {
        return http.Response('function getCatalog() { return []; }', 200);
      }
      return http.Response('Not Found', 404);
    });

    final engine = JsPluginEngine(
      httpClient: mockHttp,
      evaluator: _FakeJsEvaluator(),
    );

    final repo = await engine.fetchJsRepository('https://js.example.com/repo.json');
    expect(repo.kind, RepositoryKind.jsPluginRepo);
    expect(repo.name, 'Eclipse JS Test Repo');
    expect(repo.plugins, hasLength(1));
    expect(repo.plugins.first.scriptCode, contains('getCatalog'));

    final sections = await engine.fetchCatalogs(repo);
    expect(sections, hasLength(1));
    expect(sections.first.items.first.title, 'Big Buck Bunny');

    final searchRes = await engine.search(repo, 'Bunny');
    expect(searchRes, hasLength(1));

    final detail = await engine.fetchDetail(repo, 'bbb');
    expect(detail?.overview, 'Open-source animated short.');

    final streams = await engine.fetchStreams(repo, 'bbb');
    expect(streams, hasLength(1));
    expect(streams.first.isDirectPlayable, isTrue);
    expect(streams.first.headers['User-Agent'], 'EclipseBox');
  });
}
