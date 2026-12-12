import 'dart:math' as math;
import 'dart:ui';

/// Where a student's dragon sits inside the habitat and how large it is.
///
/// The position is the dragon's center, normalized to 0..1 of the habitat
/// width/height so it restores correctly on any screen size. [scale] is a
/// multiplier of the default dragon image size. A null placement elsewhere in
/// the app means "use the default placement" (centered, scale 1).
class DragonPlacement {
  const DragonPlacement({
    required this.x,
    required this.y,
    this.scale = defaultScale,
  });

  static const double minScale = 0.5;
  static const double maxScale = 1.6;
  static const double defaultScale = 1.0;

  /// Default placement: centered in the habitat at the default size.
  static const DragonPlacement defaultPlacement = DragonPlacement(
    x: 0.5,
    y: 0.5,
  );

  /// Normalized (0..1) center of the dragon within the habitat.
  final double x;
  final double y;

  /// Multiplier of the default dragon image size.
  final double scale;

  bool get isDefault =>
      (x - 0.5).abs() < 1e-6 &&
      (y - 0.5).abs() < 1e-6 &&
      (scale - defaultScale).abs() < 1e-6;

  Offset get normalizedCenter => Offset(x, y);

  DragonPlacement copyWith({double? x, double? y, double? scale}) =>
      DragonPlacement(
        x: x ?? this.x,
        y: y ?? this.y,
        scale: scale ?? this.scale,
      );

  Map<String, dynamic> toJson() => {'x': x, 'y': y, 'scale': scale};

  /// Parses stored data. Returns null for missing or malformed values so the
  /// caller falls back to the default placement.
  static DragonPlacement? fromJson(dynamic json) {
    if (json is! Map) return null;
    final rawX = json['x'];
    final rawY = json['y'];
    if (rawX is! num || rawY is! num) return null;
    final rawScale = json['scale'];
    final x = rawX.toDouble();
    final y = rawY.toDouble();
    if (!x.isFinite || !y.isFinite) return null;
    final scale =
        rawScale is num && rawScale.toDouble().isFinite
            ? rawScale.toDouble()
            : defaultScale;
    return DragonPlacement(
      x: x.clamp(0.0, 1.0).toDouble(),
      y: y.clamp(0.0, 1.0).toDouble(),
      scale: scale.clamp(minScale, maxScale).toDouble(),
    );
  }

  /// Largest allowed scale: [maxScale], but never so large that the dragon
  /// image would be bigger than the habitat's shorter side.
  static double maxScaleFor({
    required double baseSize,
    required Size habitatSize,
  }) {
    if (baseSize <= 0) return maxScale;
    final fit = math.min(habitatSize.width, habitatSize.height) / baseSize;
    return math.max(minScale, math.min(maxScale, fit));
  }

  static double clampScale(
    double scale, {
    required double baseSize,
    required Size habitatSize,
  }) {
    final upper = maxScaleFor(baseSize: baseSize, habitatSize: habitatSize);
    return scale.clamp(minScale, upper).toDouble();
  }

  /// Clamps a normalized center so the dragon image box stays fully inside the
  /// habitat. If the box is as large as or larger than the habitat on an axis,
  /// that axis is centered.
  static Offset clampNormalizedCenter(
    Offset normalizedCenter, {
    required double dragonSize,
    required Size habitatSize,
  }) {
    double clampAxis(double value, double extent) {
      if (extent <= 0) return 0.5;
      final half = (dragonSize / 2) / extent;
      if (half >= 0.5) return 0.5;
      return value.clamp(half, 1.0 - half).toDouble();
    }

    return Offset(
      clampAxis(normalizedCenter.dx, habitatSize.width),
      clampAxis(normalizedCenter.dy, habitatSize.height),
    );
  }

  /// Converts a pixel delta inside the habitat to a normalized delta.
  static Offset normalizeDelta(Offset pixelDelta, Size habitatSize) {
    if (habitatSize.width <= 0 || habitatSize.height <= 0) return Offset.zero;
    return Offset(
      pixelDelta.dx / habitatSize.width,
      pixelDelta.dy / habitatSize.height,
    );
  }

  /// Returns a placement with scale and center clamped for the given habitat.
  DragonPlacement clamped({
    required double baseSize,
    required Size habitatSize,
  }) {
    final nextScale = clampScale(
      scale,
      baseSize: baseSize,
      habitatSize: habitatSize,
    );
    final center = clampNormalizedCenter(
      normalizedCenter,
      dragonSize: baseSize * nextScale,
      habitatSize: habitatSize,
    );
    return DragonPlacement(x: center.dx, y: center.dy, scale: nextScale);
  }

  @override
  bool operator ==(Object other) =>
      other is DragonPlacement &&
      other.x == x &&
      other.y == y &&
      other.scale == scale;

  @override
  int get hashCode => Object.hash(x, y, scale);
}
