import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/models/media_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../core/widgets/media_poster_card.dart';
import '../../state/app_controller.dart';
import '../details/details_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  Timer? _debounce;
  MediaType? _filterType;

  @override
  void initState() {
    super.initState();
    _queryController.text = widget.controller.lastSearchQuery;
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      widget.controller.search(value);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final rawResults = widget.controller.searchResults;
        final results = _filterType == null
            ? rawResults
            : rawResults.where((item) => item.type == _filterType).toList();

        return Padding(
          padding: const EdgeInsets.fromLTRB(44, 92, 44, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Buscar',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontSize: 28,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _queryController,
                      onChanged: _onQueryChanged,
                      onSubmitted: (v) {
                        _debounce?.cancel();
                        widget.controller.search(v);
                      },
                      decoration: InputDecoration(
                        hintText:
                            'Pesquisar filmes, séries, animes nos repositórios ativos...',
                        prefixIcon: const Icon(
                          Icons.search_rounded,
                          color: EclipseColors.coronaGold,
                        ),
                        suffixIcon: _queryController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded, size: 18),
                                onPressed: () {
                                  _queryController.clear();
                                  widget.controller.search('');
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  _FilterChip(
                    label: 'Todos',
                    selected: _filterType == null,
                    onTap: () => setState(() => _filterType = null),
                  ),
                  for (final type in MediaType.values)
                    _FilterChip(
                      label: type.labelPtBr,
                      selected: _filterType == type,
                      onTap: () => setState(() => _filterType = type),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              if (widget.controller.isLoadingSearch)
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: EclipseColors.coronaAmber,
                    ),
                  ),
                )
              else if (widget.controller.activeRepositories.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.extension_off_outlined,
                          size: 42,
                          color: EclipseColors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Adicione pelo menos um repositório para pesquisar.',
                          style: TextStyle(color: EclipseColors.textSecondary),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () =>
                              widget.controller.selectTab(AppTab.repositories),
                          child: const Text('Ir para Repositórios'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (results.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      widget.controller.lastSearchQuery.isEmpty
                          ? 'Digite um título acima para consultar seus repositórios ativos.'
                          : 'Nenhum resultado encontrado para "${widget.controller.lastSearchQuery}".',
                      style: const TextStyle(
                        color: EclipseColors.textSecondary,
                      ),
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
                    itemCount: results.length,
                    itemBuilder: (context, index) {
                      final item = results[index];
                      return MediaPosterCard(
                        item: item,
                        isInMyList: widget.controller.isInMyList(item.id),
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

class _FilterChip extends StatelessWidget {
  const _FilterChip({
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
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}
