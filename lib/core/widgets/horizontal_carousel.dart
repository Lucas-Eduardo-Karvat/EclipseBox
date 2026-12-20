import 'package:material_ui/material_ui.dart';

import '../theme/eclipse_theme.dart';

class HorizontalCarousel extends StatefulWidget {
  const HorizontalCarousel({
    super.key,
    required this.title,
    this.badge,
    required this.itemCount,
    required this.itemBuilder,
    this.height = 304,
  });

  final String title;
  final String? badge;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double height;

  @override
  State<HorizontalCarousel> createState() => _HorizontalCarouselState();
}

class _HorizontalCarouselState extends State<HorizontalCarousel> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final target = (_scrollController.offset + delta).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Row(
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (widget.badge != null && widget.badge!.isNotEmpty) ...[
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: EclipseColors.borderSubtle,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    widget.badge!,
                    style: const TextStyle(
                      color: EclipseColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              _ArrowButton(
                icon: Icons.chevron_left_rounded,
                onTap: () => _scrollBy(-520),
              ),
              const SizedBox(width: 6),
              _ArrowButton(
                icon: Icons.chevron_right_rounded,
                onTap: () => _scrollBy(520),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: widget.height,
          child: ListView.separated(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 6),
            scrollDirection: Axis.horizontal,
            itemCount: widget.itemCount,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: widget.itemBuilder,
          ),
        ),
      ],
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: EclipseColors.surfaceElevated,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: EclipseColors.borderSubtle, width: 1),
        ),
        child: Icon(icon, size: 18, color: EclipseColors.textSecondary),
      ),
    );
  }
}
