import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/models/media_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/eclipse_network_image.dart';
import '../../services/stream_resolver.dart';
import '../../state/app_controller.dart';

/// Fullscreen Netflix-style player with zero-click smart auto-source selection,
/// automatic failover across broken mirrors, native `TorrServer` BitTorrent
/// streaming, HLS disguised-segment support (`allowed_extensions=ALL`), and
/// optional manual source switching inside the HUD.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.controller,
    required this.item,
    this.preferredSource,
    this.episode,
    this.allEpisodes = const [],
    this.externalSubtitles = const [],
    this.initialPositionSeconds = 0,
  });

  final AppController controller;
  final MediaItem item;
  final StreamSource? preferredSource;
  final EpisodeItem? episode;
  final List<EpisodeItem> allEpisodes;
  final List<SubtitleTrackInfo> externalSubtitles;
  final int initialPositionSeconds;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  Player? _player;
  VideoController? _videoController;

  final FocusNode _focusNode = FocusNode();
  bool _showControls = true;
  bool _isPlaying = false;
  bool _isBuffering = true;
  bool _hasPlaybackStarted = false;
  bool _isMuted = false;
  double _volume = 100.0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  List<AudioTrack> _audioTracks = const [];
  List<SubtitleTrack> _subtitleTracks = const [];
  AudioTrack? _activeAudio;
  SubtitleTrack? _activeSubtitle;
  bool _seekedInitial = false;
  bool _loggedLiveStart = false;
  bool _disposed = false;

  String _statusText = 'Preparando reprodução...';
  String? _fatalError;
  String? _lastEngineLog;

  late MediaItem _activeItem;
  late EpisodeItem? _currentEpisode;
  late List<EpisodeItem> _episodes;
  List<StreamSource> _candidates = const [];
  int _currentCandidateIndex = 0;
  StreamSource? _activeSource;
  List<SubtitleTrackInfo> _availableExternalSubtitles = const [];
  int _attemptToken = 0;

  Timer? _hideHudTimer;
  Timer? _saveProgressTimer;
  Timer? _startupWatchdog;
  final List<StreamSubscription<dynamic>> _subs = [];

  bool get _isLiveBroadcast =>
      _activeItem.type == MediaType.live ||
      (_hasPlaybackStarted && _duration.inSeconds == 0);

  EpisodeItem? get _nextEpisode {
    if (_currentEpisode == null || _episodes.isEmpty) return null;
    final idx = _episodes.indexWhere((e) => e.id == _currentEpisode!.id);
    if (idx < 0 || idx + 1 >= _episodes.length) return null;
    return _episodes[idx + 1];
  }

  @override
  void initState() {
    super.initState();
    _activeItem = widget.item;
    _currentEpisode = widget.episode;
    _episodes = List<EpisodeItem>.from(widget.allEpisodes);
    _availableExternalSubtitles = List<SubtitleTrackInfo>.from(
      widget.externalSubtitles,
    );

    _restartHideTimer();
    _saveProgressTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _persistProgress(),
    );
    _bootPlaybackPipeline();
  }

  Future<void> _bootPlaybackPipeline() async {
    if (!_initNativePlayer()) return;

    // If user hit Play directly on a series billboard without choosing an episode,
    // automatically load episodes and resume or pick S01E01 (true Netflix flow).
    if (_activeItem.isEpisodic && _currentEpisode == null) {
      _setStatus('Carregando episódios...');
      final detailed = await widget.controller.loadItemDetails(_activeItem);
      if (_disposed || !mounted) return;
      _activeItem = detailed;
      if (detailed.episodes.isNotEmpty) {
        _episodes = detailed.episodes;
        final latest = widget.controller.latestProgressForMedia(_activeItem.id);
        if (latest?.episodeId != null) {
          _currentEpisode = _episodes.firstWhere(
            (e) => e.id == latest!.episodeId,
            orElse: () => _episodes.first,
          );
        } else {
          _currentEpisode = _episodes.first;
        }
      }
    }

    await _resolveAndPlayCurrentTarget(
      preferredSource: widget.preferredSource,
      initialSeekSeconds: widget.initialPositionSeconds,
    );
  }

  bool _initNativePlayer() {
    try {
      final player = Player(
        configuration: const PlayerConfiguration(
          title: 'EclipseBox',
        ),
      );
      final videoController = VideoController(
        player,
        configuration: VideoControllerConfiguration(
          enableHardwareAcceleration:
              widget.controller.settings.hardwareAcceleration,
        ),
      );

      _player = player;
      _videoController = videoController;

      _subs.add(
        player.stream.width.listen((w) {
          if (mounted && (w ?? 0) > 0 && !_hasPlaybackStarted) {
            _markPlaybackStarted();
          }
        }),
      );
      _subs.add(
        player.stream.playing.listen((playing) {
          if (!mounted) return;
          setState(() => _isPlaying = playing);
          if (playing &&
              !_loggedLiveStart &&
              _activeItem.type == MediaType.live) {
            _loggedLiveStart = true;
            widget.controller.recordPlaybackProgress(
              item: _activeItem,
              episode: _currentEpisode,
              positionSeconds: 0,
              durationSeconds: 0,
              streamUrl: _activeSource?.url,
            );
          }
        }),
      );
      _subs.add(
        player.stream.buffering.listen((buffering) {
          if (mounted) setState(() => _isBuffering = buffering);
        }),
      );
      _subs.add(
        player.stream.position.listen((pos) {
          if (!mounted) return;
          if (pos.inMilliseconds > 400 && !_hasPlaybackStarted) {
            _markPlaybackStarted();
          }
          setState(() => _position = pos);
        }),
      );
      _subs.add(
        player.stream.duration.listen((dur) {
          if (!mounted) return;
          setState(() => _duration = dur);
          final targetSeek = _pendingSeekSeconds;
          if (!_seekedInitial &&
              targetSeek > 5 &&
              dur.inSeconds > targetSeek + 5) {
            _seekedInitial = true;
            player.seek(Duration(seconds: targetSeek));
          }
        }),
      );
      _subs.add(
        player.stream.volume.listen((vol) {
          if (mounted) {
            setState(() {
              _volume = vol;
              _isMuted = vol <= 0.1;
            });
          }
        }),
      );
      _subs.add(
        player.stream.tracks.listen((tracks) {
          if (mounted) {
            setState(() {
              _audioTracks = tracks.audio;
              _subtitleTracks = tracks.subtitle;
            });
          }
        }),
      );
      _subs.add(
        player.stream.track.listen((track) {
          if (mounted) {
            setState(() {
              _activeAudio = track.audio;
              _activeSubtitle = track.subtitle;
            });
          }
        }),
      );
      // Record non-fatal mpv log messages WITHOUT covering the playing video!
      _subs.add(
        player.stream.error.listen((err) {
          if (err.trim().isNotEmpty) {
            _lastEngineLog = err.trim();
          }
        }),
      );
      // Detect early failed open (EOF before video ever started playing)
      _subs.add(
        player.stream.completed.listen((completed) {
          if (completed && !_hasPlaybackStarted && mounted && !_disposed) {
            _failoverToNext('Fonte encerrou antes de iniciar');
          }
        }),
      );

      return true;
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBuffering = false;
          _fatalError =
              'Não foi possível inicializar o motor de vídeo libmpv.\n'
              'No Linux, execute: ./scripts/install_linux_deps.sh\n\n'
              'Detalhe: $e';
        });
      }
      return false;
    }
  }

  int _pendingSeekSeconds = 0;

  void _markPlaybackStarted() {
    _startupWatchdog?.cancel();
    if (!mounted) return;
    setState(() {
      _hasPlaybackStarted = true;
      _isBuffering = false;
      _fatalError = null;
    });
    _restartHideTimer();
  }

  Future<void> _resolveAndPlayCurrentTarget({
    StreamSource? preferredSource,
    int initialSeekSeconds = 0,
  }) async {
    _startupWatchdog?.cancel();
    _pendingSeekSeconds = initialSeekSeconds;
    _seekedInitial = false;
    _loggedLiveStart = false;
    _hasPlaybackStarted = false;
    _fatalError = null;

    if (preferredSource != null) {
      _candidates = [preferredSource];
      _setStatus('Conectando à fonte selecionada...');
      // Still fetch remaining alternatives in the background for failover/switching
      unawaited(_fetchBackupCandidates(preferredSource));
      await _tryCandidate(0, skipPreflight: true);
      return;
    }

    _setStatus('Buscando melhor fonte nos repositórios ativos...');
    final results = await Future.wait([
      widget.controller.loadStreamsFor(_activeItem, episode: _currentEpisode),
      widget.controller.loadSubtitlesFor(_activeItem, episode: _currentEpisode),
    ]);
    if (_disposed || !mounted) return;

    final ranked = results[0] as List<StreamSource>;
    final fetchedSubs = results[1] as List<SubtitleTrackInfo>;

    if (ranked.isEmpty) {
      setState(() {
        _isBuffering = false;
        _fatalError =
            'Nenhuma fonte disponível para "${_activeItem.title}".\n'
            'Verifique se há um repositório de fontes ativo (ex.: TorrentsDB para filmes/séries ou GuiRepo para canais ao vivo).';
      });
      return;
    }

    setState(() {
      _candidates = ranked;
      _availableExternalSubtitles = [
        ...widget.externalSubtitles,
        ...fetchedSubs,
      ];
    });

    await _tryCandidate(0);
  }

  Future<void> _fetchBackupCandidates(StreamSource primary) async {
    try {
      final fetched = await widget.controller.loadStreamsFor(
        _activeItem,
        episode: _currentEpisode,
      );
      if (_disposed || !mounted) return;
      final merged = <StreamSource>[
        primary,
        ...fetched.where((s) => s.url != primary.url || s.infoHash != primary.infoHash),
      ];
      setState(() => _candidates = merged);
    } catch (_) {}
  }

  Future<void> _tryCandidate(int index, {bool skipPreflight = false}) async {
    if (_disposed || !mounted) return;
    final token = ++_attemptToken;
    _startupWatchdog?.cancel();

    if (index >= _candidates.length) {
      setState(() {
        _isBuffering = false;
        _fatalError =
            'Nenhuma das ${_candidates.length} fontes disponíveis respondeu.\n'
            '${_lastEngineLog != null ? "Último status do player: $_lastEngineLog" : "Tente novamente ou verifique sua conexão."}';
      });
      return;
    }

    final candidate = _candidates[index];
    setState(() {
      _currentCandidateIndex = index;
      _activeSource = candidate;
      _hasPlaybackStarted = false;
      _isBuffering = true;
      _fatalError = null;
      _statusText =
          'Testando fonte ${index + 1}/${_candidates.length}: ${candidate.name.replaceAll('\n', ' ')}...';
    });

    String playableUrl;
    Map<String, String> headers = candidate.headers;

    if (candidate.isDirectPlayable) {
      if (!skipPreflight && _candidates.length > 1) {
        final reachable = await widget.controller.streamResolver
            .preflightDirectStream(candidate);
        if (_disposed || !mounted || token != _attemptToken) return;
        if (!reachable) {
          await _tryCandidate(index + 1);
          return;
        }
      }
      playableUrl = candidate.url!;
    } else if (candidate.isTorrent) {
      try {
        playableUrl = await widget.controller.torrentEngine
            .resolvePlayableHttpUrl(
              candidate,
              episode: _currentEpisode,
              onStatus: (msg) {
                if (mounted && token == _attemptToken) {
                  _setStatus(
                    'Fonte ${index + 1}/${_candidates.length} • $msg',
                  );
                }
              },
            );
        headers = const {};
      } catch (e) {
        _lastEngineLog = e.toString().replaceFirst('Exception: ', '');
        if (_disposed || !mounted || token != _attemptToken) return;
        await _tryCandidate(index + 1);
        return;
      }
    } else {
      await _tryCandidate(index + 1);
      return;
    }

    if (_disposed || !mounted || token != _attemptToken) return;
    _setStatus(
      'Abrindo vídeo (${index + 1}/${_candidates.length}): ${candidate.name.replaceAll('\n', ' ')}...',
    );

    await _configureNativeMpvOptions(headers);
    if (_disposed || !mounted || token != _attemptToken) return;

    // Start automatic failover watchdog
    final timeout = candidate.isTorrent
        ? const Duration(seconds: 26)
        : const Duration(seconds: 14);
    _startupWatchdog = Timer(timeout, () {
      if (!_hasPlaybackStarted && mounted && !_disposed && token == _attemptToken) {
        _failoverToNext('Tempo esgotado na fonte ${index + 1}');
      }
    });

    try {
      await _player?.open(
        Media(
          playableUrl,
          httpHeaders: headers.isEmpty ? null : headers,
        ),
      );
      await _applyPreferredExternalSubtitle(candidate);
    } catch (e) {
      _lastEngineLog = e.toString();
      if (!_disposed && mounted && token == _attemptToken) {
        await _tryCandidate(index + 1);
      }
    }
  }

  Future<void> _configureNativeMpvOptions(Map<String, String> headers) async {
    final platform = _player?.platform;
    if (platform is! NativePlayer) return;
    try {
      // Allow disguised HLS segments (.xml, .pptx, .png, .txt) used by many live TV CDNs
      await platform.setProperty('demuxer-lavf-o', 'allowed_extensions=ALL');
      await platform.setProperty('network-timeout', '15');

      final ua = headers['User-Agent'] ?? headers['user-agent'];
      if (ua != null && ua.isNotEmpty) {
        await platform.setProperty('user-agent', ua);
      }
      final ref = headers['Referer'] ?? headers['referer'];
      if (ref != null && ref.isNotEmpty) {
        await platform.setProperty('referrer', ref);
      }
    } catch (_) {}
  }

  Future<void> _applyPreferredExternalSubtitle(StreamSource candidate) async {
    final allSubs = [...candidate.subtitles, ..._availableExternalSubtitles];
    if (allSubs.isEmpty) return;

    final preferred = StreamResolver.pickPreferredSubtitle(
      allSubs,
      widget.controller.settings.preferredLanguage,
    );
    if (preferred != null) {
      try {
        await _player?.setSubtitleTrack(
          SubtitleTrack.uri(
            preferred.url,
            title: preferred.displayName,
            language: preferred.lang,
          ),
        );
      } catch (_) {}
    }
  }

  void _failoverToNext(String reason) {
    _startupWatchdog?.cancel();
    if (_disposed || !mounted) return;
    if (_currentCandidateIndex + 1 < _candidates.length) {
      _setStatus('$reason — alternando automaticamente...');
      _tryCandidate(_currentCandidateIndex + 1);
    } else {
      setState(() {
        _isBuffering = false;
        _fatalError =
            'Não foi possível reproduzir este título em nenhuma das ${_candidates.length} fontes.\n'
            '${_lastEngineLog != null ? "Detalhe: $_lastEngineLog" : ""}';
      });
    }
  }

  void _setStatus(String text) {
    if (mounted) {
      setState(() => _statusText = text);
    }
  }

  Future<void> _persistProgress() async {
    if (_duration.inSeconds <= 0 || _position.inSeconds <= 0) return;
    await widget.controller.recordPlaybackProgress(
      item: _activeItem,
      episode: _currentEpisode,
      positionSeconds: _position.inSeconds,
      durationSeconds: _duration.inSeconds,
      streamUrl: _activeSource?.url,
    );
  }

  void _restartHideTimer() {
    _hideHudTimer?.cancel();
    if (!_showControls && mounted) {
      setState(() => _showControls = true);
    }
    _hideHudTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isPlaying && _hasPlaybackStarted) {
        setState(() => _showControls = false);
      }
    });
  }

  void _togglePlayPause() {
    if (!_hasPlaybackStarted) return;
    _player?.playOrPause();
    _restartHideTimer();
  }

  void _seekRelative(int deltaSeconds) {
    if (_isLiveBroadcast || _duration.inSeconds <= 0) return;
    final target = (_position.inSeconds + deltaSeconds).clamp(
      0,
      _duration.inSeconds,
    );
    _player?.seek(Duration(seconds: target));
    _restartHideTimer();
  }

  void _adjustVolume(double delta) {
    final next = (_volume + delta).clamp(0.0, 100.0);
    _player?.setVolume(next);
    _restartHideTimer();
  }

  void _toggleMute() {
    if (_isMuted) {
      _player?.setVolume(_volume <= 1 ? 80.0 : _volume);
    } else {
      _player?.setVolume(0.0);
    }
    _restartHideTimer();
  }

  Future<void> _playNextEpisode() async {
    final next = _nextEpisode;
    if (next == null) return;
    await _persistProgress();
    if (!mounted) return;
    setState(() {
      _currentEpisode = next;
      _position = Duration.zero;
      _duration = Duration.zero;
      _candidates = const [];
    });
    await _resolveAndPlayCurrentTarget();
  }

  void _openManualSourcePicker() {
    if (_candidates.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Trocar Fonte / Qualidade'),
        content: SizedBox(
          width: 560,
          height: 360,
          child: ListView.separated(
            itemCount: _candidates.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final s = _candidates[index];
              final selected = index == _currentCandidateIndex;
              return InkWell(
                onTap: () {
                  Navigator.of(ctx).pop();
                  _tryCandidate(index, skipPreflight: true);
                },
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: selected
                        ? EclipseColors.coronaAmber.withValues(alpha: 0.14)
                        : EclipseColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selected
                          ? EclipseColors.coronaGold
                          : EclipseColors.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: EclipseColors.obsidian,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: EclipseColors.borderSubtle,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          s.qualityBadge,
                          style: const TextStyle(
                            color: EclipseColors.coronaGold,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.displayTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: EclipseColors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${s.addonName} • ${s.isDirectPlayable ? "Direto" : "P2P Torrent"}${s.seeders != null ? " • ${s.seeders} seeds" : ""}',
                              style: const TextStyle(
                                color: EclipseColors.textMuted,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (selected)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: EclipseColors.coronaGold,
                          size: 20,
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  void _openTracksModal() {
    final allExtSubs = [
      ...(_activeSource?.subtitles ?? const <SubtitleTrackInfo>[]),
      ..._availableExternalSubtitles,
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Áudio e Legendas'),
        content: SizedBox(
          width: 540,
          height: 360,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(
                  children: [
                    const Text(
                      'ÁUDIO',
                      style: TextStyle(
                        color: EclipseColors.coronaGold,
                        fontSize: 11.5,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (_audioTracks.isEmpty)
                      const Text(
                        'Faixa padrão',
                        style: TextStyle(color: EclipseColors.textMuted),
                      )
                    else
                      ..._audioTracks
                          .where((t) => t.id != 'no' && t.id != 'auto')
                          .map(
                            (t) => ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                t.title ?? t.language ?? t.id,
                                style: const TextStyle(fontSize: 13),
                              ),
                              trailing: _activeAudio?.id == t.id
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: EclipseColors.coronaGold,
                                    )
                                  : null,
                              onTap: () {
                                _player?.setAudioTrack(t);
                                Navigator.of(ctx).pop();
                              },
                            ),
                          ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: ListView(
                  children: [
                    const Text(
                      'LEGENDAS',
                      style: TextStyle(
                        color: EclipseColors.coronaGold,
                        fontSize: 11.5,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Desativadas',
                        style: TextStyle(fontSize: 13),
                      ),
                      trailing: _activeSubtitle?.id == 'no'
                          ? const Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: EclipseColors.coronaGold,
                            )
                          : null,
                      onTap: () {
                        _player?.setSubtitleTrack(SubtitleTrack.no());
                        Navigator.of(ctx).pop();
                      },
                    ),
                    ..._subtitleTracks
                        .where((t) => t.id != 'no' && t.id != 'auto')
                        .map(
                          (t) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              t.title ?? t.language ?? t.id,
                              style: const TextStyle(fontSize: 13),
                            ),
                            trailing: _activeSubtitle?.id == t.id
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: EclipseColors.coronaGold,
                                  )
                                : null,
                            onTap: () {
                              _player?.setSubtitleTrack(t);
                              Navigator.of(ctx).pop();
                            },
                          ),
                        ),
                    ...allExtSubs.take(25).map(
                      (ext) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${ext.displayName} (Externa)',
                          style: const TextStyle(fontSize: 13),
                        ),
                        onTap: () {
                          _player?.setSubtitleTrack(
                            SubtitleTrack.uri(
                              ext.url,
                              title: ext.displayName,
                              language: ext.lang,
                            ),
                          );
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  Future<void> _exitPlayer() async {
    _startupWatchdog?.cancel();
    await _persistProgress();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _disposed = true;
    _hideHudTimer?.cancel();
    _saveProgressTimer?.cancel();
    _startupWatchdog?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleText = _currentEpisode != null
        ? '${_activeItem.title}  •  ${_currentEpisode!.displaySubtitle}'
        : _activeItem.title;

    return Scaffold(
      backgroundColor: Colors.black,
      body: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (event) {
          if (event is! KeyDownEvent) return;
          final key = event.logicalKey;
          if (key == LogicalKeyboardKey.space ||
              key == LogicalKeyboardKey.keyK) {
            _togglePlayPause();
          } else if (key == LogicalKeyboardKey.arrowLeft ||
              key == LogicalKeyboardKey.keyJ) {
            _seekRelative(-10);
          } else if (key == LogicalKeyboardKey.arrowRight ||
              key == LogicalKeyboardKey.keyL) {
            _seekRelative(10);
          } else if (key == LogicalKeyboardKey.arrowUp) {
            _adjustVolume(10);
          } else if (key == LogicalKeyboardKey.arrowDown) {
            _adjustVolume(-10);
          } else if (key == LogicalKeyboardKey.keyM) {
            _toggleMute();
          } else if (key == LogicalKeyboardKey.escape) {
            _exitPlayer();
          }
        },
        child: MouseRegion(
          onHover: (_) => _restartHideTimer(),
          cursor: _showControls || !_hasPlaybackStarted
              ? SystemMouseCursors.basic
              : SystemMouseCursors.none,
          child: GestureDetector(
            onTap: _togglePlayPause,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_videoController != null)
                  Video(
                    controller: _videoController!,
                    controls: NoVideoControls,
                    subtitleViewConfiguration: SubtitleViewConfiguration(
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: widget.controller.settings.subtitleSize,
                        fontWeight: FontWeight.w500,
                        shadows: const [
                          Shadow(
                            blurRadius: 6,
                            color: Colors.black,
                            offset: Offset(0, 1),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Cinematic Netflix Loading Backdrop while auto-selecting / buffering initial frames
                if (!_hasPlaybackStarted && _fatalError == null)
                  Stack(
                    fit: StackFit.expand,
                    children: [
                      Opacity(
                        opacity: 0.28,
                        child: EclipseNetworkImage(
                          url: _activeItem.effectiveBackdropUrl,
                          fallbackUrl: _activeItem.channelFallbackLogoUrl,
                          fit: BoxFit.cover,
                          cacheWidth: 1280,
                        ),
                      ),
                      Container(color: Colors.black.withValues(alpha: 0.65)),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 42,
                              height: 42,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: EclipseColors.coronaGold,
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              titleText,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: EclipseColors.textPrimary,
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _statusText,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: EclipseColors.textSecondary,
                                fontSize: 13.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                // Buffering spinner after playback already started
                if (_hasPlaybackStarted && _isBuffering && _fatalError == null)
                  const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: EclipseColors.coronaGold,
                    ),
                  ),

                // Actionable Error Card (only shown when ALL sources fail)
                if (_fatalError != null)
                  Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 560),
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: EclipseColors.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: EclipseColors.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: EclipseColors.coronaAmber,
                            size: 40,
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Não foi possível iniciar a reprodução',
                            style: TextStyle(
                              color: EclipseColors.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _fatalError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: EclipseColors.textSecondary,
                              fontSize: 13.5,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 22),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              if (_candidates.isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: _openManualSourcePicker,
                                  icon: const Icon(Icons.dns_outlined, size: 18),
                                  label: Text(
                                    'Escolher Fonte (${_candidates.length})',
                                  ),
                                ),
                              ElevatedButton(
                                onPressed: _exitPlayer,
                                child: const Text('Voltar'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                // HUD Overlay
                AnimatedOpacity(
                  opacity: _showControls || !_hasPlaybackStarted || _fatalError != null
                      ? 1.0
                      : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: IgnorePointer(
                    ignoring: !_showControls && _hasPlaybackStarted && _fatalError == null,
                    child: Column(
                      children: [
                        // Top bar
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.85),
                                Colors.transparent,
                              ],
                            ),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: EclipseColors.textPrimary,
                                ),
                                onPressed: _exitPlayer,
                                tooltip: 'Voltar (Esc)',
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      titleText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: EclipseColors.textPrimary,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    if (_activeSource != null)
                                      Text(
                                        '${_activeSource!.addonName} • ${_activeSource!.qualityBadge}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: EclipseColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),

                        // Bottom Controls
                        if (_hasPlaybackStarted && _fatalError == null)
                          Container(
                            padding: const EdgeInsets.fromLTRB(24, 24, 24, 18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.90),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isLiveBroadcast)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: EclipseColors.coronaAmber
                                                .withValues(alpha: 0.18),
                                            borderRadius: BorderRadius.circular(
                                              99,
                                            ),
                                            border: Border.all(
                                              color: EclipseColors.coronaAmber,
                                              width: 1,
                                            ),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons.circle,
                                                size: 8,
                                                color: EclipseColors.coronaAmber,
                                              ),
                                              SizedBox(width: 6),
                                              Text(
                                                'AO VIVO',
                                                style: TextStyle(
                                                  color:
                                                      EclipseColors.coronaGold,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  letterSpacing: 1.2,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  Row(
                                    children: [
                                      Text(
                                        _formatDuration(_position),
                                        style: const TextStyle(
                                          color: EclipseColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Expanded(
                                        child: SliderTheme(
                                          data: SliderTheme.of(context)
                                              .copyWith(
                                                trackHeight: 3,
                                                thumbShape:
                                                    const RoundSliderThumbShape(
                                                      enabledThumbRadius: 6,
                                                    ),
                                                activeTrackColor:
                                                    EclipseColors.coronaAmber,
                                                inactiveTrackColor:
                                                    Colors.white24,
                                                thumbColor:
                                                    EclipseColors.coronaGold,
                                              ),
                                          child: Slider(
                                            value: _duration.inSeconds > 0
                                                ? _position.inSeconds
                                                      .clamp(
                                                        0,
                                                        _duration.inSeconds,
                                                      )
                                                      .toDouble()
                                                : 0,
                                            max: _duration.inSeconds > 0
                                                ? _duration.inSeconds.toDouble()
                                                : 1,
                                            onChanged: (v) {
                                              _player?.seek(
                                                Duration(seconds: v.toInt()),
                                              );
                                              _restartHideTimer();
                                            },
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _formatDuration(_duration),
                                        style: const TextStyle(
                                          color: EclipseColors.textSecondary,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        _isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: EclipseColors.textPrimary,
                                        size: 30,
                                      ),
                                      onPressed: _togglePlayPause,
                                      tooltip: 'Play / Pause (Espaço)',
                                    ),
                                    if (!_isLiveBroadcast) ...[
                                      IconButton(
                                        icon: const Icon(
                                          Icons.replay_10_rounded,
                                          color: EclipseColors.textPrimary,
                                        ),
                                        onPressed: () => _seekRelative(-10),
                                        tooltip: 'Voltar 10s (←)',
                                      ),
                                      IconButton(
                                        icon: const Icon(
                                          Icons.forward_10_rounded,
                                          color: EclipseColors.textPrimary,
                                        ),
                                        onPressed: () => _seekRelative(10),
                                        tooltip: 'Avançar 10s (→)',
                                      ),
                                    ],
                                    const SizedBox(width: 8),
                                    IconButton(
                                      icon: Icon(
                                        _isMuted
                                            ? Icons.volume_off_rounded
                                            : Icons.volume_up_rounded,
                                        color: EclipseColors.textPrimary,
                                      ),
                                      onPressed: _toggleMute,
                                      tooltip: 'Mudo (M)',
                                    ),
                                    SizedBox(
                                      width: 100,
                                      child: Slider(
                                        value: _volume.clamp(0, 100),
                                        max: 100,
                                        activeColor: EclipseColors.coronaAmber,
                                        inactiveColor: Colors.white24,
                                        onChanged: (v) => _player?.setVolume(v),
                                      ),
                                    ),
                                    const Spacer(),
                                    if (_nextEpisode != null)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 10,
                                        ),
                                        child: OutlinedButton.icon(
                                          onPressed: _playNextEpisode,
                                          icon: const Icon(
                                            Icons.skip_next_rounded,
                                            size: 18,
                                            color: EclipseColors.coronaGold,
                                          ),
                                          label: Text(
                                            'Próximo (${_nextEpisode!.shortCode})',
                                          ),
                                        ),
                                      ),
                                    if (_candidates.length > 1)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 10,
                                        ),
                                        child: OutlinedButton.icon(
                                          onPressed: _openManualSourcePicker,
                                          icon: const Icon(
                                            Icons.dns_outlined,
                                            size: 16,
                                          ),
                                          label: Text(
                                            'Fontes (${_currentCandidateIndex + 1}/${_candidates.length})',
                                          ),
                                        ),
                                      ),
                                    OutlinedButton.icon(
                                      onPressed: _openTracksModal,
                                      icon: const Icon(
                                        Icons.subtitles_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Áudio & Legendas'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$mins:$secs';
    return '$mins:$secs';
  }
}
