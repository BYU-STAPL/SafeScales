import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Soft coachmark overlay: dimmed scrim with a hole over [targetRect],
/// a popup tooltip, and Skip / Done actions.
///
/// Taps inside the hole pass through to the live UI underneath.
class HabitatTutorialSpotlight extends StatelessWidget {
  const HabitatTutorialSpotlight({
    super.key,
    required this.targetRect,
    required this.tooltip,
    required this.onSkip,
    required this.onDone,
  });

  final Rect? targetRect;
  final String tooltip;
  final VoidCallback onSkip;
  final VoidCallback onDone;

  static const double holePadding = 8;
  static const double holeRadius = 16;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final inflated = targetRect
        ?.inflate(holePadding)
        .intersect(Offset.zero & media.size);

    final hole =
        inflated == null
            ? null
            : RRect.fromRectAndRadius(
              inflated,
              const Radius.circular(holeRadius),
            );

    final tooltipTop = _tooltipTop(
      mediaSize: media.size,
      hole: hole,
      safeTop: media.padding.top,
      safeBottom: media.padding.bottom,
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Scrim (visual only)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SpotlightScrimPainter(
                  hole: hole,
                  scrimColor: Colors.black.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
          // Absorb taps outside the hole; pass through inside it.
          Positioned.fill(
            child: _HitTestHole(
              holeRect: inflated,
              child: const ColoredBox(color: Colors.transparent),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            top: tooltipTop,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.shadow.withValues(alpha: 0.18),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Text(
                      tooltip,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface,
                        height: 1.3,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: media.padding.bottom + 16,
            child: Row(
              children: [
                TextButton(
                  onPressed: onSkip,
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  child: const Text('Skip'),
                ),
                const Spacer(),
                FilledButton(onPressed: onDone, child: const Text('Done')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  double _tooltipTop({
    required Size mediaSize,
    required RRect? hole,
    required double safeTop,
    required double safeBottom,
  }) {
    if (hole == null) {
      return mediaSize.height * 0.28;
    }
    final holeTop = hole.outerRect.top;
    final holeBottom = hole.outerRect.bottom;
    const tooltipHeightEstimate = 64.0;
    final spaceAbove = holeTop - safeTop;
    if (spaceAbove > tooltipHeightEstimate + 24) {
      return holeTop - tooltipHeightEstimate - 12;
    }
    final proposedBelow = holeBottom + 12;
    final maxTop = mediaSize.height - safeBottom - 72 - tooltipHeightEstimate;
    return proposedBelow.clamp(safeTop + 12, maxTop);
  }
}

class _HitTestHole extends SingleChildRenderObjectWidget {
  const _HitTestHole({required this.holeRect, required Widget child})
    : super(child: child);

  final Rect? holeRect;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderHitTestHole(holeRect: holeRect);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderHitTestHole renderObject,
  ) {
    renderObject.holeRect = holeRect;
  }
}

class _RenderHitTestHole extends RenderProxyBox {
  _RenderHitTestHole({Rect? holeRect}) : _holeRect = holeRect;

  Rect? _holeRect;

  set holeRect(Rect? value) {
    if (_holeRect == value) return;
    _holeRect = value;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final hole = _holeRect;
    if (hole != null && hole.contains(position)) {
      // Let events pass through to widgets below the overlay.
      return false;
    }
    return super.hitTest(result, position: position);
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  _SpotlightScrimPainter({required this.hole, required this.scrimColor});

  final RRect? hole;
  final Color scrimColor;

  @override
  void paint(Canvas canvas, Size size) {
    final scrimPath = Path()..addRect(Offset.zero & size);
    if (hole != null) {
      final holePath = Path()..addRRect(hole!);
      final cutout = Path.combine(
        PathOperation.difference,
        scrimPath,
        holePath,
      );
      canvas.drawPath(cutout, Paint()..color = scrimColor);
      canvas.drawRRect(
        hole!,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    } else {
      canvas.drawPath(scrimPath, Paint()..color = scrimColor);
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.hole != hole || oldDelegate.scrimColor != scrimColor;
  }
}
