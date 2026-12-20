import 'package:material_ui/material_ui.dart';

import '../../core/models/media_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/eclipse_network_image.dart';
import '../../state/app_controller.dart';
import '../player/player_screen.dart';

/// Opens a centered Netflix-style floating details modal over a darkened backdrop.
Future<void> showNetflixDetailsModal(
  BuildContext context, {
  required AppController controller,
  required MediaItem item,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.78),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 920, maxHeight: 820),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Container(
            decoration: BoxDecoration(
              color: EclipseColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: EclipseColors.borderSubtle, width: 1),
            ),
            child: DetailsModalContent(
              controller: controller,
              initialItem: item,
              onClose: () => Navigator.of(ctx).pop(),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Immediately launches zero-click auto-play for a movie, series, episode, or live channel.
void launchSmartPlayback(
  BuildContext context, {
  required AppController controller,
  required MediaItem item,
  EpisodeItem? episode,
  List<EpisodeItem>? allEpisodes,
}) {
  final saved = episode != null
      ? controller.progressFor(item.id, episodeId: episode.id)
      : controller.latestProgressForMedia(item.id);

  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlayerScreen(
        controller: controller,
        item: item,
        episode: episode,
        allEpisodes: allEpisodes ?? item.episodes,
        initialPositionSeconds: saved?.positionSeconds ?? 0,
      ),
    ),
  );
}

class DetailsModalContent extends StatefulWidget {
  const DetailsModalContent({
    super.key,
    required this.controller,
    required this.initialItem,
    required this.onClose,
  });

  final AppController controller;
  final MediaItem initialItem;
  final VoidCallback onClose;

  @override
  State<DetailsModalContent> createState() => _DetailsModalContentState();
}

class _DetailsModalContentState extends State<DetailsModalContent> {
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
    final detailed = await widget.controller.loadItemDetails(
      widget.initialItem,
    );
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
    return episodes.map((e) => e.season).toSet().toList()..sort();
  }

  void _playNow({EpisodeItem? episode}) {
    EpisodeItem? targetEpisode = episode;
    if (targetEpisode == null && _item.episodes.isNotEmpty) {
      final latest = widget.controller.latestProgressForMedia(_item.id);
      if (latest?.episodeId != null) {
        targetEpisode = _item.episodes.firstWhere(
          (e) => e.id == latest!.episodeId,
          orElse: () => _item.episodes.first,
        );
      } else {
        targetEpisode = _item.episodes.first;
      }
    }

    launchSmartPlayback(
      context,
      controller: widget.controller,
      item: _item,
      episode: targetEpisode,
      allEpisodes: _item.episodes,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final inMyList = widget.controller.isInMyList(_item.id);
        final latestProgress = widget.controller.latestProgressForMedia(
          _item.id,
        );
        final seasons = _extractSeasons(_item.episodes);
        final seasonEpisodes = _item.episodes
            .where((e) => e.season == _selectedSeason)
            .toList();

        return CustomScrollView(
          slivers: [
            // Netflix Modal Widescreen Hero Header
            SliverToBoxAdapter(
              child: SizedBox(
                height: 390,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    EclipseNetworkImage(
                      url: _item.effectiveBackdropUrl,
                      fallbackUrl: _item.channelFallbackLogoUrl,
                      fit: BoxFit.cover,
                      cacheWidth: 1080,
                      fallback: Container(color: EclipseColors.card),
                    ),

                    // Vignette fade into modal surface
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.25),
                            EclipseColors.surface.withValues(alpha: 0.45),
                            EclipseColors.surface,
                          ],
                          stops: const [0.0, 0.62, 1.0],
                        ),
                      ),
                    ),

                    // Circular Close Button top-right (classic Netflix modal)
                    Positioned(
                      top: 16,
                      right: 16,
                      child: InkWell(
                        key: const Key('modal_close_button'),
                        onTap: widget.onClose,
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: EclipseColors.obsidian.withValues(
                              alpha: 0.85,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: EclipseColors.borderSubtle,
                              width: 1,
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: EclipseColors.textPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                    ),

                    // Logo/Title + Primary Play Bar at bottom of backdrop
                    Positioned(
                      left: 36,
                      right: 36,
                      bottom: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_item.effectiveLogoUrl != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 84,
                                  maxWidth: 380,
                                ),
                                child: EclipseNetworkImage(
                                  url: _item.effectiveLogoUrl,
                                  fit: BoxFit.contain,
                                  cacheWidth: 500,
                                  fallback: Text(
                                    _item.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .displaySmall
                                        ?.copyWith(fontSize: 32),
                                  ),
                                ),
                              ),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(
                                _item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .displaySmall
                                    ?.copyWith(fontSize: 32),
                              ),
                            ),
                          Row(
                            children: [
                              ElevatedButton.icon(
                                key: const Key('modal_play_button'),
                                onPressed: () => _playNow(),
                                icon: const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 24,
                                ),
                                label: Text(
                                  latestProgress != null &&
                                          latestProgress.subtitle.isNotEmpty
                                      ? 'Continuar ${latestProgress.subtitle.split(' • ').first}'
                                      : 'Assistir',
                                ),
                              ),
                              const SizedBox(width: 12),
                              Tooltip(
                                message: inMyList
                                    ? 'Remover da Minha Lista'
                                    : 'Adicionar à Minha Lista',
                                child: InkWell(
                                  onTap: () =>
                                      widget.controller.toggleMyList(_item),
                                  borderRadius: BorderRadius.circular(24),
                                  child: Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: EclipseColors.surfaceElevated
                                          .withValues(alpha: 0.85),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: inMyList
                                            ? EclipseColors.coronaGold
                                            : const Color(0x44FFFFFF),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Icon(
                                      inMyList
                                          ? Icons.check_rounded
                                          : Icons.add_rounded,
                                      color: inMyList
                                          ? EclipseColors.coronaGold
                                          : EclipseColors.textPrimary,
                                      size: 22,
                                    ),
                                  ),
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
            ),

            // Two-Column Netflix Metadata Section
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(36, 12, 36, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 7,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (_item.rating != null)
                                Text(
                                  '★ ${_item.rating!.toStringAsFixed(1)}',
                                  style: const TextStyle(
                                    color: EclipseColors.coronaGold,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              if (_item.year != null)
                                Text(
                                  _item.year!,
                                  style: const TextStyle(
                                    color: EclipseColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                              if (seasons.isNotEmpty)
                                Text(
                                  '${seasons.length} ${seasons.length == 1 ? "temporada" : "temporadas"}',
                                  style: const TextStyle(
                                    color: EclipseColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                )
                              else if (_item.runtime != null)
                                Text(
                                  _item.runtime!,
                                  style: const TextStyle(
                                    color: EclipseColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: const Color(0x44FFFFFF),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  _item.type == MediaType.live ? 'AO VIVO' : 'HD',
                                  style: const TextStyle(
                                    color: EclipseColors.textSecondary,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            _item.overview.isNotEmpty
                                ? _item.overview
                                : 'Clique em Assistir para iniciar a reprodução automática com a melhor fonte disponível.',
                            style: const TextStyle(
                              color: EclipseColors.textPrimary,
                              fontSize: 14.5,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_item.genres.isNotEmpty)
                            _SideMetaLine(
                              label: 'Gêneros: ',
                              value: _item.genres.join(', '),
                            ),
                          const SizedBox(height: 8),
                          _SideMetaLine(
                            label: 'Categoria: ',
                            value: _item.type.singularLabelPtBr,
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
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: EclipseColors.coronaGold,
                    ),
                  ),
                ),
              ),

            // Netflix Season & Episode List
            if (!_loadingMeta && seasons.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(36, 4, 36, 36),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    const Divider(),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Text(
                          'Episódios',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontSize: 21),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: EclipseColors.surfaceElevated,
                            borderRadius: BorderRadius.circular(6),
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
                                        s == 0 ? 'Especiais' : 'Temporada $s',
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
                      ],
                    ),
                    const SizedBox(height: 16),
                    ...seasonEpisodes.map((ep) {
                      final epProgress = widget.controller.progressFor(
                        _item.id,
                        episodeId: ep.id,
                      );
                      return _NetflixEpisodeRow(
                        episode: ep,
                        progressRatio: epProgress?.progressRatio,
                        onPlay: () => _playNow(episode: ep),
                      );
                    }),
                  ]),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SideMetaLine extends StatelessWidget {
  const _SideMetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 12.5, height: 1.45),
        children: [
          TextSpan(
            text: label,
            style: const TextStyle(color: EclipseColors.textMuted),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(color: EclipseColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _NetflixEpisodeRow extends StatefulWidget {
  const _NetflixEpisodeRow({
    required this.episode,
    required this.onPlay,
    this.progressRatio,
  });

  final EpisodeItem episode;
  final VoidCallback onPlay;
  final double? progressRatio;

  @override
  State<_NetflixEpisodeRow> createState() => _NetflixEpisodeRowState();
}

class _NetflixEpisodeRowState extends State<_NetflixEpisodeRow> {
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
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: _hovered
                ? EclipseColors.surfaceElevated
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: const Border(
              bottom: BorderSide(color: EclipseColors.borderSubtle, width: 1),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 30,
                child: Text(
                  '${widget.episode.episode}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _hovered
                        ? EclipseColors.textPrimary
                        : EclipseColors.textSecondary,
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 148,
                height: 84,
                decoration: BoxDecoration(
                  color: EclipseColors.card,
                  borderRadius: BorderRadius.circular(6),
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
                          size: 26,
                        ),
                      ),
                    ),
                    if (_hovered)
                      Container(
                        color: Colors.black45,
                        alignment: Alignment.center,
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: EclipseColors.obsidian.withValues(
                              alpha: 0.78,
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: EclipseColors.playWhite,
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: EclipseColors.playWhite,
                            size: 22,
                          ),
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
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.episode.title,
                      style: const TextStyle(
                        color: EclipseColors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (widget.episode.overview.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        widget.episode.overview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: EclipseColors.textSecondary,
                          fontSize: 12.5,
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
