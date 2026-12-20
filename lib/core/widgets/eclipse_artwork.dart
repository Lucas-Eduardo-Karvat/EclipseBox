import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/eclipse_theme.dart';

/// Fine-line vector Eclipse painter with concentric orbital rings, astronomical
/// tick arcs, luminous amber corona glow, and interactive lunar occultation.
/// Optimized for zero per-frame shader overhead and RepaintBoundary isolation.
class EclipsePainter extends CustomPainter {
  const EclipsePainter({
    this.alignmentProgress = 1.0,
    this.scrollFactor = 0.0,
    this.orbitalAngle = 0.0,
    this.pointerOffset = Offset.zero,
    this.showOrbits = true,
  });

  final double alignmentProgress;
  final double scrollFactor;
  final double orbitalAngle;
  final Offset pointerOffset;
  final bool showOrbits;

  @override
  void paint(Canvas canvas, Size size) {
    final clampedScroll = scrollFactor.clamp(0.0, 1.0);
    final baseCenter = Offset(
      size.width * 0.5 + pointerOffset.dx * 16,
      size.height * 0.5 + pointerOffset.dy * 12 - clampedScroll * 28,
    );
    final minDim = math.min(size.width, size.height);
    final coreRadius = minDim * (0.24 - clampedScroll * 0.03);
    final opacity = (1.0 - clampedScroll * 0.65).clamp(0.15, 1.0);

    // 1. Soft radial solar corona glow
    final glowRadius = coreRadius * (2.25 - clampedScroll * 0.35);
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          EclipseColors.coronaGold.withValues(alpha: 0.24 * opacity),
          EclipseColors.coronaAmber.withValues(alpha: 0.09 * opacity),
          Colors.transparent,
        ],
        stops: const [0.40, 0.62, 1.0],
      ).createShader(Rect.fromCircle(center: baseCenter, radius: glowRadius));
    canvas.drawCircle(baseCenter, glowRadius, glowPaint);

    // 2. Ultra-thin concentric orbital rings & astronomical ticks
    if (showOrbits) {
      final outerRingRadius = coreRadius * 1.92;
      final midRingRadius = coreRadius * 1.48;

      final outerRingPaint = Paint()
        ..color = EclipseColors.coronaAmber.withValues(alpha: 0.16 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      canvas.drawCircle(baseCenter, outerRingRadius, outerRingPaint);

      final midRingPaint = Paint()
        ..color = EclipseColors.coronaGold.withValues(alpha: 0.26 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;
      const segments = 24;
      final rotation = orbitalAngle + clampedScroll * 1.35 + pointerOffset.dx * 0.12;
      final midRect = Rect.fromCircle(center: baseCenter, radius: midRingRadius);
      for (var i = 0; i < segments; i++) {
        final start = rotation + (i * 2 * math.pi / segments);
        const sweep = (math.pi / segments) * 0.85;
        canvas.drawArc(midRect, start, sweep, false, midRingPaint);
      }

      // Fine astronomical compass tick markers
      final tickPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.12 * opacity)
        ..strokeWidth = 1.0;
      for (var i = 0; i < 4; i++) {
        final angle = (i * math.pi / 2) - clampedScroll * 0.4;
        final cosA = math.cos(angle);
        final sinA = math.sin(angle);
        canvas.drawLine(
          Offset(
            baseCenter.dx + cosA * (outerRingRadius - 6),
            baseCenter.dy + sinA * (outerRingRadius - 6),
          ),
          Offset(
            baseCenter.dx + cosA * (outerRingRadius + 10),
            baseCenter.dy + sinA * (outerRingRadius + 10),
          ),
          tickPaint,
        );
      }

      // Orbiting satellite marker on outer ring
      final dotAngle = -rotation * 1.2 - math.pi / 4;
      final dotCenter = Offset(
        baseCenter.dx + math.cos(dotAngle) * outerRingRadius,
        baseCenter.dy + math.sin(dotAngle) * outerRingRadius,
      );
      canvas.drawCircle(
        dotCenter,
        2.5,
        Paint()..color = EclipseColors.coronaGold.withValues(alpha: 0.85 * opacity),
      );
    }

    // 3. Clean dual-stroke solar luminous rim (no expensive per-frame sweep shader)
    final sunOuterHalo = Paint()
      ..color = EclipseColors.coronaAmber.withValues(alpha: 0.35 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawCircle(baseCenter, coreRadius, sunOuterHalo);

    final sunRimPaint = Paint()
      ..color = EclipseColors.coronaGold.withValues(alpha: 0.92 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawCircle(baseCenter, coreRadius, sunRimPaint);

    // 4. Dark lunar disc shifting dynamically by alignment, scroll & mouse parallax
    final unalignedShift =
        (1.0 - alignmentProgress.clamp(0.0, 1.0)) * coreRadius * 1.5;
    final scrollPhaseShift = clampedScroll * coreRadius * 0.45;
    final moonCenter = Offset(
      baseCenter.dx +
          3.0 -
          unalignedShift +
          scrollPhaseShift +
          pointerOffset.dx * 5,
      baseCenter.dy - 2.5 - unalignedShift * 0.4 + pointerOffset.dy * 4,
    );

    canvas.drawCircle(
      moonCenter,
      coreRadius * 0.955,
      Paint()..color = EclipseColors.obsidian,
    );

    canvas.drawCircle(
      moonCenter,
      coreRadius * 0.955,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.08 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );
  }

  @override
  bool shouldRepaint(covariant EclipsePainter oldDelegate) {
    return oldDelegate.alignmentProgress != alignmentProgress ||
        oldDelegate.scrollFactor != scrollFactor ||
        oldDelegate.orbitalAngle != orbitalAngle ||
        oldDelegate.pointerOffset != pointerOffset ||
        oldDelegate.showOrbits != showOrbits;
  }
}

/// Compact fine-line Eclipse brand emblem for sidebar and headers.
class EclipseEmblem extends StatelessWidget {
  const EclipseEmblem({super.key, this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        width: size,
        height: size,
        child: const CustomPaint(
          painter: EclipsePainter(
            alignmentProgress: 1.0,
            scrollFactor: 0.0,
            showOrbits: true,
          ),
        ),
      ),
    );
  }
}

/// Interactive scroll + mouse parallax Eclipse stage rendered behind the Home hero.
/// Uses zero idle CPU/GPU — only repaints when scroll or pointer changes.
class EclipseInteractiveBackdrop extends StatelessWidget {
  const EclipseInteractiveBackdrop({
    super.key,
    required this.scrollOffsetListenable,
    required this.pointerListenable,
    this.height = 460,
  });

  final ValueListenable<double> scrollOffsetListenable;
  final ValueListenable<Offset> pointerListenable;
  final double height;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: Listenable.merge([
            scrollOffsetListenable,
            pointerListenable,
          ]),
          builder: (context, _) {
            final scrollFactor = (scrollOffsetListenable.value / 420.0).clamp(
              0.0,
              1.0,
            );
            return CustomPaint(
              painter: EclipsePainter(
                alignmentProgress: 1.0,
                scrollFactor: scrollFactor,
                orbitalAngle: 0.35,
                pointerOffset: pointerListenable.value,
                showOrbits: true,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Opening alignment animation when EclipseBox launches.
class EclipseSplashOverlay extends StatefulWidget {
  const EclipseSplashOverlay({
    super.key,
    required this.onCompleted,
    this.duration = const Duration(milliseconds: 1050),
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
                      width: 190,
                      height: 190,
                      child: CustomPaint(
                        painter: EclipsePainter(
                          alignmentProgress: align,
                          orbitalAngle: _controller.value * 0.8,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Opacity(
                    opacity: align,
                    child: const Text(
                      'ECLIPSEBOX',
                      style: TextStyle(
                        color: EclipseColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 6.5,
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
