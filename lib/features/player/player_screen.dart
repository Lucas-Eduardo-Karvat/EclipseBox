import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../core/models/media_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../state/app_controller.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.controller,
    required this.item,
    required this.streamSource,
    this.episode,
    this.allEpisodes = const [],
    this.externalSubtitles = const [],
    this.initialPositionSeconds = 0,
  });

  final AppController controller;
  final MediaItem item;
  final StreamSource streamSource;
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
  String? _initError;

  final FocusNode _focusNode = FocusNode();
  bool _showControls = true;
  bool _isPlaying = false;
  bool _isBuffering = true;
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
  String? _playbackError;

  bool get _isLiveBroadcast =>
      widget.item.type == MediaType.live ||
      (_isPlaying && _duration.inSeconds == 0);

  Timer? _hideHudTimer;
  Timer? _saveProgressTimer;
  final List<StreamSubscription<dynamic>> _subs = [];

  late EpisodeItem? _currentEpisode;
  late StreamSource _currentSource;
  late List<SubtitleTrackInfo> _availableExternalSubtitles;

  EpisodeItem? get _nextEpisode {
    if (_currentEpisode == null || widget.allEpisodes.isEmpty) return null;
    final idx = widget.allEpisodes.indexWhere(
      (e) => e.id == _currentEpisode!.id,
    );
    if (idx < 0 || idx + 1 >= widget.allEpisodes.length) return null;
    return widget.allEpisodes[idx + 1];
  }

  @override
  void initState() {
    super.initState();
    _currentEpisode = widget.episode;
    _currentSource = widget.streamSource;
    _availableExternalSubtitles = [
      ...widget.streamSource.subtitles,
      ...widget.externalSubtitles,
    ];
    _initializePlayer();
    _restartHideTimer();
    _saveProgressTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _persistProgress(),
    );
  }

  Future<void> _initializePlayer() async {
    if (!_currentSource.isDirectPlayable) {
      setState(() {
        _isBuffering = false;
        _initError = _currentSource.isTorrent
            ? 'Esta fonte é um link Torrent/Magnet (infoHash: ${_currentSource.infoHash ?? "magnet"}). '
                  'Selecione uma fonte HTTP/HLS direta ou use um add-on com streaming HTTP.'
            : 'URL de mídia inválida para reprodução direta.';
      });
      return;
    }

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
        player.stream.playing.listen((playing) {
          if (mounted) {
            setState(() => _isPlaying = playing);
            if (playing && !_loggedLiveStart && widget.item.type == MediaType.live) {
              _loggedLiveStart = true;
              widget.controller.recordPlaybackProgress(
                item: widget.item,
                episode: _currentEpisode,
                positionSeconds: 0,
                durationSeconds: 0,
                streamUrl: _currentSource.url,
              );
            }
          }
        }),
      );
      _subs.add(
        player.stream.error.listen((err) {
          if (mounted && err.trim().isNotEmpty) {
            setState(() {
              _playbackError = err.trim();
              _isBuffering = false;
            });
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
          if (mounted) setState(() => _position = pos);
        }),
      );
      _subs.add(
        player.stream.duration.listen((dur) {
          if (mounted) {
            setState(() => _duration = dur);
            if (!_seekedInitial &&
                widget.initialPositionSeconds > 5 &&
                dur.inSeconds > widget.initialPositionSeconds + 5) {
              _seekedInitial = true;
              player.seek(Duration(seconds: widget.initialPositionSeconds));
            }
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

      await player.open(
        Media(
          _currentSource.url!,
          httpHeaders: _currentSource.headers,
        ),
      );

      // Load preferred external subtitle if present
      if (_availableExternalSubtitles.isNotEmpty) {
        final prefLang = widget.controller.settings.preferredLanguage
            .toLowerCase();
        final match = _availableExternalSubtitles.firstWhere(
          (s) => s.lang.toLowerCase().contains(prefLang.split('-').first),
          orElse: () => _availableExternalSubtitles.first,
        );
        await player.setSubtitleTrack(
          SubtitleTrack.uri(
            match.url,
            title: match.displayName,
            language: match.lang,
          ),
        );
      }

      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBuffering = false;
          _initError =
              'Não foi possível inicializar o motor de vídeo libmpv.\n'
              'No Linux, execute: sudo apt install -y libmpv-dev mpv\n\n'
              'Detalhe técnico: $e';
        });
      }
    }
  }

  Future<void> _persistProgress() async {
    if (_duration.inSeconds <= 0 || _position.inSeconds <= 0) return;
    await widget.controller.recordPlaybackProgress(
      item: widget.item,
      episode: _currentEpisode,
      positionSeconds: _position.inSeconds,
      durationSeconds: _duration.inSeconds,
      streamUrl: _currentSource.url,
    );
  }

  void _restartHideTimer() {
    _hideHudTimer?.cancel();
    if (!_showControls && mounted) {
      setState(() => _showControls = true);
    }
    _hideHudTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _togglePlayPause() {
    _player?.playOrPause();
    _restartHideTimer();
  }

  void _seekRelative(int deltaSeconds) {
    final target = (_position.inSeconds + deltaSeconds).clamp(
      0,
      _duration.inSeconds > 0 ? _duration.inSeconds : 0,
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

    final streams = await widget.controller.loadStreamsFor(
      widget.item,
      episode: next,
    );
    final playable = streams.where((s) => s.isDirectPlayable).toList();
    if (!mounted) return;

    if (playable.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Nenhuma fonte direta encontrada para ${next.displaySubtitle}.',
          ),
        ),
      );
      return;
    }

    final extraSubs = await widget.controller.loadSubtitlesFor(
      widget.item,
      episode: next,
    );
    if (!mounted) return;

    setState(() {
      _currentEpisode = next;
      _currentSource = playable.first;
      _availableExternalSubtitles = [...playable.first.subtitles, ...extraSubs];
      _position = Duration.zero;
      _duration = Duration.zero;
      _seekedInitial = true;
    });

    await _player?.open(
      Media(
        _currentSource.url!,
        httpHeaders: _currentSource.headers,
      ),
    );
  }

  void _openTracksModal() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Áudio e Legendas'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'ÁUDIO',
                          style: TextStyle(
                            color: EclipseColors.coronaGold,
                            fontSize: 12,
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
                          ..._audioTracks.map(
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
                                      color: EclipseColors.coronaAmber,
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'LEGENDAS',
                          style: TextStyle(
                            color: EclipseColors.coronaGold,
                            fontSize: 12,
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
                                  color: EclipseColors.coronaAmber,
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
                                        color: EclipseColors.coronaAmber,
                                      )
                                    : null,
                                onTap: () {
                                  _player?.setSubtitleTrack(t);
                                  Navigator.of(ctx).pop();
                                },
                              ),
                            ),
                        ..._availableExternalSubtitles.map(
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
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Fechar'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _exitPlayer() async {
    await _persistProgress();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _hideHudTimer?.cancel();
    _saveProgressTimer?.cancel();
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
        ? '${widget.item.title}  •  ${_currentEpisode!.displaySubtitle}'
        : widget.item.title;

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
          cursor: _showControls
              ? SystemMouseCursors.basic
              : SystemMouseCursors.none,
          child: GestureDetector(
            onTap: _togglePlayPause,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_videoController != null && _initError == null)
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
                  )
                else if (_initError != null)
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
                            'Reprodução Indisponível',
                            style: TextStyle(
                              color: EclipseColors.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _initError!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: EclipseColors.textSecondary,
                              fontSize: 13.5,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: _exitPlayer,
                            child: const Text('Voltar'),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (_isBuffering && _initError == null && _playbackError == null)
                  const Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: EclipseColors.coronaAmber,
                    ),
                  ),

                if (_playbackError != null && _initError == null)
                  Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 520),
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: EclipseColors.surface.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: EclipseColors.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: EclipseColors.coronaAmber,
                            size: 34,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Não foi possível reproduzir esta fonte',
                            style: TextStyle(
                              color: EclipseColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'A fonte pode estar temporariamente offline ou bloqueada.\n\n$_playbackError',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: EclipseColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _exitPlayer,
                            child: const Text('Escolher Outra Fonte'),
                          ),
                        ],
                      ),
                    ),
                  ),

                // HUD Overlay
                AnimatedOpacity(
                  opacity: _showControls || _initError != null ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  child: IgnorePointer(
                    ignoring: !_showControls && _initError == null,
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
                                    Text(
                                      _currentSource.displayTitle,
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
                        // Bottom controls
                        if (_initError == null)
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
