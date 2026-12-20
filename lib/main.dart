import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

import 'core/database/app_database.dart';
import 'core/theme/eclipse_theme.dart';
import 'features/shell/app_shell.dart';
import 'services/repository_aggregator.dart';
import 'state/app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    MediaKit.ensureInitialized();
  } catch (_) {
    // Allow app UI to launch cleanly even if libmpv is not yet installed.
  }

  final controller = AppController(
    database: AppDatabase(),
    aggregator: RepositoryAggregator(),
  );
  await controller.initialize();

  runApp(EclipseBoxApp(controller: controller));
}

class EclipseBoxApp extends StatelessWidget {
  const EclipseBoxApp({
    super.key,
    required this.controller,
    this.showSplashAnimation = true,
  });

  final AppController controller;
  final bool showSplashAnimation;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EclipseBox',
      debugShowCheckedModeBanner: false,
      theme: EclipseTheme.build(),
      home: AppShell(
        controller: controller,
        showSplashAnimation: showSplashAnimation,
      ),
    );
  }
}
