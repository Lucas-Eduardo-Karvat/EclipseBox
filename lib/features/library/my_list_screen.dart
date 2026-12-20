import 'package:material_ui/material_ui.dart';

import '../../core/models/media_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/media_poster_card.dart';
import '../../state/app_controller.dart';
import '../details/details_screen.dart';

class MyListScreen extends StatefulWidget {
  const MyListScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<MyListScreen> createState() => _MyListScreenState();
}

class _MyListScreenState extends State<MyListScreen> {
  MediaType? _filter;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final items = _filter == null
            ? widget.controller.myList
            : widget.controller.myList
                  .where((item) => item.type == _filter)
                  .toList();

        return Padding(
          padding: const EdgeInsets.fromLTRB(44, 92, 44, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Minha Lista',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontSize: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: EclipseColors.borderSubtle,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      '${items.length} salvos',
                      style: const TextStyle(
                        color: EclipseColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  _TabFilterChip(
                    label: 'Todos',
                    selected: _filter == null,
                    onTap: () => setState(() => _filter = null),
                  ),
                  for (final type in MediaType.values)
                    _TabFilterChip(
                      label: type.labelPtBr,
                      selected: _filter == type,
                      onTap: () => setState(() => _filter = type),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              if (items.isEmpty)
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.bookmark_border_rounded,
                          size: 44,
                          color: EclipseColors.textMuted,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Sua lista está vazia.',
                          style: TextStyle(
                            color: EclipseColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Clique em "+ Minha Lista" em qualquer filme ou série para salvar aqui.',
                          style: TextStyle(color: EclipseColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 190,
                          mainAxisExtent: 304,
                          crossAxisSpacing: 18,
                          mainAxisSpacing: 20,
                        ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return MediaPosterCard(
                        item: item,
                        isInMyList: true,
                        onToggleMyList: () =>
                            widget.controller.toggleMyList(item),
                        onTap: () => showNetflixDetailsModal(
                          context,
                          controller: widget.controller,
                          item: item,
                        ),
                        onQuickPlay: () => launchSmartPlayback(
                          context,
                          controller: widget.controller,
                          item: item,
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
}

class _TabFilterChip extends StatelessWidget {
  const _TabFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(99),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? EclipseColors.coronaAmber.withValues(alpha: 0.18)
              : EclipseColors.surfaceElevated,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected
                ? EclipseColors.coronaAmber
                : EclipseColors.borderSubtle,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? EclipseColors.coronaGold
                : EclipseColors.textSecondary,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}
