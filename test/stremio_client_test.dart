import 'dart:convert';

import 'package:eclipse_box/core/models/media_models.dart';
import 'package:eclipse_box/services/stremio_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('normalizes stremio://, /configure, typo stremio.io, and base URLs', () {
    expect(
      StremioClient.normalizeManifestUrl('stremio://addon.example.com/manifest.json'),
      'https://addon.example.com/manifest.json',
    );
    expect(
      StremioClient.normalizeManifestUrl('https://addon.example.com'),
      'https://addon.example.com/manifest.json',
    );
    expect(
      StremioClient.normalizeManifestUrl('https://addon.example.com/configure/'),
      'https://addon.example.com/manifest.json',
    );
    expect(
      StremioClient.normalizeManifestUrl('  "https://v3-cinemeta.stremio.io/manifest.json"  '),
      'https://v3-cinemeta.strem.io/manifest.json',
    );
    expect(
      StremioClient.baseUrlFromManifest('https://addon.example.com/v1/manifest.json'),
      'https://addon.example.com/v1',
    );
  });

  test('fetches manifest, catalog, search, meta episodes, and streams with headers', () async {
    final mockHttp = MockClient((request) async {
      final path = request.url.path;

      http.Response jsonOk(Object data) => http.Response(
        jsonEncode(data),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      if (path.endsWith('/manifest.json')) {
        return jsonOk({
            'id': 'org.eclipse.mock',
            'name': 'Mock Cinema Addon',
            'version': '2.1.0',
            'description': 'Catalog and stream provider',
            'types': ['movie', 'series'],
            'resources': ['catalog', 'meta', 'stream', 'subtitles'],
            'catalogs': [
              {
                'type': 'series',
                'id': 'top',
                'name': 'Populares',
                'extra': [
                  {'name': 'search', 'isRequired': false},
                ],
              },
            ],
          });
      }

      if (path.endsWith('/catalog/series/top.json')) {
        return jsonOk({
            'metas': [
              {
                'id': 'tt2861424',
                'type': 'series',
                'name': 'Rick and Morty',
                'releaseInfo': '2013–',
                'imdbRating': '9.1',
                'genres': ['Animation', 'Sci-Fi'],
                'poster': 'https://img.example.com/rm.jpg',
                'background': 'https://img.example.com/rm-bg.jpg',
                'description': 'Interdimensional adventures.',
              },
            ],
          });
      }

      if (path.contains('/catalog/series/top/search=Rick')) {
        return jsonOk({
            'metas': [
              {
                'id': 'tt2861424',
                'type': 'series',
                'name': 'Rick and Morty',
              },
            ],
          });
      }

      if (path.endsWith('/meta/series/tt2861424.json')) {
        return jsonOk({
            'meta': {
              'id': 'tt2861424',
              'type': 'series',
              'name': 'Rick and Morty',
              'videos': [
                {
                  'id': 'tt2861424:1:2',
                  'season': 1,
                  'episode': 2,
                  'title': 'Lawnmower Dog',
                },
                {
                  'id': 'tt2861424:1:1',
                  'season': 1,
                  'episode': 1,
                  'title': 'Pilot',
                },
              ],
            },
          });
      }

      if (path.endsWith('/stream/series/tt2861424%3A1%3A1.json') ||
          path.endsWith('/stream/series/tt2861424:1:1.json')) {
        return jsonOk({
            'streams': [
              {
                'name': '1080p Dublado',
                'title': 'HLS Direto',
                'url': 'https://cdn.example.com/s1e1.m3u8',
                'behaviorHints': {
                  'proxyHeaders': {
                    'request': {'Referer': 'https://player.example.com/'},
                  },
                },
                'subtitles': [
                  {
                    'id': 'pt',
                    'lang': 'pt-BR',
                    'url': 'https://cdn.example.com/s1e1.vtt',
                  },
                ],
              },
            ],
          });
      }

      return http.Response('Not Found', 404);
    });

    final client = StremioClient(httpClient: mockHttp);
    final repo = await client.fetchManifest('https://mock.example.com/manifest.json');
    expect(repo.id, 'org.eclipse.mock');
    expect(repo.name, 'Mock Cinema Addon');

    final catalogs = await client.fetchCatalogs(repo);
    expect(catalogs, hasLength(1));
    expect(catalogs.first.items.first.title, 'Rick and Morty');
    expect(catalogs.first.items.first.year, '2013');

    final searchResults = await client.searchCatalog(repo, 'Rick');
    expect(searchResults, hasLength(1));

    final meta = await client.fetchMeta(repo, MediaType.series, 'tt2861424');
    expect(meta, isNotNull);
    expect(meta!.episodes, hasLength(2));
    // Must be sorted by season & episode
    expect(meta.episodes.first.episode, 1);
    expect(meta.episodes.first.title, 'Pilot');
    expect(meta.episodes.last.episode, 2);

    final streams = await client.fetchStreams(
      repo,
      MediaType.series,
      'tt2861424:1:1',
    );
    expect(streams, hasLength(1));
    expect(streams.first.isDirectPlayable, isTrue);
    expect(streams.first.headers['Referer'], 'https://player.example.com/');
    expect(streams.first.subtitles, hasLength(1));
  });

  test('supports channel rawType, landscape posterShape, and idPrefixes filtering (GuiRepo pattern)', () async {
    var streamRequests = 0;
    final mockHttp = MockClient((request) async {
      http.Response jsonOk(Object data) => http.Response(
        jsonEncode(data),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );

      final path = request.url.path;
      if (path.endsWith('/manifest.json')) {
        return jsonOk({
          'id': 'com.guirepo.tv.br',
          'name': 'GuiRepo TV & Esportes BR',
          'version': '1.2.10',
          'types': ['channel'],
          'idPrefixes': ['grtv:'],
          'resources': [
            'catalog',
            {
              'name': 'meta',
              'types': ['channel'],
              'idPrefixes': ['grtv:'],
            },
            {
              'name': 'stream',
              'types': ['channel'],
              'idPrefixes': ['grtv:'],
            },
          ],
          'catalogs': [
            {
              'type': 'channel',
              'id': 'grtv-canais',
              'name': 'Canais ao Vivo BR',
            },
          ],
        });
      }

      if (path.endsWith('/catalog/channel/grtv-canais.json')) {
        return jsonOk({
          'metas': [
            {
              'id': 'grtv:ch:multishow',
              'type': 'channel',
              'name': 'Multishow',
              'posterShape': 'landscape',
              'poster': 'https://img.example.com/multishow.png',
            },
          ],
        });
      }

      if (path.endsWith('/stream/channel/grtv%3Ach%3Amultishow.json') ||
          path.endsWith('/stream/channel/grtv:ch:multishow.json')) {
        streamRequests++;
        return jsonOk({
          'streams': [
            {
              'name': 'RedeCanais TV',
              'title': 'Ao Vivo • HLS',
              'url': 'https://cdn.example.com/multishow.m3u8',
              'behaviorHints': {
                'proxyHeaders': {
                  'request': {'Referer': 'https://source.example.com/'},
                },
              },
            },
          ],
        });
      }

      return http.Response('Not Found', 404);
    });

    final client = StremioClient(httpClient: mockHttp);
    final repo = await client.fetchManifest('https://grtv.example.com/manifest.json');
    expect(repo.hasCatalogs, isTrue);
    expect(repo.hasStreamsResource, isTrue);

    final sections = await client.fetchCatalogs(repo);
    expect(sections, hasLength(1));
    expect(sections.first.isLandscapeSection, isTrue);

    final channelItem = sections.first.items.first;
    expect(channelItem.type, MediaType.live);
    expect(channelItem.rawType, 'channel');
    expect(channelItem.prefersLandscapeCard, isTrue);

    // Matching prefix + channel type MUST return streams
    final streams = await client.fetchStreams(
      repo,
      channelItem.type,
      channelItem.id,
      rawType: channelItem.rawType,
    );
    expect(streams, hasLength(1));
    expect(streams.first.url, 'https://cdn.example.com/multishow.m3u8');
    expect(streamRequests, 1);

    // Non-matching prefix (IMDb tt...) MUST be skipped without hitting server
    final skipped = await client.fetchStreams(
      repo,
      MediaType.movie,
      'tt1234567',
      rawType: 'movie',
    );
    expect(skipped, isEmpty);
    expect(streamRequests, 1);
  });
}
