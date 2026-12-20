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
import 'netflix_top_nav.dart';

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
  final ValueNotifier<double> _homeScrollOffset = ValueNotifier<double>(0.0);
  late bool _showingSplash;

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplashAnimation;
  }

  @override
  void dispose() {
    _homeScrollOffset.dispose();
    super.dispose();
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
              // 100% Edge-to-Edge Fullscreen Content Viewport
              Positioned.fill(
                child: IndexedStack(
                  index: tab.index,
                  children: [
                    HomeScreen(
                      controller: widget.controller,
                      scrollOffsetNotifier: _homeScrollOffset,
                    ),
                    SearchScreen(controller: widget.controller),
                    MyListScreen(controller: widget.controller),
                    HistoryScreen(controller: widget.controller),
                    RepositoriesScreen(controller: widget.controller),
                    SettingsScreen(controller: widget.controller),
                  ],
                ),
              ),

              // Floating Netflix Top Navigation Bar
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: NetflixTopNavBar(
                  controller: widget.controller,
                  scrollOffsetListenable: _homeScrollOffset,
                ),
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
