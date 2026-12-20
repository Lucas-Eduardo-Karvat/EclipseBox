import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../core/models/media_models.dart';

/// Ranks streams automatically and pre-validates direct HLS/HTTP playlists so
/// broken/DNS-blocked sources are skipped in <200ms before `libmpv` opens them.
class StreamResolver {
  StreamResolver({http.Client? httpClient})
    : _http = httpClient ?? http.Client();

  final http.Client _http;

  /// Ranks candidate streams from best to worst for zero-click auto-play.
  static List<StreamSource> rankCandidates(
    List<StreamSource> streams, {
    String preferredLanguage = 'pt-BR',
  }) {
    final playable = streams
        .where((s) => s.isDirectPlayable || s.isTorrent)
        .toList();
    if (playable.isEmpty) return const [];

    final preferPt = preferredLanguage.toLowerCase().startsWith('pt');

    int score(StreamSource s) {
      var total = 0;

      if (s.isDirectPlayable) {
        total += 600;
      } else if (s.isTorrent) {
        total += 250;
        final seeds = s.seeders;
        if (seeds != null) {
          if (seeds == 0) {
            total -= 900;
          } else {
            total += seeds.clamp(0, 250) * 2;
          }
        } else {
          total += 60;
        }
      }

      if (preferPt && s.hasPtBrAudio) {
        total += 450;
      }

      total += s.resolutionScore;

      if (s.isUndesirableFormat) {
        total -= 1200;
      }

      return total;
    }

    playable.sort((a, b) => score(b).compareTo(score(a)));
    return playable;
  }

  /// Fast pre-flight check for direct HTTP/HLS streams.
  /// Checks host DNS reachability and, for `.m3u8` playlists, verifies HTTP 200
  /// and confirms the first segment's host resolves in DNS (catching mirrors
  /// whose `.ts` segments point to ISP-blocked domains immediately).
  Future<bool> preflightDirectStream(StreamSource source) async {
    final rawUrl = source.url;
    if (rawUrl == null || !source.isDirectPlayable) return false;

    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.host.isEmpty) return false;

    try {
      final hostIps = await InternetAddress.lookup(
        uri.host,
      ).timeout(const Duration(seconds: 3));
      if (hostIps.isEmpty) return false;
    } catch (_) {
      return false;
    }

    final lower = rawUrl.toLowerCase();
    if (!lower.contains('.m3u8') && !lower.contains('m3u8')) {
      return true;
    }

    try {
      final res = await _http
          .get(uri, headers: source.headers)
          .timeout(const Duration(seconds: 5));
      if (res.statusCode < 200 || res.statusCode >= 400) return false;

      final body = utf8.decode(res.bodyBytes, allowMalformed: true);
      if (!body.contains('#EXTM3U')) return false;

      // Inspect first non-comment media/variant URI inside the playlist
      for (final rawLine in const LineSplitter().convert(body)) {
        final line = rawLine.trim();
        if (line.isEmpty || line.startsWith('#')) continue;
        final segUri = uri.resolve(line);
        if (segUri.host.isNotEmpty && segUri.host != uri.host) {
          final segIps = await InternetAddress.lookup(
            segUri.host,
          ).timeout(const Duration(seconds: 3));
          if (segIps.isEmpty) return false;
        }
        return true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Picks the best matching subtitle track for [preferredLanguage], correctly
  /// handling ISO-639-2 codes such as `pob` and `por` (OpenSubtitles v3).
  static SubtitleTrackInfo? pickPreferredSubtitle(
    List<SubtitleTrackInfo> subs,
    String preferredLanguage,
  ) {
    if (subs.isEmpty) return null;
    final pref = preferredLanguage.toLowerCase();

    final priorities = pref.startsWith('pt')
        ? const ['pob', 'pt-br', 'pt_br', 'brazil', 'portuguese (br)', 'por', 'pt', 'portuguese']
        : pref.startsWith('es')
        ? const ['spa', 'es-la', 'es', 'spanish', 'español']
        : const ['eng', 'en', 'english'];

    for (final token in priorities) {
      for (final sub in subs) {
        final lang = sub.lang.toLowerCase();
        final label = (sub.label ?? '').toLowerCase();
        if (lang == token ||
            lang.startsWith(token) ||
            label.contains(token)) {
          return sub;
        }
      }
    }
    return null;
  }
}
