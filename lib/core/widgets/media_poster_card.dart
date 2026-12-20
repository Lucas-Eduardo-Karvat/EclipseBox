import 'package:material_ui/material_ui.dart';

import '../models/media_models.dart';
import '../theme/eclipse_theme.dart';
import 'eclipse_network_image.dart';

class MediaPosterCard extends StatefulWidget {
  const MediaPosterCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onQuickPlay,
    this.isInMyList = false,
    this.onToggleMyList,
    this.progressRatio,
    this.subtitleLabel,
    this.onRemoveProgress,
    this.width = 166,
    this.height = 238,
    this.landscape = false,
  });

  final MediaItem item;
  final VoidCallback onTap;
  final VoidCallback? onQuickPlay;
  final bool isInMyList;
  final VoidCallback? onToggleMyList;
  final double? progressRatio;
  final String? subtitleLabel;
  final VoidCallback? onRemoveProgress;
  final double width;
  final double height;
  final bool landscape;

  @override
  State<MediaPosterCard> createState() => _MediaPosterCardState();
}

class _MediaPosterCardState extends State<MediaPosterCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.landscape
        ? (widget.item.posterUrl ?? widget.item.effectiveBackdropUrl)
        : (widget.item.posterUrl ?? widget.item.effectiveBackdropUrl);

    final isLive = widget.item.type == MediaType.live;

    return RepaintBoundary(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _hovered ? 1.045 : 1.0,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: SizedBox(
              width: widget.width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: widget.width,
                    height: widget.height,
                    decoration: BoxDecoration(
                      color: EclipseColors.card,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _hovered
                            ? EclipseColors.borderActive
                            : EclipseColors.borderSubtle,
                        width: 1,
                      ),
                      boxShadow: _hovered
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.65),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(7),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          EclipseNetworkImage(
                            url: imageUrl,
                            fallbackUrl: widget.item.channelFallbackLogoUrl,
                            fit: BoxFit.cover,
                            cacheWidth: widget.landscape ? 520 : 340,
                            fallback: EclipsePlaceholderArtwork(
                              title: widget.item.title,
                              type: widget.item.type,
                            ),
                          ),

                          // Subtle bottom vignette
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.14),
                                      Colors.black.withValues(alpha: 0.72),
                                    ],
                                    stops: const [0.52, 0.76, 1.0],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Live or Rating badge top-left
                          if (isLive)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: EclipseColors.obsidian.withValues(
                                    alpha: 0.85,
                                  ),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: EclipseColors.coronaAmber.withValues(
                                      alpha: 0.7,
                                    ),
                                    width: 1,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.circle,
                                      size: 6,
                                      color: EclipseColors.coronaAmber,
                                    ),
                                    SizedBox(width: 4),
                                    Text(
                                      'AO VIVO',
                                      style: TextStyle(
                                        color: EclipseColors.coronaGold,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else if (widget.item.rating != null)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: EclipseColors.obsidian.withValues(
                                    alpha: 0.82,
                                  ),
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(
                                    color: EclipseColors.borderSubtle,
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 11,
                                      color: EclipseColors.coronaGold,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      widget.item.rating!.toStringAsFixed(1),
                                      style: const TextStyle(
                                        color: EclipseColors.textPrimary,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                          // Quick action top-right (+ Minha Lista or Remove progress)
                          if (widget.onRemoveProgress != null)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: AnimatedOpacity(
                                opacity: _hovered ? 1.0 : 0.75,
                                duration: const Duration(milliseconds: 140),
                                child: _MiniIconButton(
                                  icon: Icons.close_rounded,
                                  tooltip: 'Remover de Continuar Assistindo',
                                  onPressed: widget.onRemoveProgress!,
                                ),
                              ),
                            )
                          else if (widget.onToggleMyList != null)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: AnimatedOpacity(
                                opacity: _hovered || widget.isInMyList
                                    ? 1.0
                                    : 0.0,
                                duration: const Duration(milliseconds: 140),
                                child: _MiniIconButton(
                                  icon: widget.isInMyList
                                      ? Icons.check_rounded
                                      : Icons.add_rounded,
                                  active: widget.isInMyList,
                                  tooltip: widget.isInMyList
                                      ? 'Na Minha Lista'
                                      : 'Adicionar à Minha Lista',
                                  onPressed: widget.onToggleMyList!,
                                ),
                              ),
                            ),

                          // Instant Play circle on hover
                          if (_hovered)
                            Center(
                              child: InkWell(
                                onTap: widget.onQuickPlay ?? widget.onTap,
                                borderRadius: BorderRadius.circular(30),
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: EclipseColors.playWhite.withValues(
                                      alpha: 0.94,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: EclipseColors.obsidian,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),

                          // Progress bar for Continue Watching
                          if (widget.progressRatio != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Container(
                                height: 3,
                                color: Colors.white.withValues(alpha: 0.2),
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: widget.progressRatio!.clamp(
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
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: EclipseColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (widget.subtitleLabel != null &&
                      widget.subtitleLabel!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        widget.subtitleLabel!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: EclipseColors.coronaGold,
                          fontSize: 11.5,
                        ),
                      ),
                    )
                  else if (widget.item.year != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${widget.item.year} • ${widget.item.type.singularLabelPtBr}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: EclipseColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    )
                  else if (widget.item.genres.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        widget.item.genres.take(2).join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: EclipseColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.active = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: active
                ? EclipseColors.coronaAmber
                : EclipseColors.obsidian.withValues(alpha: 0.8),
            shape: BoxShape.circle,
            border: Border.all(
              color: active
                  ? EclipseColors.coronaGold
                  : EclipseColors.borderSubtle,
              width: 1,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color: active ? EclipseColors.obsidian : EclipseColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
