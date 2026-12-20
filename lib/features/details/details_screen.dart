import 'package:material_ui/material_ui.dart';

import '../../core/models/media_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/eclipse_network_image.dart';
import '../../state/app_controller.dart';
import '../player/player_screen.dart';

class DetailsScreen extends StatefulWidget {
  const DetailsScreen({
    super.key,
    required this.controller,
    required this.initialItem,
  });

  final AppController controller;
  final MediaItem initialItem;

  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late MediaItem _item;
  bool _loadingMeta = true;
  int _selectedSeason = 1;

  @override
  void initState() {
    super.initState();
    _item = widget.initialItem;
    _loadDetails();
  }

  Future<void> _loadDetails() async {
    final detailed = await widget.controller.loadItemDetails(widget.initialItem);
    if (!mounted) return;
    final seasons = _extractSeasons(detailed.episodes);
    setState(() {
      _item = detailed;
      _loadingMeta = false;
      if (seasons.isNotEmpty) {
        _selectedSeason = seasons.first;
      }
    });
  }

  List<int> _extractSeasons(List<EpisodeItem> episodes) {
    final set = episodes.map((e) => e.season).toSet().toList()..sort();
    return set;
  }

  Future<void> _openStreamPicker({EpisodeItem? episode}) async {
    final targetEpisode = episode ?? (_item.episodes.isNotEmpty ? _item.episodes.first : null);
    final savedProgress = widget.controller.progressFor(
      _item.id,
      episodeId: targetEpisode?.id,
    );

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return _StreamPickerDialog(
          controller: widget.controller,
          item: _item,
          episode: targetEpisode,
          onSelectStream: (source, subtitles) {
            Navigator.of(ctx).pop();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PlayerScreen(
                  controller: widget.controller,
                  item: _item,
                  episode: targetEpisode,
                  allEpisodes: _item.episodes,
                  streamSource: source,
                  externalSubtitles: subtitles,
                  initialPositionSeconds: savedProgress?.positionSeconds ?? 0,
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final inMyList = widget.controller.isInMyList(_item.id);
        final latestProgress = widget.controller.latestProgressForMedia(_item.id);
        final seasons = _extractSeasons(_item.episodes);
        final seasonEpisodes = _item.episodes
            .where((e) => e.season == _selectedSeason)
            .toList();

        final backdrop = _item.backdropUrl ?? _item.posterUrl;

        return Scaffold(
          backgroundColor: EclipseColors.obsidian,
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 440,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      EclipseNetworkImage(
                        url: backdrop,
                        fit: BoxFit.cover,
                        cacheWidth: 1280,
                        fallback: Container(color: EclipseColors.surface),
                      ),

                      // Vignette gradient
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              EclipseColors.obsidian.withValues(alpha: 0.45),
                              EclipseColors.obsidian.withValues(alpha: 0.65),
                              EclipseColors.obsidian,
                            ],
                            stops: const [0.0, 0.58, 1.0],
                          ),
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              EclipseColors.obsidian.withValues(alpha: 0.92),
                              EclipseColors.obsidian.withValues(alpha: 0.35),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),

                      // Back Button
                      Positioned(
                        top: 24,
                        left: 24,
                        child: InkWell(
                          onTap: () => Navigator.of(context).pop(),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: EclipseColors.obsidian.withValues(
                                alpha: 0.78,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: EclipseColors.borderSubtle,
                                width: 1,
                              ),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.arrow_back_rounded,
                                  size: 18,
                                  color: EclipseColors.textPrimary,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Voltar',
                                  style: TextStyle(
                                    color: EclipseColors.textPrimary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Metadata Overlay
                      Positioned(
                        left: 40,
                        right: 40,
                        bottom: 24,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (_item.posterUrl != null &&
                                _item.posterUrl!.isNotEmpty)
                              Container(
                                width: _item.prefersLandscapeCard ? 240 : 150,
                                height: _item.prefersLandscapeCard ? 140 : 225,
                                margin: const EdgeInsets.only(right: 28),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: EclipseColors.borderSubtle,
                                    width: 1,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: EclipseNetworkImage(
                                  url: _item.posterUrl,
                                  fit: BoxFit.cover,
                                  cacheWidth: 480,
                                  fallback: EclipsePlaceholderArtwork(
                                    title: _item.title,
                                    type: _item.type,
                                  ),
                                ),
                              ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _item.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .displaySmall
                                        ?.copyWith(fontSize: 34),
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 6,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (_item.rating != null)
                                        _MetaPill(
                                          icon: Icons.star_rounded,
                                          iconColor: EclipseColors.coronaGold,
                                          label: _item.rating!.toStringAsFixed(1),
                                        ),
                                      if (_item.year != null)
                                        _MetaPill(label: _item.year!),
                                      if (_item.runtime != null)
                                        _MetaPill(label: _item.runtime!),
                                      _MetaPill(
                                        label: _item.type.singularLabelPtBr,
                                      ),
                                      ..._item.genres
                                          .take(4)
                                          .map((g) => _MetaPill(label: g)),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  if (_item.overview.isNotEmpty)
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 740,
                                      ),
                                      child: Text(
                                        _item.overview,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(fontSize: 14.5),
                                      ),
                                    ),
                                  const SizedBox(height: 20),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 10,
                                    children: [
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          EpisodeItem? resumeEp;
                                          if (latestProgress?.episodeId !=
                                              null) {
                                            for (final ep in _item.episodes) {
                                              if (ep.id ==
                                                  latestProgress!.episodeId) {
                                                resumeEp = ep;
                                                break;
                                              }
                                            }
                                          }
                                          _openStreamPicker(episode: resumeEp);
                                        },
                                        icon: const Icon(
                                          Icons.play_arrow_rounded,
                                          size: 22,
                                        ),
                                        label: Text(
                                          latestProgress != null
                                              ? (latestProgress
                                                        .subtitle
                                                        .isNotEmpty
                                                    ? 'Continuar ${latestProgress.subtitle.split(' • ').first}'
                                                    : 'Continuar Assistindo')
                                              : 'Assistir',
                                        ),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () => widget.controller
                                            .toggleMyList(_item),
                                        icon: Icon(
                                          inMyList
                                              ? Icons.check_rounded
                                              : Icons.add_rounded,
                                          color: inMyList
                                              ? EclipseColors.coronaGold
                                              : EclipseColors.textPrimary,
                                        ),
                                        label: Text(
                                          inMyList
                                              ? 'Na Minha Lista'
                                              : 'Minha Lista',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              if (_loadingMeta)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: EclipseColors.coronaAmber,
                      ),
                    ),
                  ),
                ),

              // Seasons & Episodes Section
              if (!_loadingMeta && seasons.isNotEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(40, 12, 40, 48),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Row(
                        children: [
                          Text(
                            'Episódios',
                            style: Theme.of(context).textTheme.headlineMedium
                                ?.copyWith(fontSize: 22),
                          ),
                          const SizedBox(width: 20),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: EclipseColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: EclipseColors.borderSubtle,
                                width: 1,
                              ),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<int>(
                                value: _selectedSeason,
                                dropdownColor: EclipseColors.surfaceElevated,
                                items: seasons
                                    .map(
                                      (s) => DropdownMenuItem<int>(
                                        value: s,
                                        child: Text(
                                          s == 0
                                              ? 'Especiais'
                                              : 'Temporada $s',
                                          style: const TextStyle(fontSize: 13.5),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedSeason = val);
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            '${seasonEpisodes.length} episódios',
                            style: const TextStyle(
                              color: EclipseColors.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      ...seasonEpisodes.map((ep) {
                        final epProgress = widget.controller.progressFor(
                          _item.id,
                          episodeId: ep.id,
                        );
                        return _EpisodeRowCard(
                          episode: ep,
                          progressRatio: epProgress?.progressRatio,
                          onPlay: () => _openStreamPicker(episode: ep),
                        );
                      }),
                    ]),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, this.icon, this.iconColor});

  final String label;
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: EclipseColors.surfaceElevated.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: EclipseColors.borderSubtle, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: iconColor ?? EclipseColors.textPrimary),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              color: EclipseColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _EpisodeRowCard extends StatefulWidget {
  const _EpisodeRowCard({
    required this.episode,
    required this.onPlay,
    this.progressRatio,
  });

  final EpisodeItem episode;
  final VoidCallback onPlay;
  final double? progressRatio;

  @override
  State<_EpisodeRowCard> createState() => _EpisodeRowCardState();
}

class _EpisodeRowCardState extends State<_EpisodeRowCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPlay,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _hovered
                ? EclipseColors.surfaceElevated
                : EclipseColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _hovered
                  ? EclipseColors.borderActive
                  : EclipseColors.borderSubtle,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 32,
                child: Text(
                  '${widget.episode.episode}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _hovered
                        ? EclipseColors.coronaGold
                        : EclipseColors.textMuted,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 160,
                height: 92,
                decoration: BoxDecoration(
                  color: EclipseColors.card,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: EclipseColors.borderSubtle,
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    EclipseNetworkImage(
                      url: widget.episode.thumbnailUrl,
                      fit: BoxFit.cover,
                      cacheWidth: 320,
                      fallback: const Center(
                        child: Icon(
                          Icons.play_circle_outline_rounded,
                          color: EclipseColors.textMuted,
                          size: 28,
                        ),
                      ),
                    ),
                    if (_hovered)
                      Container(
                        color: Colors.black45,
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: EclipseColors.coronaGold,
                          size: 34,
                        ),
                      ),
                    if (widget.progressRatio != null &&
                        widget.progressRatio! > 0)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          height: 3,
                          color: Colors.white24,
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: widget.progressRatio!.clamp(0.05, 1.0),
                            child: Container(color: EclipseColors.coronaAmber),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.episode.title,
                      style: const TextStyle(
                        color: EclipseColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (widget.episode.overview.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        widget.episode.overview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: EclipseColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StreamPickerDialog extends StatefulWidget {
  const _StreamPickerDialog({
    required this.controller,
    required this.item,
    required this.episode,
    required this.onSelectStream,
  });

  final AppController controller;
  final MediaItem item;
  final EpisodeItem? episode;
  final void Function(StreamSource source, List<SubtitleTrackInfo> subs)
  onSelectStream;

  @override
  State<_StreamPickerDialog> createState() => _StreamPickerDialogState();
}

class _StreamPickerDialogState extends State<_StreamPickerDialog> {
  bool _loading = true;
  List<StreamSource> _streams = const [];
  List<SubtitleTrackInfo> _subtitles = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      widget.controller.loadStreamsFor(widget.item, episode: widget.episode),
      widget.controller.loadSubtitlesFor(widget.item, episode: widget.episode),
    ]);
    if (!mounted) return;
    setState(() {
      _streams = results[0] as List<StreamSource>;
      _subtitles = results[1] as List<SubtitleTrackInfo>;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final subtitleLabel = widget.episode?.displaySubtitle ?? widget.item.title;
    return AlertDialog(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Selecionar Fonte de Reprodução'),
          const SizedBox(height: 4),
          Text(
            subtitleLabel,
            style: const TextStyle(
              color: EclipseColors.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.normal,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 340,
        child: _loading
            ? const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(
                      strokeWidth: 2,
                      color: EclipseColors.coronaAmber,
                    ),
                    SizedBox(height: 14),
                    Text(
                      'Consultando repositórios ativos...\n(Fontes ao vivo podem levar até 20 segundos)',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: EclipseColors.textSecondary),
                    ),
                  ],
                ),
              )
            : _streams.isEmpty
            ? const Center(
                child: Text(
                  'Nenhuma fonte retornada pelos repositórios ativos.\n'
                  'Adicione ou ative um repositório com provedor de streams.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: EclipseColors.textSecondary),
                ),
              )
            : ListView.separated(
                itemCount: _streams.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final stream = _streams[index];
                  return InkWell(
                    onTap: () => widget.onSelectStream(stream, _subtitles),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: EclipseColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: EclipseColors.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            stream.isDirectPlayable
                                ? Icons.play_circle_outline_rounded
                                : Icons.hub_outlined,
                            color: stream.isDirectPlayable
                                ? EclipseColors.coronaGold
                                : EclipseColors.textMuted,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stream.displayTitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: EclipseColors.textPrimary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${stream.addonName} • ${stream.isDirectPlayable ? "Stream Direto" : (stream.isTorrent ? "Torrent / Magnet" : "Link Externo")}',
                                  style: const TextStyle(
                                    color: EclipseColors.textMuted,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            color: EclipseColors.textMuted,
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
      ],
    );
  }
}
