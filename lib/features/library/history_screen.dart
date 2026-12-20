import 'package:material_ui/material_ui.dart';

import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/eclipse_network_image.dart';
import '../../state/app_controller.dart';
import '../details/details_screen.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final entries = controller.history;

        return Padding(
          padding: const EdgeInsets.fromLTRB(36, 32, 36, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Histórico',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 28,
                    ),
                  ),
                  const Spacer(),
                  if (entries.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Limpar Histórico'),
                            content: const Text(
                              'Deseja apagar todo o histórico de reprodução local?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(ctx).pop(false),
                                child: const Text('Cancelar'),
                              ),
                              ElevatedButton(
                                onPressed: () => Navigator.of(ctx).pop(true),
                                child: const Text('Limpar'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          await controller.clearHistory();
                        }
                      },
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Limpar Histórico'),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (entries.isEmpty)
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 44,
                          color: EclipseColors.textMuted,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Nenhum filme ou episódio assistido ainda.',
                          style: TextStyle(
                            color: EclipseColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Tudo que você assistir aparecerá aqui com o progresso salvo.',
                          style: TextStyle(color: EclipseColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final entry = entries[index];
                      final thumb = entry.backdropUrl ?? entry.posterUrl;
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: EclipseColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: EclipseColors.borderSubtle,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 128,
                              height: 74,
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
                                    url: thumb,
                                    fit: BoxFit.cover,
                                    cacheWidth: 320,
                                    fallback: EclipsePlaceholderArtwork(
                                      title: entry.title,
                                      type: entry.mediaType,
                                      compact: true,
                                    ),
                                  ),
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      height: 3,
                                      color: Colors.white24,
                                      alignment: Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: entry.progressRatio.clamp(
                                          0.04,
                                          1.0,
                                        ),
                                        child: Container(
                                          color: EclipseColors.coronaAmber,
                                        ),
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
                                    entry.title,
                                    style: const TextStyle(
                                      color: EclipseColors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (entry.subtitle.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Text(
                                      entry.subtitle,
                                      style: const TextStyle(
                                        color: EclipseColors.coronaGold,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Assistido em ${_formatDate(entry.watchedAt)} • ${(entry.progressRatio * 100).round()}%',
                                    style: const TextStyle(
                                      color: EclipseColors.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => DetailsScreen(
                                      controller: controller,
                                      initialItem: entry.toMediaItem(),
                                    ),
                                  ),
                                );
                              },
                              child: const Text('Abrir'),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: EclipseColors.textMuted,
                              ),
                              tooltip: 'Remover do histórico',
                              onPressed: () =>
                                  controller.removeHistoryEntry(entry.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$d/$m/${dt.year} às $h:$min';
  }
}
