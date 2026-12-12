import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:safe_scales/models/dragon_placement.dart';

void main() {
  const habitat = Size(300, 500);

  test('fromJson returns null for missing or malformed data', () {
    expect(DragonPlacement.fromJson(null), isNull);
    expect(DragonPlacement.fromJson('nope'), isNull);
    expect(DragonPlacement.fromJson({'x': 0.2}), isNull);
    expect(DragonPlacement.fromJson({'x': 'a', 'y': 0.3}), isNull);
  });

  test('fromJson defaults scale and clamps out-of-range values', () {
    final p = DragonPlacement.fromJson({'x': 1.7, 'y': -0.4, 'scale': 9});
    expect(p, isNotNull);
    expect(p!.x, 1.0);
    expect(p.y, 0.0);
    expect(p.scale, DragonPlacement.maxScale);

    final noScale = DragonPlacement.fromJson({'x': 0.25, 'y': 0.75});
    expect(noScale!.scale, DragonPlacement.defaultScale);
  });

  test('toJson and fromJson round-trip', () {
    const p = DragonPlacement(x: 0.3, y: 0.6, scale: 1.2);
    expect(DragonPlacement.fromJson(p.toJson()), p);
  });

  test('default placement is centered at scale 1', () {
    expect(DragonPlacement.defaultPlacement.isDefault, isTrue);
    expect(const DragonPlacement(x: 0.4, y: 0.5).isDefault, isFalse);
  });

  test('clampNormalizedCenter keeps the dragon box inside the habitat', () {
    // 100px dragon in 300x500: center x must be within [50/300, 250/300].
    final c = DragonPlacement.clampNormalizedCenter(
      const Offset(-1, 2),
      dragonSize: 100,
      habitatSize: habitat,
    );
    expect(c.dx, closeTo(50 / 300, 1e-9));
    expect(c.dy, closeTo(1 - 50 / 500, 1e-9));
  });

  test('clampNormalizedCenter centers an axis the dragon fills', () {
    final c = DragonPlacement.clampNormalizedCenter(
      const Offset(0.1, 0.9),
      dragonSize: 400,
      habitatSize: habitat,
    );
    expect(c.dx, 0.5);
    // Height: half-box is 0.4 of 500, so center is limited to [0.4, 0.6].
    expect(c.dy, closeTo(0.6, 1e-9));
  });

  test('scale is limited by max scale and habitat size', () {
    expect(
      DragonPlacement.clampScale(0.1, baseSize: 100, habitatSize: habitat),
      DragonPlacement.minScale,
    );
    // Habitat shorter side 300 / base 250 = 1.2 max.
    expect(
      DragonPlacement.clampScale(5, baseSize: 250, habitatSize: habitat),
      closeTo(1.2, 1e-9),
    );
    expect(
      DragonPlacement.clampScale(5, baseSize: 50, habitatSize: habitat),
      DragonPlacement.maxScale,
    );
  });

  test('clamped normalizes a stored placement for a smaller habitat', () {
    const stored = DragonPlacement(x: 0.95, y: 0.05, scale: 1.5);
    final p = stored.clamped(baseSize: 150, habitatSize: const Size(200, 300));
    // max scale = 200/150 = 1.333; box = 200 wide -> centered on x.
    expect(p.scale, closeTo(200 / 150, 1e-9));
    expect(p.x, 0.5);
    expect(p.y, greaterThanOrEqualTo(100 / 300));
  });

  test('normalizeDelta converts pixels to fractions of the habitat', () {
    expect(
      DragonPlacement.normalizeDelta(const Offset(30, 50), habitat),
      const Offset(0.1, 0.1),
    );
    expect(
      DragonPlacement.normalizeDelta(const Offset(5, 5), Size.zero),
      Offset.zero,
    );
  });
}
