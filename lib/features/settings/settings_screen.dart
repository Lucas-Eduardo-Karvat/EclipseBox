import 'package:material_ui/material_ui.dart';

import '../../core/theme/eclipse_theme.dart';
import '../../state/app_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final settings = controller.settings;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(44, 92, 44, 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Configurações',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontSize: 28,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Ajustes do player nativo (libmpv), legendas e dados locais.',
                  style: TextStyle(color: EclipseColors.textSecondary),
                ),
                const SizedBox(height: 24),

                _SettingsCard(
                  title: 'Reprodução & Vídeo',
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aceleração por Hardware (GPU)'),
                      subtitle: const Text(
                        'Usa decodificação da placa de vídeo no libmpv (recomendado).',
                      ),
                      value: settings.hardwareAcceleration,
                      activeThumbColor: EclipseColors.coronaGold,
                      onChanged: (v) => controller.updateSettings(
                        settings.copyWith(hardwareAcceleration: v),
                      ),
                    ),
                    const Divider(height: 20),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Próximo Episódio Automático'),
                      subtitle: const Text(
                        'Habilita transição rápida entre episódios de séries e animes.',
                      ),
                      value: settings.autoNextEpisode,
                      activeThumbColor: EclipseColors.coronaGold,
                      onChanged: (v) => controller.updateSettings(
                        settings.copyWith(autoNextEpisode: v),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                _SettingsCard(
                  title: 'Idioma & Legendas',
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Idioma preferido de legenda/áudio',
                                style: TextStyle(
                                  color: EclipseColors.textPrimary,
                                  fontSize: 14.5,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Selecionado automaticamente quando disponível.',
                                style: TextStyle(
                                  color: EclipseColors.textMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        DropdownButton<String>(
                          value: settings.preferredLanguage,
                          dropdownColor: EclipseColors.surfaceElevated,
                          items: const [
                            DropdownMenuItem(
                              value: 'pt-BR',
                              child: Text('Português (BR)'),
                            ),
                            DropdownMenuItem(
                              value: 'en',
                              child: Text('English'),
                            ),
                            DropdownMenuItem(
                              value: 'es',
                              child: Text('Español'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) {
                              controller.updateSettings(
                                settings.copyWith(preferredLanguage: v),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Text(
                          'Tamanho da legenda (${settings.subtitleSize.round()} px)',
                          style: const TextStyle(
                            color: EclipseColors.textPrimary,
                            fontSize: 14.5,
                          ),
                        ),
                        const Spacer(),
                        SizedBox(
                          width: 220,
                          child: Slider(
                            value: settings.subtitleSize.clamp(14.0, 36.0),
                            min: 14.0,
                            max: 36.0,
                            divisions: 11,
                            activeColor: EclipseColors.coronaAmber,
                            onChanged: (v) => controller.updateSettings(
                              settings.copyWith(subtitleSize: v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                _SettingsCard(
                  title: 'Dados Locais',
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Limpar Minha Lista, Progresso e Histórico',
                                style: TextStyle(
                                  color: EclipseColors.textPrimary,
                                  fontSize: 14.5,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Seus repositórios instalados serão mantidos.',
                                style: TextStyle(
                                  color: EclipseColors.textMuted,
                                  fontSize: 12.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton(
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Limpar Dados Locais'),
                                content: const Text(
                                  'Isso apagará sua lista salva, progresso de reprodução e histórico. Continuar?',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(false),
                                    child: const Text('Cancelar'),
                                  ),
                                  ElevatedButton(
                                    onPressed: () =>
                                        Navigator.of(ctx).pop(true),
                                    child: const Text('Confirmar'),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await controller.clearAllUserData();
                            }
                          },
                          child: const Text('Limpar Dados'),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 22),
                const Text(
                  'EclipseBox v0.1.0 • Software livre (MIT) • Sem conteúdo ou repositórios embutidos.',
                  style: TextStyle(
                    color: EclipseColors.textMuted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: EclipseColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: EclipseColors.borderSubtle, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                color: EclipseColors.coronaGold,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.6,
              ),
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
