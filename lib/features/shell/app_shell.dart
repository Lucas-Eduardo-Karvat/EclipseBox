import 'package:material_ui/material_ui.dart';

import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/eclipse_artwork.dart';
import '../../state/app_controller.dart';
import '../home/home_screen.dart';
import '../library/history_screen.dart';
import '../library/my_list_screen.dart';
import '../repositories/repositories_screen.dart';
import '../search/search_screen.dart';
import '../settings/settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.controller,
    this.showSplashAnimation = true,
  });

  final AppController controller;
  final bool showSplashAnimation;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late bool _showingSplash;

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplashAnimation;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final tab = widget.controller.currentTab;
        return Scaffold(
          backgroundColor: EclipseColors.obsidian,
          body: Stack(
            children: [
              Row(
                children: [
                  _EclipseSidebar(
                    currentTab: tab,
                    repoCount: widget.controller.activeRepositories.length,
                    onSelect: widget.controller.selectTab,
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: tab.index,
                      children: [
                        HomeScreen(controller: widget.controller),
                        SearchScreen(controller: widget.controller),
                        MyListScreen(controller: widget.controller),
                        HistoryScreen(controller: widget.controller),
                        RepositoriesScreen(controller: widget.controller),
                        SettingsScreen(controller: widget.controller),
                      ],
                    ),
                  ),
                ],
              ),
              if (_showingSplash)
                EclipseSplashOverlay(
                  onCompleted: () {
                    if (mounted) setState(() => _showingSplash = false);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _EclipseSidebar extends StatelessWidget {
  const _EclipseSidebar({
    required this.currentTab,
    required this.repoCount,
    required this.onSelect,
  });

  final AppTab currentTab;
  final int repoCount;
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 214,
      decoration: const BoxDecoration(
        color: EclipseColors.surface,
        border: Border(
          right: BorderSide(color: EclipseColors.borderSubtle, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 28),
            child: Row(
              children: [
                const EclipseEmblem(size: 32),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'ECLIPSEBOX',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: EclipseColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _NavItem(
            key: const Key('nav_home'),
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: 'Início',
            selected: currentTab == AppTab.home,
            onTap: () => onSelect(AppTab.home),
          ),
          _NavItem(
            key: const Key('nav_search'),
            icon: Icons.search_rounded,
            activeIcon: Icons.search_rounded,
            label: 'Buscar',
            selected: currentTab == AppTab.search,
            onTap: () => onSelect(AppTab.search),
          ),
          _NavItem(
            key: const Key('nav_mylist'),
            icon: Icons.bookmark_border_rounded,
            activeIcon: Icons.bookmark_rounded,
            label: 'Minha Lista',
            selected: currentTab == AppTab.myList,
            onTap: () => onSelect(AppTab.myList),
          ),
          _NavItem(
            key: const Key('nav_history'),
            icon: Icons.history_rounded,
            activeIcon: Icons.history_rounded,
            label: 'Histórico',
            selected: currentTab == AppTab.history,
            onTap: () => onSelect(AppTab.history),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Divider(),
          ),
          _NavItem(
            key: const Key('nav_repositories'),
            icon: Icons.extension_outlined,
            activeIcon: Icons.extension_rounded,
            label: 'Repositórios',
            badge: repoCount > 0 ? '$repoCount' : null,
            selected: currentTab == AppTab.repositories,
            onTap: () => onSelect(AppTab.repositories),
          ),
          _NavItem(
            key: const Key('nav_settings'),
            icon: Icons.tune_rounded,
            activeIcon: Icons.tune_rounded,
            label: 'Configurações',
            selected: currentTab == AppTab.settings,
            onTap: () => onSelect(AppTab.settings),
          ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Text(
              'v0.1.0 • Desktop',
              style: TextStyle(
                color: EclipseColors.textMuted,
                fontSize: 11,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? EclipseColors.coronaAmber.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: selected
                  ? EclipseColors.coronaAmber.withValues(alpha: 0.45)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                selected ? activeIcon : icon,
                size: 19,
                color: selected
                    ? EclipseColors.coronaGold
                    : EclipseColors.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? EclipseColors.textPrimary
                        : EclipseColors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: EclipseColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: EclipseColors.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    badge!,
                    style: const TextStyle(
                      color: EclipseColors.coronaGold,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
