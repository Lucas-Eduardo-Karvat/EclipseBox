import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/models/media_models.dart';

/// Manages a local lightweight `TorrServer` daemon (`127.0.0.1:18090`) that
/// streams BitTorrent `infoHash` / magnet links over HTTP Range requests
/// directly into `libmpv` without filling disk storage.
class TorrentEngineService {
  TorrentEngineService({
    http.Client? httpClient,
    this.port = 18090,
  }) : _http = httpClient ?? http.Client();

  final http.Client _http;
  final int port;
  Process? _process;

  static const String _linuxDownloadUrl =
      'https://github.com/YouROK/TorrServer/releases/latest/download/TorrServer-linux-amd64';
  static const String _windowsDownloadUrl =
      'https://github.com/YouROK/TorrServer/releases/latest/download/TorrServer-windows-amd64.exe';

  static const List<String> _defaultTrackers = [
    'udp://tracker.opentrackr.org:1337/announce',
    'udp://open.stealth.si:80/announce',
    'udp://exodus.desync.com:6969/announce',
    'udp://tracker.torrent.eu.org:451/announce',
    'udp://tracker.tiny-vps.com:6969/announce',
    'http://tracker.opentrackr.org:1337/announce',
  ];

  static const Set<String> _videoExtensions = {
    '.mkv',
    '.mp4',
    '.avi',
    '.webm',
    '.m4v',
    '.mov',
    '.ts',
  };

  String get baseUrl => 'http://127.0.0.1:$port';

  Future<String> getBinaryPath() async {
    final dir = await getApplicationSupportDirectory();
    final binDir = Directory(p.join(dir.path, 'bin'));
    if (!binDir.existsSync()) {
      binDir.createSync(recursive: true);
    }
    final name = Platform.isWindows ? 'TorrServer.exe' : 'TorrServer';
    return p.join(binDir.path, name);
  }

  Future<bool> isRunning() async {
    try {
      final res = await _http
          .get(Uri.parse('$baseUrl/echo'))
          .timeout(const Duration(seconds: 2));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> ensureInstalled({
    void Function(String status)? onStatus,
  }) async {
    final binPath = await getBinaryPath();
    final file = File(binPath);
    if (file.existsSync() && file.lengthSync() > 5 * 1024 * 1024) {
      return;
    }

    final downloadUrl = Platform.isWindows
        ? _windowsDownloadUrl
        : _linuxDownloadUrl;

    onStatus?.call('Baixando motor de streaming P2P (TorrServer)...');
    final client = http.Client();
    final partFile = File('$binPath.part');
    try {
      final request = http.Request('GET', Uri.parse(downloadUrl));
      final response = await client.send(request).timeout(
        const Duration(minutes: 3),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception(
          'Falha ao baixar TorrServer (HTTP ${response.statusCode}).',
        );
      }

      final total = response.contentLength ?? 0;
      var received = 0;
      var lastPercent = -1;
      final sink = partFile.openWrite();
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) {
          final pct = ((received * 100) / total).floor();
          if (pct != lastPercent && pct % 5 == 0) {
            lastPercent = pct;
            onStatus?.call(
              'Baixando motor de streaming P2P (TorrServer): $pct%',
            );
          }
        }
      }
      await sink.flush();
      await sink.close();

      if (file.existsSync()) file.deleteSync();
      partFile.renameSync(binPath);

      if (!Platform.isWindows) {
        await Process.run('chmod', ['+x', binPath]);
      }
    } catch (e) {
      if (partFile.existsSync()) {
        try {
          partFile.deleteSync();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<void> ensureRunning({
    void Function(String status)? onStatus,
  }) async {
    if (await isRunning()) return;

    await ensureInstalled(onStatus: onStatus);
    onStatus?.call('Iniciando motor local de streaming...');

    final binPath = await getBinaryPath();
    final appDir = await getApplicationSupportDirectory();
    final dataDir = Directory(p.join(appDir.path, 'torrserver_data'));
    if (!dataDir.existsSync()) {
      dataDir.createSync(recursive: true);
    }

    _process = await Process.start(
      binPath,
      ['--port', '$port', '--path', dataDir.path],
      mode: ProcessStartMode.normal,
    );

    // Drain stdout/stderr so child process buffers never block
    _process!.stdout.drain<void>();
    _process!.stderr.drain<void>();

    for (var i = 0; i < 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      if (await isRunning()) return;
    }

    throw Exception(
      'Motor TorrServer não respondeu na porta $port após inicialização.',
    );
  }

  static String buildMagnetUri(StreamSource source) {
    if (source.url != null && source.url!.startsWith('magnet:')) {
      return source.url!;
    }
    final hash = (source.infoHash ?? '').trim();
    if (hash.isEmpty) {
      throw ArgumentError('StreamSource não possui infoHash ou magnet.');
    }
    final trackers = <String>{
      ...source.trackers,
      ..._defaultTrackers,
    };
    final buffer = StringBuffer('magnet:?xt=urn:btih:$hash');
    for (final tr in trackers) {
      buffer.write('&tr=${Uri.encodeQueryComponent(tr)}');
    }
    return buffer.toString();
  }

  /// Resolves a torrent [StreamSource] into a playable local HTTP Range URL
  /// served by TorrServer.
  Future<String> resolvePlayableHttpUrl(
    StreamSource source, {
    EpisodeItem? episode,
    void Function(String status)? onStatus,
  }) async {
    await ensureRunning(onStatus: onStatus);

    final magnet = buildMagnetUri(source);
    onStatus?.call('Conectando aos peers do torrent...');

    final statUrl =
        '$baseUrl/stream/info?link=${Uri.encodeQueryComponent(magnet)}&stat';
    final res = await _http
        .get(Uri.parse(statUrl))
        .timeout(const Duration(seconds: 24));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        'Não foi possível obter metadados do torrent (HTTP ${res.statusCode}).',
      );
    }

    final decoded = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    if (decoded is! Map) {
      throw Exception('Resposta inválida do TorrServer.');
    }

    final fileStats = decoded['file_stats'];
    final chosen = pickBestFileStat(
      fileStats is List ? fileStats : const [],
      filenameHint: source.filename,
      fileIdxHint: source.fileIdx,
      episode: episode,
    );

    final indexId = chosen?.id ?? 1;
    final cleanName = chosen != null
        ? p.basename(chosen.path).replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_')
        : 'video.mkv';

    onStatus?.call('Carregando buffer do vídeo...');
    return '$baseUrl/stream/$cleanName?link=${Uri.encodeQueryComponent(magnet)}&index=$indexId&play';
  }

  /// Picks the exact playable video file from TorrServer's `file_stats` array.
  static TorrentFileStat? pickBestFileStat(
    List<dynamic> rawFileStats, {
    String? filenameHint,
    int? fileIdxHint,
    EpisodeItem? episode,
  }) {
    final files = <TorrentFileStat>[];
    for (final raw in rawFileStats.whereType<Map>()) {
      final id = raw['id'] is num ? (raw['id'] as num).toInt() : 0;
      final path = (raw['path'] ?? '').toString();
      final length = raw['length'] is num ? (raw['length'] as num).toInt() : 0;
      if (id > 0 && path.isNotEmpty) {
        files.add(TorrentFileStat(id: id, path: path, length: length));
      }
    }
    if (files.isEmpty) return null;
    if (files.length == 1) return files.first;

    final videoFiles = files.where((f) {
      final ext = p.extension(f.path).toLowerCase();
      return _videoExtensions.contains(ext);
    }).toList();
    final pool = videoFiles.isNotEmpty ? videoFiles : files;

    // 1. Exact or basename match with Stremio behaviorHints.filename
    if (filenameHint != null && filenameHint.trim().isNotEmpty) {
      final targetBase = p.basename(filenameHint.trim()).toLowerCase();
      for (final f in pool) {
        final base = p.basename(f.path).toLowerCase();
        if (base == targetBase || base.contains(targetBase)) {
          return f;
        }
      }
    }

    // 2. Episode match (S01E01 / 1x01) for series/anime packs
    if (episode != null) {
      final s = episode.season.toString().padLeft(2, '0');
      final e = episode.episode.toString().padLeft(2, '0');
      final epRegex = RegExp(
        '(?:s0?${episode.season}[ ._-]?e0?${episode.episode}(?!\\d)|${episode.season}x0?${episode.episode}(?!\\d)|s${s}e$e)',
        caseSensitive: false,
      );
      final matched = pool.where((f) => epRegex.hasMatch(f.path)).toList();
      if (matched.isNotEmpty) {
        matched.sort((a, b) => b.length.compareTo(a.length));
        return matched.first;
      }
    }

    // 3. Stremio 0-based fileIdx mapped to 1-based TorrServer id if video
    if (fileIdxHint != null) {
      for (final f in pool) {
        if (f.id == fileIdxHint + 1) return f;
      }
    }

    // 4. Fallback: largest video file
    pool.sort((a, b) => b.length.compareTo(a.length));
    return pool.first;
  }

  void dispose() {
    _process?.kill();
    _process = null;
  }
}

class TorrentFileStat {
  const TorrentFileStat({
    required this.id,
    required this.path,
    required this.length,
  });

  final int id;
  final String path;
  final int length;
}
