import 'package:flutter/foundation.dart';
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
  const HomeScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollOffset = ValueNotifier<double>(0.0);
  final ValueNotifier<Offset> _pointerOffset = ValueNotifier<Offset>(
    Offset.zero,
  );

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    final next = _scrollController.offset;
    if ((next - _scrollOffset.value).abs() >= 1.0) {
      _scrollOffset.value = next;
    }
  }

  void _onPointerHover(PointerEvent event) {
    // Only apply subtle pointer parallax when near top hero
    if (_scrollOffset.value > 380) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(event.position);
    final nx = ((local.dx / box.size.width) * 2 - 1).clamp(-1.0, 1.0);
    final ny = ((local.dy / 460.0) * 2 - 1).clamp(-1.0, 1.0);
    final next = Offset(nx, ny);
    if ((next - _pointerOffset.value).distance >= 0.025) {
      _pointerOffset.value = next;
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _scrollOffset.dispose();
    _pointerOffset.dispose();
    super.dispose();
  }

  void _openDetails(MediaItem item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DetailsScreen(
          controller: widget.controller,
          initialItem: item,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final featured = widget.controller.featuredItem;
        final continueWatching = widget.controller.continueWatching;
        final myList = widget.controller.myList;
        final sections = widget.controller.catalogSections;
        final hasRepos = widget.controller.repositories.isNotEmpty;

        // Build lightweight descriptors for lazy SliverList.builder
        final rowBuilders = <WidgetBuilder>[];

        if (continueWatching.isNotEmpty) {
          rowBuilders.add(
            (_) => Padding(
              padding: const EdgeInsets.only(top: 16),
              child: HorizontalCarousel(
                title: 'Continuar Assistindo',
                badge: '${continueWatching.length}',
                height: 220,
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
                    onTap: () => _openDetails(item),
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
              padding: const EdgeInsets.only(top: 28),
              child: HorizontalCarousel(
                title: 'Minha Lista',
                badge: '${myList.length}',
                itemCount: myList.length,
                itemBuilder: (context, index) {
                  final item = myList[index];
                  return MediaPosterCard(
                    item: item,
                    isInMyList: true,
                    onTap: () => _openDetails(item),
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
              padding: const EdgeInsets.only(top: 28),
              child: HorizontalCarousel(
                title: section.title,
                badge: section.sourceName,
                height: isLandscape ? 216 : 304,
                itemCount: section.items.length,
                itemBuilder: (context, index) {
                  final item = section.items[index];
                  return MediaPosterCard(
                    item: item,
                    width: isLandscape ? 248 : 164,
                    height: isLandscape ? 140 : 246,
                    landscape: isLandscape,
                    isInMyList: widget.controller.isInMyList(item.id),
                    onTap: () => _openDetails(item),
                    onToggleMyList: () => widget.controller.toggleMyList(item),
                  );
                },
              ),
            ),
          );
        }

        return MouseRegion(
          onHover: _onPointerHover,
          onExit: (_) => _pointerOffset.value = Offset.zero,
          child: Stack(
            children: [
              // Interactive Eclipse Scroll Parallax Stage (RepaintBoundary isolated)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(
                  child: EclipseInteractiveBackdrop(
                    scrollOffsetListenable: _scrollOffset,
                    pointerListenable: _pointerOffset,
                    height: 460,
                  ),
                ),
              ),

              CustomScrollView(
                controller: _scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: featured != null
                        ? _FeaturedHeroBanner(
                            item: featured,
                            isInMyList: widget.controller.isInMyList(
                              featured.id,
                            ),
                            scrollOffsetListenable: _scrollOffset,
                            onPlayOrDetails: () => _openDetails(featured),
                            onToggleMyList: () =>
                                widget.controller.toggleMyList(featured),
                          )
                        : _EmptyEclipseHero(
                            hasRepositories: hasRepos,
                            isLoading: widget.controller.isLoadingHome,
                            onAddRepository: () => widget.controller.selectTab(
                              AppTab.repositories,
                            ),
                            onRefresh: widget.controller.refreshHome,
                          ),
                  ),

                  if (widget.controller.isLoadingHome)
                    const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 14,
                        ),
                        child: LinearProgressIndicator(
                          minHeight: 2,
                          color: EclipseColors.coronaAmber,
                          backgroundColor: EclipseColors.surfaceElevated,
                        ),
                      ),
                    ),

                  SliverList.builder(
                    itemCount: rowBuilders.length,
                    itemBuilder: (context, index) => rowBuilders[index](context),
                  ),

                  const SliverToBoxAdapter(child: SizedBox(height: 56)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FeaturedHeroBanner extends StatelessWidget {
  const _FeaturedHeroBanner({
    required this.item,
    required this.isInMyList,
    required this.scrollOffsetListenable,
    required this.onPlayOrDetails,
    required this.onToggleMyList,
  });

  final MediaItem item;
  final bool isInMyList;
  final ValueListenable<double> scrollOffsetListenable;
  final VoidCallback onPlayOrDetails;
  final VoidCallback onToggleMyList;

  @override
  Widget build(BuildContext context) {
    final imageUrl = item.backdropUrl ?? item.posterUrl;

    return SizedBox(
      height: 450,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (imageUrl != null && imageUrl.isNotEmpty)
            RepaintBoundary(
              child: ValueListenableBuilder<double>(
                valueListenable: scrollOffsetListenable,
                builder: (context, offset, child) {
                  final parallaxY = (offset * 0.22).clamp(0.0, 84.0);
                  return Transform.translate(
                    offset: Offset(0, -parallaxY),
                    child: child,
                  );
                },
                child: Opacity(
                  opacity: 0.42,
                  child: EclipseNetworkImage(
                    url: imageUrl,
                    fit: BoxFit.cover,
                    cacheWidth: 1280,
                  ),
                ),
              ),
            ),

          // Smooth vignette into Obsidian background so Eclipse rings shine through
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    EclipseColors.obsidian.withValues(alpha: 0.20),
                    EclipseColors.obsidian.withValues(alpha: 0.45),
                    EclipseColors.obsidian,
                  ],
                  stops: const [0.0, 0.62, 1.0],
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    EclipseColors.obsidian.withValues(alpha: 0.90),
                    EclipseColors.obsidian.withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),

          Positioned(
            left: 36,
            right: 36,
            bottom: 32,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: EclipseColors.obsidian.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: EclipseColors.coronaAmber.withValues(alpha: 0.55),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'EM DESTAQUE • ${item.type.singularLabelPtBr.toUpperCase()}',
                    style: const TextStyle(
                      color: EclipseColors.coronaGold,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontSize: 38,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (item.overview.isNotEmpty)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 580),
                    child: Text(
                      item.overview,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    ElevatedButton.icon(
                      onPressed: onPlayOrDetails,
                      icon: const Icon(Icons.play_arrow_rounded, size: 22),
                      label: const Text('Assistir'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onPlayOrDetails,
                      icon: const Icon(Icons.info_outline_rounded, size: 18),
                      label: const Text('Mais Informações'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onToggleMyList,
                      icon: Icon(
                        isInMyList ? Icons.check_rounded : Icons.add_rounded,
                        size: 18,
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
        ],
      ),
    );
  }
}

class _EmptyEclipseHero extends StatelessWidget {
  const _EmptyEclipseHero({
    required this.hasRepositories,
    required this.isLoading,
    required this.onAddRepository,
    required this.onRefresh,
  });

  final bool hasRepositories;
  final bool isLoading;
  final VoidCallback onAddRepository;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 490,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 40),
      alignment: Alignment.bottomLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 640),
        margin: const EdgeInsets.only(bottom: 34),
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: EclipseColors.surface.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: EclipseColors.borderSubtle, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'ECLIPSEBOX',
              style: TextStyle(
                color: EclipseColors.coronaGold,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 3.2,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              hasRepositories
                  ? 'Nenhum catálogo carregado ainda'
                  : 'Seu cinema modular começa aqui',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 28,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              hasRepositories
                  ? 'Os repositórios ativos são apenas provedores de streams (sem catálogo próprio) ou ainda estão carregando. Adicione um catálogo (ex.: Cinemeta) para ver filmes e séries na Home.'
                  : 'O EclipseBox vem vazio por padrão. Cole o link de um repositório (manifest.json padrão Stremio ou repo.json com plugins JS) para preencher sua Home com filmes, séries e canais.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 22),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: onAddRepository,
                  icon: const Icon(Icons.extension_outlined, size: 18),
                  label: Text(
                    hasRepositories
                        ? 'Gerenciar Repositórios'
                        : 'Adicionar Primeiro Repositório',
                  ),
                ),
                if (hasRepositories)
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
    );
  }
}
