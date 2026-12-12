import 'package:flutter/material.dart';

import 'habitat_tutorial_steps.dart';

/// Animated mini "screenshot" that loops a demo of one habitat tip.
class HabitatTutorialDemo extends StatefulWidget {
  const HabitatTutorialDemo({super.key, required this.demoType});

  final HabitatTutorialDemoType demoType;

  @override
  State<HabitatTutorialDemo> createState() => _HabitatTutorialDemoState();
}

class _HabitatTutorialDemoState extends State<HabitatTutorialDemo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void didUpdateWidget(covariant HabitatTutorialDemo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.demoType != widget.demoType) {
      _controller
        ..reset()
        ..repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return AspectRatio(
          aspectRatio: 16 / 10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: CustomPaint(
                painter: _HabitatDemoPainter(
                  demoType: widget.demoType,
                  t: _controller.value,
                  primary: colorScheme.primary,
                  onPrimary: colorScheme.onPrimary,
                  surface: colorScheme.surface,
                  onSurface: colorScheme.onSurface,
                  outline: colorScheme.outlineVariant,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HabitatDemoPainter extends CustomPainter {
  _HabitatDemoPainter({
    required this.demoType,
    required this.t,
    required this.primary,
    required this.onPrimary,
    required this.surface,
    required this.onSurface,
    required this.outline,
  });

  final HabitatTutorialDemoType demoType;
  final double t;
  final Color primary;
  final Color onPrimary;
  final Color surface;
  final Color onSurface;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final habitatRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.08,
        size.height * 0.08,
        size.width * 0.84,
        size.height * 0.72,
      ),
      const Radius.circular(12),
    );
    canvas.drawRRect(
      habitatRect,
      Paint()..color = primary.withValues(alpha: 0.12),
    );

    // Dragon silhouette (simple oval body)
    final dragonCenter = Offset(size.width * 0.5, size.height * 0.42);
    canvas.drawOval(
      Rect.fromCenter(
        center: dragonCenter,
        width: size.width * 0.28,
        height: size.height * 0.38,
      ),
      Paint()..color = primary.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      dragonCenter.translate(0, -size.height * 0.12),
      size.width * 0.07,
      Paint()..color = primary.withValues(alpha: 0.45),
    );

    // Tray strip at bottom
    final trayRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, size.height * 0.82, size.width, size.height * 0.18),
      const Radius.circular(0),
    );
    canvas.drawRRect(trayRect, Paint()..color = surface);
    canvas.drawLine(
      Offset(0, size.height * 0.82),
      Offset(size.width, size.height * 0.82),
      Paint()
        ..color = outline
        ..strokeWidth = 1,
    );

    final trayItemCenters = [
      Offset(size.width * 0.22, size.height * 0.91),
      Offset(size.width * 0.5, size.height * 0.91),
      Offset(size.width * 0.78, size.height * 0.91),
    ];
    for (final c in trayItemCenters) {
      _drawStickerChip(
        canvas,
        c,
        size.width * 0.07,
        primary.withValues(alpha: 0.55),
      );
    }

    switch (demoType) {
      case HabitatTutorialDemoType.selectAndMove:
        _paintSelectAndMove(canvas, size, dragonCenter);
        break;
      case HabitatTutorialDemoType.deselect:
        _paintDeselect(canvas, size, dragonCenter);
        break;
      case HabitatTutorialDemoType.layers:
        _paintLayers(canvas, size, dragonCenter);
        break;
      case HabitatTutorialDemoType.remove:
        _paintRemove(canvas, size, dragonCenter);
        break;
      case HabitatTutorialDemoType.dragFromTray:
        _paintDragFromTray(canvas, size, trayItemCenters.first, dragonCenter);
        break;
    }
  }

  void _drawStickerChip(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: radius * 2, height: radius * 2),
        Radius.circular(radius * 0.35),
      ),
      Paint()..color = color,
    );
  }

  void _paintSelectAndMove(Canvas canvas, Size size, Offset dragonCenter) {
    // Phase: idle → select → drag → settle
    final phase = t;
    final selected = phase > 0.15 && phase < 0.9;
    final dragT = ((phase - 0.35) / 0.4).clamp(0.0, 1.0);
    final base = Offset(size.width * 0.32, size.height * 0.48);
    final target = Offset(size.width * 0.62, size.height * 0.36);
    final pos = Offset.lerp(base, target, Curves.easeInOut.transform(dragT))!;
    final chipR = size.width * 0.08;

    if (selected) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: pos, width: chipR * 2.4, height: chipR * 2.4),
          Radius.circular(chipR * 0.4),
        ),
        Paint()
          ..color = primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      // Resize handle
      canvas.drawCircle(
        pos.translate(chipR * 0.95, chipR * 0.95),
        chipR * 0.35,
        Paint()..color = primary,
      );
    }

    _drawStickerChip(canvas, pos, chipR, primary.withValues(alpha: 0.75));

    // Finger cue
    final fingerOpacity = phase < 0.85 ? 0.85 : (1 - (phase - 0.85) / 0.15);
    _drawFinger(canvas, pos.translate(chipR * 0.6, chipR * 0.9), fingerOpacity);
  }

  void _paintDeselect(Canvas canvas, Size size, Offset dragonCenter) {
    final stickerPos = Offset(size.width * 0.35, size.height * 0.4);
    final chipR = size.width * 0.08;
    final selected = t < 0.45;
    if (selected) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: stickerPos,
            width: chipR * 2.4,
            height: chipR * 2.4,
          ),
          Radius.circular(chipR * 0.4),
        ),
        Paint()
          ..color = primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    }
    _drawStickerChip(
      canvas,
      stickerPos,
      chipR,
      primary.withValues(alpha: 0.75),
    );

    final tapPos = Offset(size.width * 0.72, size.height * 0.55);
    final pulse = t > 0.45 && t < 0.85;
    if (pulse) {
      final p = ((t - 0.45) / 0.4).clamp(0.0, 1.0);
      canvas.drawCircle(
        tapPos,
        10 + 8 * p,
        Paint()..color = primary.withValues(alpha: 0.35 * (1 - p)),
      );
    }
    _drawFinger(canvas, tapPos, t > 0.4 ? 0.9 : 0.2);
  }

  void _paintLayers(Canvas canvas, Size size, Offset dragonCenter) {
    final stickerPos = Offset(size.width * 0.58, size.height * 0.4);
    final chipR = size.width * 0.08;
    final behind = t > 0.5;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: stickerPos,
          width: chipR * 2.4,
          height: chipR * 2.4,
        ),
        Radius.circular(chipR * 0.4),
      ),
      Paint()
        ..color = primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    if (!behind) {
      _drawStickerChip(
        canvas,
        stickerPos,
        chipR,
        primary.withValues(alpha: 0.85),
      );
    } else {
      // Draw behind dragon cue: dimmer sticker partially under dragon oval
      _drawStickerChip(
        canvas,
        stickerPos.translate(-size.width * 0.04, 0),
        chipR,
        primary.withValues(alpha: 0.4),
      );
    }

    final btnCenter = stickerPos.translate(-chipR * 1.1, -chipR * 1.1);
    final pulse = (1 - ((t % 0.5) * 2 - 1).abs()).clamp(0.0, 1.0);
    canvas.drawCircle(
      btnCenter,
      chipR * 0.55 + pulse * 2,
      Paint()..color = primary,
    );
    // Simple up/down chevron
    final path = Path();
    if (behind) {
      path
        ..moveTo(btnCenter.dx, btnCenter.dy - 4)
        ..lineTo(btnCenter.dx - 4, btnCenter.dy + 2)
        ..lineTo(btnCenter.dx + 4, btnCenter.dy + 2)
        ..close();
    } else {
      path
        ..moveTo(btnCenter.dx, btnCenter.dy + 4)
        ..lineTo(btnCenter.dx - 4, btnCenter.dy - 2)
        ..lineTo(btnCenter.dx + 4, btnCenter.dy - 2)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = onPrimary);

    _drawFinger(canvas, btnCenter.translate(6, 10), 0.75 + pulse * 0.2);
  }

  void _paintRemove(Canvas canvas, Size size, Offset dragonCenter) {
    final stickerPos = Offset(size.width * 0.4, size.height * 0.42);
    final chipR = size.width * 0.08;
    final holding = t > 0.2 && t < 0.7;
    final gone = t >= 0.7;

    if (!gone) {
      final scale =
          holding ? 1.0 + 0.08 * ((t - 0.2) / 0.5).clamp(0.0, 1.0) : 1.0;
      if (holding) {
        canvas.drawCircle(
          stickerPos,
          chipR * (1.4 + scale),
          Paint()..color = primary.withValues(alpha: 0.2),
        );
      }
      canvas.save();
      canvas.translate(stickerPos.dx, stickerPos.dy);
      canvas.scale(scale);
      _drawStickerChip(
        canvas,
        Offset.zero,
        chipR,
        primary.withValues(alpha: 0.75),
      );
      canvas.restore();
    }

    _drawFinger(
      canvas,
      stickerPos.translate(chipR * 0.5, chipR * 0.7),
      gone ? 0.15 : (holding ? 1.0 : 0.5),
    );
  }

  void _paintDragFromTray(
    Canvas canvas,
    Size size,
    Offset trayItem,
    Offset dragonCenter,
  ) {
    final lift = ((t - 0.1) / 0.25).clamp(0.0, 1.0);
    final drop = ((t - 0.35) / 0.45).clamp(0.0, 1.0);
    final settle = t > 0.8;

    final start = trayItem;
    final end = Offset(size.width * 0.42, size.height * 0.38);
    final mid = Offset.lerp(start, end, Curves.easeInOut.transform(drop))!;
    final pos = settle ? end : (lift < 1 ? start.translate(0, -8 * lift) : mid);
    final chipR = size.width * 0.075;

    // Ghost empty tray slot
    _drawStickerChip(
      canvas,
      trayItem,
      size.width * 0.07,
      primary.withValues(alpha: 0.2),
    );

    if (!settle || t < 0.95) {
      _drawStickerChip(canvas, pos, chipR, primary.withValues(alpha: 0.85));
    } else {
      _drawStickerChip(canvas, end, chipR, primary.withValues(alpha: 0.85));
    }
    _drawFinger(canvas, pos.translate(chipR * 0.5, chipR * 0.6), 0.9);
  }

  void _drawFinger(Canvas canvas, Offset tip, double opacity) {
    if (opacity <= 0) return;
    final paint = Paint()..color = onSurface.withValues(alpha: 0.55 * opacity);
    canvas.drawCircle(tip, 5, paint);
    canvas.drawOval(
      Rect.fromCenter(center: tip.translate(4, 10), width: 10, height: 16),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _HabitatDemoPainter oldDelegate) {
    return oldDelegate.t != t || oldDelegate.demoType != demoType;
  }
}
