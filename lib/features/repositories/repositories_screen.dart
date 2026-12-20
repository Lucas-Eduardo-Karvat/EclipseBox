import 'package:material_ui/material_ui.dart';

import '../../core/models/media_models.dart';
import '../../core/models/repository_models.dart';
import '../../core/theme/eclipse_theme.dart';
import '../../state/app_controller.dart';
import '../player/player_screen.dart';

class RepositoriesScreen extends StatefulWidget {
  const RepositoriesScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<RepositoriesScreen> createState() => _RepositoriesScreenState();
}

class _RepositoriesScreenState extends State<RepositoriesScreen> {
  final TextEditingController _urlController = TextEditingController();
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _submitUrl() async {
    final raw = _urlController.text.trim();
    if (raw.isEmpty) return;

    final lines = raw
        .split(RegExp(r'[\r\n]+'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    setState(() {
      _statusMessage = null;
      _isError = false;
    });

    final addedNames = <String>[];
    final errors = <String>[];

    for (final url in lines) {
      try {
        final added = await widget.controller.addRepositoryFromUrl(url);
        addedNames.add(added.name);
      } catch (e) {
        errors.add(e.toString().replaceFirst('Exception: ', ''));
      }
    }

    if (!mounted) return;
    if (addedNames.isNotEmpty) {
      _urlController.clear();
    }

    setState(() {
      if (errors.isEmpty) {
        _statusMessage = addedNames.length == 1
            ? 'Repositório "${addedNames.first}" adicionado com sucesso!'
            : '${addedNames.length} repositórios adicionados: ${addedNames.join(", ")}.';
        _isError = false;
      } else if (addedNames.isNotEmpty) {
        _statusMessage =
            'Adicionados: ${addedNames.join(", ")}. Erros: ${errors.join(" | ")}';
        _isError = true;
      } else {
        _statusMessage = 'Erro ao adicionar repositório: ${errors.join(" | ")}';
        _isError = true;
      }
    });
  }

  Future<void> _openDirectStreamDialog() async {
    final streamUrlController = TextEditingController();
    final titleController = TextEditingController(text: 'Stream Direto');

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Abrir URL de Vídeo Direta'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleController,
                decoration: const InputDecoration(
                  labelText: 'Título (opcional)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: streamUrlController,
                decoration: const InputDecoration(
                  labelText: 'URL (.m3u8, .mp4, .mkv)',
                  hintText: 'https://exemplo.com/video.m3u8',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final url = streamUrlController.text.trim();
              if (url.isEmpty) return;
              final title = titleController.text.trim().isEmpty
                  ? 'Stream Direto'
                  : titleController.text.trim();
              Navigator.of(ctx).pop();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PlayerScreen(
                    controller: widget.controller,
                    item: MediaItem(
                      id: 'direct:$url',
                      sourceId: 'direct',
                      title: title,
                      type: MediaType.movie,
                    ),
                    preferredSource: StreamSource(
                      url: url,
                      name: 'Stream Direto',
                      addonName: 'URL Manual',
                    ),
                  ),
                ),
              );
            },
            child: const Text('Reproduzir'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final repos = widget.controller.repositories;

        return Padding(
          padding: const EdgeInsets.fromLTRB(44, 92, 44, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Repositórios & Extensões',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontSize: 28),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Cole a URL de um add-on padrão Stremio (manifest.json) ou repositório JS (repo.json / .js).',
                          style: TextStyle(color: EclipseColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openDirectStreamDialog,
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: const Text('Testar Stream Direto'),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Add Repository Bar
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: EclipseColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: EclipseColors.borderSubtle,
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('repo_url_input'),
                            controller: _urlController,
                            minLines: 1,
                            maxLines: 4,
                            onSubmitted: (_) => _submitUrl(),
                            decoration: const InputDecoration(
                              hintText:
                                  'Cole uma ou várias URLs (uma por linha): https://.../manifest.json ou repo.json',
                              prefixIcon: Icon(
                                Icons.add_link_rounded,
                                color: EclipseColors.coronaGold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          key: const Key('add_repo_button'),
                          onPressed: widget.controller.isAddingRepository
                              ? null
                              : _submitUrl,
                          icon: widget.controller.isAddingRepository
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: EclipseColors.obsidian,
                                  ),
                                )
                              : const Icon(Icons.add_rounded, size: 20),
                          label: const Text('Adicionar'),
                        ),
                      ],
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _statusMessage!,
                        style: TextStyle(
                          color: _isError
                              ? EclipseColors.danger
                              : EclipseColors.success,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 24),
              Row(
                children: [
                  Text(
                    'Instalados (${repos.length})',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              const SizedBox(height: 12),

              if (repos.isEmpty)
                const Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.extension_outlined,
                          size: 44,
                          color: EclipseColors.textMuted,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Nenhum repositório instalado.',
                          style: TextStyle(
                            color: EclipseColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'O EclipseBox não inclui fontes embutidas. Cole uma URL acima para começar.',
                          style: TextStyle(color: EclipseColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: repos.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final repo = repos[index];
                      return _RepositoryTile(
                        repo: repo,
                        onToggle: (val) =>
                            widget.controller.toggleRepository(repo.id, val),
                        onRefresh: () =>
                            widget.controller.refreshRepository(repo),
                        onDelete: () =>
                            widget.controller.removeRepository(repo.id),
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

class _RepositoryTile extends StatelessWidget {
  const _RepositoryTile({
    required this.repo,
    required this.onToggle,
    required this.onRefresh,
    required this.onDelete,
  });

  final RepositoryConfig repo;
  final ValueChanged<bool> onToggle;
  final VoidCallback onRefresh;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: EclipseColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: repo.enabled
              ? EclipseColors.borderSubtle
              : const Color(0x0DFFFFFF),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: EclipseColors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: EclipseColors.borderSubtle, width: 1),
            ),
            child: Icon(
              repo.kind == RepositoryKind.stremioManifest
                  ? Icons.cloud_queue_rounded
                  : Icons.javascript_rounded,
              color: repo.enabled
                  ? EclipseColors.coronaGold
                  : EclipseColors.textMuted,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      repo.name,
                      style: const TextStyle(
                        color: EclipseColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: EclipseColors.surfaceElevated,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: EclipseColors.borderSubtle,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        'v${repo.version} • ${repo.capabilityBadge} • ${repo.kind.label}',
                        style: const TextStyle(
                          color: EclipseColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                if (repo.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    repo.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: EclipseColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  repo.url,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: EclipseColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            value: repo.enabled,
            activeThumbColor: EclipseColors.coronaGold,
            activeTrackColor: EclipseColors.coronaAmber.withValues(alpha: 0.35),
            onChanged: onToggle,
          ),
          IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              size: 19,
              color: EclipseColors.textSecondary,
            ),
            tooltip: 'Atualizar repositório',
            onPressed: onRefresh,
          ),
          IconButton(
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 19,
              color: EclipseColors.textMuted,
            ),
            tooltip: 'Remover repositório',
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
