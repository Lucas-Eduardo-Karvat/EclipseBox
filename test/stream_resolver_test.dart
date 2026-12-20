import 'package:eclipse_box/core/models/media_models.dart';
import 'package:eclipse_box/services/stream_resolver.dart';
import 'package:eclipse_box/services/torrent_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ranks direct HTTP, PT-BR 1080p healthy torrents above 3D SBS and 0-seed torrents', () {
    const deadZeroSeed = StreamSource(
      infoHash: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
      name: 'TorrentsDB\n2160p',
      description: 'Movie 4K 👤 0 💾 20 GB',
      addonName: 'TorrentsDB',
    );
    const sbs3d = StreamSource(
      infoHash: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
      name: 'TorrentsDB\n1080p',
      description: 'Rick.and.Morty.S01.1080p.3D.FULL-SBS 👤 80',
      addonName: 'TorrentsDB',
    );
    const goodPtBr1080 = StreamSource(
      infoHash: 'cccccccccccccccccccccccccccccccccccccccc',
      name: 'TorrentsDB\n1080p',
      description: 'Filme 1080p Dublado PT-BR 👤 95 💾 1.8 GB',
      addonName: 'TorrentsDB',
    );
    const goodEn1080 = StreamSource(
      infoHash: 'dddddddddddddddddddddddddddddddddddddddd',
      name: 'TorrentsDB\n1080p',
      description: 'Movie 1080p WEB-DL 👤 60 💾 1.4 GB',
      addonName: 'TorrentsDB',
    );
    const directHls = StreamSource(
      url: 'https://cdn.example.com/movie.m3u8',
      name: 'Direct 1080p Dublado',
      addonName: 'DirectAddon',
    );

    final ranked = StreamResolver.rankCandidates(
      [deadZeroSeed, sbs3d, goodEn1080, goodPtBr1080, directHls],
      preferredLanguage: 'pt-BR',
    );

    expect(ranked.first, directHls);
    expect(ranked[1], goodPtBr1080);
    expect(ranked[2], goodEn1080);
    expect(ranked.last, sbs3d);
  });

  test('matches OpenSubtitles ISO-639-2 por and pob subtitles for pt-BR preference', () {
    const subs = [
      SubtitleTrackInfo(id: '1', url: 'https://s/en.srt', lang: 'eng'),
      SubtitleTrackInfo(id: '2', url: 'https://s/pt.srt', lang: 'por'),
      SubtitleTrackInfo(id: '3', url: 'https://s/pob.srt', lang: 'pob'),
    ];

    final best = StreamResolver.pickPreferredSubtitle(subs, 'pt-BR');
    expect(best?.lang, 'pob');

    final fallbackPor = StreamResolver.pickPreferredSubtitle(
      subs.where((s) => s.lang != 'pob').toList(),
      'pt-BR',
    );
    expect(fallbackPor?.lang, 'por');
  });

  test('TorrentEngineService selects exact episode file from multi-file season pack file_stats', () {
    final fileStats = [
      {'id': 1, 'path': 'Season 01/README.txt', 'length': 512},
      {'id': 2, 'path': 'Season 01/Rick.and.Morty.S01E01.Pilot.1080p.mkv', 'length': 800000000},
      {'id': 3, 'path': 'Season 01/Rick.and.Morty.S01E02.Lawnmower.1080p.mkv', 'length': 820000000},
    ];

    final chosen = TorrentEngineService.pickBestFileStat(
      fileStats,
      episode: const EpisodeItem(
        id: 'tt2861424:1:2',
        season: 1,
        episode: 2,
        title: 'Lawnmower Dog',
      ),
    );
    expect(chosen?.id, 3);
    expect(chosen?.path, contains('S01E02'));
  });
}
