import 'package:material_ui/material_ui.dart';

import '../../core/models/media_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/eclipse_artwork.dart';
import '../../core/widgets/eclipse_network_image.dart';
import '../../core/widgets/horizontal_carousel.dart';
import '../../core/widgets/media_poster_card.dart';
import '../../state/app_controller.dart';
import '../details/details_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.scrollOffsetNotifier,
  });

  final AppController controller;
  final ValueNotifier<double> scrollOffsetNotifier;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final next = _scrollController.offset;
    if ((next - widget.scrollOffsetNotifier.value).abs() >= 1.5) {
      widget.scrollOffsetNotifier.value = next;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _openDetailsModal(MediaItem item) {
    showNetflixDetailsModal(
      context,
      controller: widget.controller,
      item: item,
    );
  }

  void _playImmediately(MediaItem item) {
    launchSmartPlayback(
      context,
      controller: widget.controller,
      item: item,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final featured = widget.controller.featuredItem;
        final filter = widget.controller.homeFilter;
        final continueWatching = filter == HomeCategoryFilter.all
            ? widget.controller.continueWatching
            : const [];
        final myList = filter == HomeCategoryFilter.all
            ? widget.controller.myList
            : const [];
        final sections = widget.controller.filteredCatalogSections;
        final hasRepos = widget.controller.repositories.isNotEmpty;

        final rowBuilders = <WidgetBuilder>[];

        if (continueWatching.isNotEmpty) {
          rowBuilders.add(
            (_) => Padding(
              padding: const EdgeInsets.only(top: 12),
              child: HorizontalCarousel(
                title: 'Continuar Assistindo',
                badge: '${continueWatching.length}',
                height: 218,
                itemCount: continueWatching.length,
                itemBuilder: (context, index) {
                  final entry = continueWatching[index];
                  final item = entry.toMediaItem();
                  final minsLeft = (entry.remainingSeconds / 60).ceil();
                  final subtitle = entry.subtitle.isNotEmpty
                      ? entry.subtitle
                      : (minsLeft > 0 ? 'Restam $minsLeft min' : 'Retomar');
                  return MediaPosterCard(
                    item: item,
                    width: 248,
                    height: 140,
                    landscape: true,
                    progressRatio: entry.progressRatio,
                    subtitleLabel: subtitle,
                    onTap: () => _openDetailsModal(item),
                    onQuickPlay: () => _playImmediately(item),
                    onRemoveProgress: () =>
                        widget.controller.removeContinueWatching(entry.key),
                  );
                },
              ),
            ),
          );
        }

        if (myList.isNotEmpty) {
          rowBuilders.add(
            (_) => Padding(
              padding: const EdgeInsets.only(top: 26),
              child: HorizontalCarousel(
                title: 'Minha Lista',
                badge: '${myList.length}',
                itemCount: myList.length,
                itemBuilder: (context, index) {
                  final item = myList[index];
                  return MediaPosterCard(
                    item: item,
                    isInMyList: true,
                    onTap: () => _openDetailsModal(item),
                    onQuickPlay: () => _playImmediately(item),
                    onToggleMyList: () => widget.controller.toggleMyList(item),
                  );
                },
              ),
            ),
          );
        }

        for (final section in sections) {
          final isLandscape = section.isLandscapeSection;
          rowBuilders.add(
            (_) => Padding(
              padding: const EdgeInsets.only(top: 26),
              child: HorizontalCarousel(
                title: section.title,
                badge: section.sourceName,
                height: isLandscape ? 222 : 312,
                itemCount: section.items.length,
                itemBuilder: (context, index) {
                  final item = section.items[index];
                  return MediaPosterCard(
                    item: item,
                    width: isLandscape ? 252 : 166,
                    height: isLandscape ? 142 : 238,
                    landscape: isLandscape,
                    isInMyList: widget.controller.isInMyList(item.id),
                    onTap: () => _openDetailsModal(item),
                    onQuickPlay: () => _playImmediately(item),
                    onToggleMyList: () => widget.controller.toggleMyList(item),
                  );
                },
              ),
            ),
          );
        }

        return CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: featured != null
                  ? _NetflixHeroBillboard(
                      item: featured,
                      isInMyList: widget.controller.isInMyList(featured.id),
                      onPlay: () => _playImmediately(featured),
                      onMoreInfo: () => _openDetailsModal(featured),
                      onToggleMyList: () =>
                          widget.controller.toggleMyList(featured),
                    )
                  : _EmptyHorizonWelcomeHero(
                      hasRepositories: hasRepos,
                      isLoading: widget.controller.isLoadingHome,
                      filter: filter,
                      scrollOffsetNotifier: widget.scrollOffsetNotifier,
                      onAddRepository: () =>
                          widget.controller.selectTab(AppTab.repositories),
                      onRefresh: widget.controller.refreshHome,
                      onResetFilter: () => widget.controller
                          .selectHomeCategory(HomeCategoryFilter.all),
                    ),
            ),

            if (widget.controller.isLoadingHome)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 40, vertical: 10),
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    color: EclipseColors.coronaGold,
                    backgroundColor: EclipseColors.surfaceElevated,
                  ),
                ),
              ),

            SliverList.builder(
              itemCount: rowBuilders.length,
              itemBuilder: (context, index) {
                final child = rowBuilders[index](context);
                // Classic Netflix overlap of the first row into the hero vignette
                if (index == 0 && featured != null) {
                  return Transform.translate(
                    offset: const Offset(0, -34),
                    child: child,
                  );
                }
                return child;
              },
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 64)),
          ],
        );
      },
    );
  }
}

class _NetflixHeroBillboard extends StatelessWidget {
  const _NetflixHeroBillboard({
    required this.item,
    required this.isInMyList,
    required this.onPlay,
    required this.onMoreInfo,
    required this.onToggleMyList,
  });

  final MediaItem item;
  final bool isInMyList;
  final VoidCallback onPlay;
  final VoidCallback onMoreInfo;
  final VoidCallback onToggleMyList;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 580,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed high-resolution widescreen backdrop (NO cluttering circles on top!)
          EclipseNetworkImage(
            url: item.effectiveBackdropUrl,
            fallbackUrl: item.channelFallbackLogoUrl,
            fit: BoxFit.cover,
            cacheWidth: 1600,
            fallback: Container(color: EclipseColors.surface),
          ),

          // Classic Netflix bottom vignette seamlessly fusing into obsidian background
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    EclipseColors.obsidian.withValues(alpha: 0.35),
                    Colors.transparent,
                    EclipseColors.obsidian.withValues(alpha: 0.55),
                    EclipseColors.obsidian,
                  ],
                  stops: const [0.0, 0.28, 0.72, 1.0],
                ),
              ),
            ),
          ),

          // Classic Netflix left-side legibility vignette
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    EclipseColors.obsidian.withValues(alpha: 0.90),
                    EclipseColors.obsidian.withValues(alpha: 0.45),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.44, 0.78],
                ),
              ),
            ),
          ),

          // Hero Title Logo, Metadata & Netflix Action Buttons
          Positioned(
            left: 44,
            right: 44,
            bottom: 72,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Transparent Movie/Series Logo (Metahub/Cinemeta) or Bold Cinema Headline
                  if (item.effectiveLogoUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: 108,
                          maxWidth: 440,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: EclipseNetworkImage(
                            url: item.effectiveLogoUrl,
                            fit: BoxFit.contain,
                            cacheWidth: 560,
                            fallback: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.displaySmall
                                  ?.copyWith(fontSize: 44),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(fontSize: 44),
                      ),
                    ),

                  // Clean metadata line
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (item.rating != null)
                        Text(
                          '★ ${item.rating!.toStringAsFixed(1)}',
                          style: const TextStyle(
                            color: EclipseColors.coronaGold,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      if (item.year != null)
                        Text(
                          item.year!,
                          style: const TextStyle(
                            color: EclipseColors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      Text(
                        item.type.singularLabelPtBr,
                        style: const TextStyle(
                          color: EclipseColors.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                      if (item.genres.isNotEmpty)
                        Text(
                          '•  ${item.genres.take(3).join(' • ')}',
                          style: const TextStyle(
                            color: EclipseColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (item.overview.isNotEmpty)
                    Text(
                      item.overview,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFE4E4E7),
                        fontSize: 15,
                        height: 1.45,
                        shadows: [
                          Shadow(blurRadius: 8, color: Colors.black87),
                        ],
                      ),
                    ),

                  const SizedBox(height: 24),

                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ElevatedButton.icon(
                        key: const Key('hero_play_button'),
                        onPressed: onPlay,
                        icon: const Icon(Icons.play_arrow_rounded, size: 24),
                        label: const Text('Assistir'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('hero_info_button'),
                        onPressed: onMoreInfo,
                        icon: const Icon(Icons.info_outline_rounded, size: 20),
                        label: const Text('Mais informações'),
                      ),
                      OutlinedButton.icon(
                        key: const Key('hero_mylist_button'),
                        onPressed: onToggleMyList,
                        icon: Icon(
                          isInMyList ? Icons.check_rounded : Icons.add_rounded,
                          size: 20,
                          color: isInMyList
                              ? EclipseColors.coronaGold
                              : EclipseColors.textPrimary,
                        ),
                        label: Text(
                          isInMyList ? 'Na Minha Lista' : 'Minha Lista',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHorizonWelcomeHero extends StatelessWidget {
  const _EmptyHorizonWelcomeHero({
    required this.hasRepositories,
    required this.isLoading,
    required this.filter,
    required this.scrollOffsetNotifier,
    required this.onAddRepository,
    required this.onRefresh,
    required this.onResetFilter,
  });

  final bool hasRepositories;
  final bool isLoading;
  final HomeCategoryFilter filter;
  final ValueNotifier<double> scrollOffsetNotifier;
  final VoidCallback onAddRepository;
  final VoidCallback onRefresh;
  final VoidCallback onResetFilter;

  @override
  Widget build(BuildContext context) {
    final isFilteredEmpty = filter != HomeCategoryFilter.all && hasRepositories;

    return SizedBox(
      height: 540,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle minimalist solar horizon glow ONLY when no backdrop is loaded
          EclipseHorizonBackdrop(
            scrollOffsetListenable: scrollOffsetNotifier,
            height: 540,
          ),

          Positioned(
            left: 56,
            right: 56,
            bottom: 84,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'ECLIPSEBOX',
                    style: TextStyle(
                      color: EclipseColors.coronaGold,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3.6,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isFilteredEmpty
                        ? 'Nenhum título nesta categoria'
                        : (hasRepositories
                              ? 'Adicione um catálogo para preencher sua Home'
                              : 'Seu cinema modular começa aqui'),
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontSize: 36,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isFilteredEmpty
                        ? 'Os repositórios ativos não possuem catálogos para esta aba no momento.'
                        : (hasRepositories
                              ? 'Os repositórios ativos são provedores de fontes (streams) ou ainda estão carregando. Adicione um catálogo como o Cinemeta para exibir filmes e séries.'
                              : 'O EclipseBox vem vazio por padrão. Cole os links dos seus repositórios (manifest.json padrão Stremio ou repo.json JS) na aba Repositórios para começar.'),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    children: [
                      if (isFilteredEmpty)
                        ElevatedButton.icon(
                          onPressed: onResetFilter,
                          icon: const Icon(Icons.home_rounded, size: 19),
                          label: const Text('Voltar para Início'),
                        )
                      else
                        ElevatedButton.icon(
                          onPressed: onAddRepository,
                          icon: const Icon(Icons.extension_outlined, size: 19),
                          label: Text(
                            hasRepositories
                                ? 'Gerenciar Repositórios'
                                : 'Adicionar Primeiro Repositório',
                          ),
                        ),
                      if (hasRepositories && !isFilteredEmpty)
                        OutlinedButton.icon(
                          onPressed: isLoading ? null : onRefresh,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Atualizar Catálogos'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
