import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/eclipse_theme.dart';

/// Minimalist, cinema-grade Solar Eclipse crescent painter.
/// Renders a pitch-black celestial disc kissing a soft warm-amber corona arc
/// with a razor-thin luminous crescent rim — zero radar rings or crosshairs.
class EclipseCrescentPainter extends CustomPainter {
  const EclipseCrescentPainter({
    this.alignmentProgress = 1.0,
    this.scrollFactor = 0.0,
    this.horizonStyle = false,
  });

  final double alignmentProgress;
  final double scrollFactor;
  final bool horizonStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final clampedScroll = scrollFactor.clamp(0.0, 1.0);
    final opacity = (1.0 - clampedScroll * 0.75).clamp(0.0, 1.0);
    if (opacity <= 0.01) return;

    if (horizonStyle) {
      _paintHorizonGlow(canvas, size, clampedScroll, opacity);
    } else {
      _paintEmblemEclipse(canvas, size, alignmentProgress.clamp(0.0, 1.0), opacity);
    }
  }

  void _paintHorizonGlow(
    Canvas canvas,
    Size size,
    double scrollFactor,
    double opacity,
  ) {
    // Subtle atmospheric horizon dome positioned softly off-right
    final radius = math.max(size.width * 0.42, 320.0);
    final center = Offset(
      size.width * 0.72,
      size.height * 0.88 + radius * 0.56 - scrollFactor * 36,
    );

    // Volumetric warm amber corona bloom
    final bloomRect = Rect.fromCircle(center: center, radius: radius * 1.48);
    final bloomPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.22, -0.58),
        radius: 0.95,
        colors: [
          EclipseColors.coronaGold.withValues(alpha: 0.24 * opacity),
          EclipseColors.coronaAmber.withValues(alpha: 0.10 * opacity),
          EclipseColors.coronaDeep.withValues(alpha: 0.03 * opacity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.36, 0.68, 1.0],
      ).createShader(bloomRect);
    canvas.drawRect(Offset.zero & size, bloomPaint);

    // Subtle soft glowing crescent rim
    final rimRect = Rect.fromCircle(center: center, radius: radius);
    final glowArcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: math.pi * 1.05,
        endAngle: math.pi * 1.95,
        colors: [
          Colors.transparent,
          EclipseColors.coronaAmber.withValues(alpha: 0.45 * opacity),
          EclipseColors.coronaGold.withValues(alpha: 0.92 * opacity),
          Colors.white.withValues(alpha: 0.85 * opacity),
          EclipseColors.coronaAmber.withValues(alpha: 0.35 * opacity),
          Colors.transparent,
        ],
        stops: const [0.0, 0.22, 0.46, 0.54, 0.76, 1.0],
      ).createShader(rimRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawArc(rimRect, math.pi * 1.06, math.pi * 0.88, false, glowArcPaint);

    // Razor-thin hairline highlight on top limb
    final sharpArcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: math.pi * 1.15,
        endAngle: math.pi * 1.85,
        colors: [
          Colors.transparent,
          EclipseColors.coronaGold.withValues(alpha: 0.80 * opacity),
          Colors.white.withValues(alpha: 0.90 * opacity),
          EclipseColors.coronaGold.withValues(alpha: 0.55 * opacity),
          Colors.transparent,
        ],
      ).createShader(rimRect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawArc(rimRect, math.pi * 1.14, math.pi * 0.72, false, sharpArcPaint);

    // Dark obsidian planetary body occulting the glow
    final bodyCenter = Offset(center.dx + 4, center.dy + 6);
    canvas.drawCircle(
      bodyCenter,
      radius * 0.992,
      Paint()..color = EclipseColors.obsidian,
    );
  }

  void _paintEmblemEclipse(
    Canvas canvas,
    Size size,
    double alignment,
    double opacity,
  ) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = math.min(size.width, size.height) * 0.36;

    // Soft ambient solar glow
    final glowRadius = radius * 1.85;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          EclipseColors.coronaGold.withValues(alpha: 0.35 * opacity * alignment),
          EclipseColors.coronaAmber.withValues(alpha: 0.12 * opacity * alignment),
          Colors.transparent,
        ],
        stops: const [0.35, 0.65, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: glowRadius));
    canvas.drawCircle(center, glowRadius, glowPaint);

    // Luminous champagne-amber solar disc rim
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.95 * opacity),
            EclipseColors.coronaGold.withValues(alpha: 0.92 * opacity),
            EclipseColors.coronaAmber.withValues(alpha: 0.45 * opacity),
            EclipseColors.coronaDeep.withValues(alpha: 0.15 * opacity),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius))
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.2, radius * 0.12),
    );

    // Occulting dark lunar sphere creating a clean crescent on top-left
    final shift = (1.0 - alignment) * radius * 1.4;
    final moonCenter = Offset(
      center.dx + radius * 0.16 - shift,
      center.dy + radius * 0.12 - shift * 0.35,
    );
    canvas.drawCircle(
      moonCenter,
      radius * 0.94,
      Paint()..color = EclipseColors.obsidian,
    );
  }

  @override
  bool shouldRepaint(covariant EclipseCrescentPainter oldDelegate) {
    return oldDelegate.alignmentProgress != alignmentProgress ||
        oldDelegate.scrollFactor != scrollFactor ||
        oldDelegate.horizonStyle != horizonStyle;
  }
}

/// Jewel-like fine-line Eclipse brand emblem for the Netflix top navbar.
class EclipseEmblem extends StatelessWidget {
  const EclipseEmblem({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(
          painter: EclipseCrescentPainter(
            alignmentProgress: 1.0,
            horizonStyle: false,
          ),
        ),
      ),
    );
  }
}

/// Subtle horizon solar eclipse backdrop used only behind the empty-state hero.
class EclipseHorizonBackdrop extends StatelessWidget {
  const EclipseHorizonBackdrop({
    super.key,
    required this.scrollOffsetListenable,
    this.height = 520,
  });

  final ValueListenable<double> scrollOffsetListenable;
  final double height;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ValueListenableBuilder<double>(
          valueListenable: scrollOffsetListenable,
          builder: (context, offset, _) {
            return CustomPaint(
              painter: EclipseCrescentPainter(
                scrollFactor: (offset / 400.0).clamp(0.0, 1.0),
                horizonStyle: true,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Sleek 900ms startup alignment splash overlay.
class EclipseSplashOverlay extends StatefulWidget {
  const EclipseSplashOverlay({
    super.key,
    required this.onCompleted,
    this.duration = const Duration(milliseconds: 900),
  });

  final VoidCallback onCompleted;
  final Duration duration;

  @override
  State<EclipseSplashOverlay> createState() => _EclipseSplashOverlayState();
}

class _EclipseSplashOverlayState extends State<EclipseSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.onCompleted();
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final align = Curves.easeOutCubic.transform(
          (_controller.value / 0.72).clamp(0.0, 1.0),
        );
        final fadeOut = _controller.value > 0.78
            ? 1.0 - ((_controller.value - 0.78) / 0.22).clamp(0.0, 1.0)
            : 1.0;

        return IgnorePointer(
          ignoring: fadeOut < 0.2,
          child: Opacity(
            opacity: fadeOut,
            child: Container(
              color: EclipseColors.obsidian,
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RepaintBoundary(
                    child: SizedBox(
                      width: 112,
                      height: 112,
                      child: CustomPaint(
                        painter: EclipseCrescentPainter(
                          alignmentProgress: align,
                          horizonStyle: false,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Opacity(
                    opacity: align,
                    child: const Text(
                      'ECLIPSEBOX',
                      style: TextStyle(
                        color: EclipseColors.textPrimary,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 6.0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
