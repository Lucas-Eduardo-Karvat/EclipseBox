import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/eclipse_artwork.dart';
import '../../state/app_controller.dart';

/// Authentic Netflix-style floating top navigation bar:
/// transparent top-down gradient over the Hero Billboard at scroll 0,
/// transitioning smoothly to sleek frosted obsidian on scroll.
class NetflixTopNavBar extends StatefulWidget {
  const NetflixTopNavBar({
    super.key,
    required this.controller,
    required this.scrollOffsetListenable,
  });

  final AppController controller;
  final ValueListenable<double> scrollOffsetListenable;

  @override
  State<NetflixTopNavBar> createState() => _NetflixTopNavBarState();
}

class _NetflixTopNavBarState extends State<NetflixTopNavBar> {
  final TextEditingController _searchController = TextEditingController();
  bool _searchOpen = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isNotEmpty &&
        widget.controller.currentTab != AppTab.search) {
      widget.controller.selectTab(AppTab.search);
    }
    _debounce = Timer(const Duration(milliseconds: 300), () {
      widget.controller.search(value);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.controller,
        widget.scrollOffsetListenable,
      ]),
      builder: (context, _) {
        final tab = widget.controller.currentTab;
        final filter = widget.controller.homeFilter;
        final isScrolled =
            tab != AppTab.home || widget.scrollOffsetListenable.value > 24;
        final repoCount = widget.controller.activeRepositories.length;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          decoration: BoxDecoration(
            color: isScrolled
                ? EclipseColors.obsidian.withValues(alpha: 0.94)
                : Colors.transparent,
            gradient: isScrolled
                ? null
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      EclipseColors.obsidian.withValues(alpha: 0.88),
                      EclipseColors.obsidian.withValues(alpha: 0.35),
                      Colors.transparent,
                    ],
                  ),
            border: Border(
              bottom: BorderSide(
                color: isScrolled
                    ? EclipseColors.borderSubtle
                    : Colors.transparent,
                width: 1,
              ),
            ),
          ),
          child: Row(
            children: [
              // Brand Mark
              InkWell(
                onTap: () =>
                    widget.controller.selectHomeCategory(HomeCategoryFilter.all),
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      EclipseEmblem(size: 26),
                      SizedBox(width: 10),
                      Text(
                        'ECLIPSEBOX',
                        style: TextStyle(
                          color: EclipseColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 22),

              // Netflix Horizontal Primary Navigation (scrollable on narrow windows)
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TopNavLink(
                        key: const Key('nav_home'),
                        label: 'Início',
                        active:
                            tab == AppTab.home &&
                            filter == HomeCategoryFilter.all,
                        onTap: () => widget.controller.selectHomeCategory(
                          HomeCategoryFilter.all,
                        ),
                      ),
                      _TopNavLink(
                        key: const Key('nav_series'),
                        label: 'Séries',
                        active:
                            tab == AppTab.home &&
                            filter == HomeCategoryFilter.series,
                        onTap: () => widget.controller.selectHomeCategory(
                          HomeCategoryFilter.series,
                        ),
                      ),
                      _TopNavLink(
                        key: const Key('nav_movies'),
                        label: 'Filmes',
                        active:
                            tab == AppTab.home &&
                            filter == HomeCategoryFilter.movies,
                        onTap: () => widget.controller.selectHomeCategory(
                          HomeCategoryFilter.movies,
                        ),
                      ),
                      _TopNavLink(
                        key: const Key('nav_live'),
                        label: 'Ao Vivo',
                        active:
                            tab == AppTab.home &&
                            filter == HomeCategoryFilter.live,
                        onTap: () => widget.controller.selectHomeCategory(
                          HomeCategoryFilter.live,
                        ),
                      ),
                      _TopNavLink(
                        key: const Key('nav_mylist'),
                        label: 'Minha Lista',
                        active: tab == AppTab.myList,
                        onTap: () => widget.controller.selectTab(AppTab.myList),
                      ),
                      _TopNavLink(
                        key: const Key('nav_history'),
                        label: 'Histórico',
                        active: tab == AppTab.history,
                        onTap: () =>
                            widget.controller.selectTab(AppTab.history),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Inline Expandable Netflix Search
              if (_searchOpen || tab == AppTab.search)
                Container(
                  width: 240,
                  height: 36,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: EclipseColors.obsidian.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: EclipseColors.borderActive.withValues(alpha: 0.6),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: EclipseColors.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          autofocus: _searchOpen && tab != AppTab.search,
                          onChanged: _onSearchChanged,
                          onSubmitted: (v) {
                            widget.controller.selectTab(AppTab.search);
                            widget.controller.search(v);
                          },
                          style: const TextStyle(
                            color: EclipseColors.textPrimary,
                            fontSize: 13,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Títulos, séries, canais...',
                            hintStyle: TextStyle(
                              color: EclipseColors.textMuted,
                              fontSize: 12.5,
                            ),
                            isDense: true,
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: EclipseColors.textSecondary,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          widget.controller.search('');
                          setState(() => _searchOpen = false);
                          if (tab == AppTab.search) {
                            widget.controller.selectTab(AppTab.home);
                          }
                        },
                      ),
                    ],
                  ),
                )
              else
                IconButton(
                  key: const Key('nav_search'),
                  tooltip: 'Buscar',
                  icon: const Icon(
                    Icons.search_rounded,
                    color: EclipseColors.textPrimary,
                    size: 22,
                  ),
                  onPressed: () {
                    setState(() => _searchOpen = true);
                    widget.controller.selectTab(AppTab.search);
                  },
                ),

              // Repositories Pill Button
              Padding(
                padding: const EdgeInsets.only(left: 4, right: 6),
                child: InkWell(
                  key: const Key('nav_repositories'),
                  onTap: () => widget.controller.selectTab(AppTab.repositories),
                  borderRadius: BorderRadius.circular(99),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: tab == AppTab.repositories
                          ? EclipseColors.coronaAmber.withValues(alpha: 0.18)
                          : EclipseColors.surfaceElevated.withValues(
                              alpha: 0.72,
                            ),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: tab == AppTab.repositories
                            ? EclipseColors.coronaGold
                            : EclipseColors.borderSubtle,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.extension_outlined,
                          size: 16,
                          color: tab == AppTab.repositories
                              ? EclipseColors.coronaGold
                              : EclipseColors.textPrimary,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          repoCount > 0
                              ? 'Repositórios ($repoCount)'
                              : 'Repositórios',
                          style: TextStyle(
                            color: tab == AppTab.repositories
                                ? EclipseColors.coronaGold
                                : EclipseColors.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Settings Button
              IconButton(
                key: const Key('nav_settings'),
                tooltip: 'Configurações',
                icon: Icon(
                  Icons.tune_rounded,
                  color: tab == AppTab.settings
                      ? EclipseColors.coronaGold
                      : EclipseColors.textPrimary,
                  size: 21,
                ),
                onPressed: () => widget.controller.selectTab(AppTab.settings),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TopNavLink extends StatefulWidget {
  const _TopNavLink({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  State<_TopNavLink> createState() => _TopNavLinkState();
}

class _TopNavLinkState extends State<_TopNavLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.active
                      ? EclipseColors.textPrimary
                      : (_hovered
                            ? EclipseColors.textPrimary
                            : EclipseColors.textSecondary),
                  fontSize: 13.5,
                  fontWeight: widget.active ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: widget.active ? 16 : 0,
                height: 2,
                decoration: BoxDecoration(
                  color: EclipseColors.coronaGold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
