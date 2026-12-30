import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/drawn_shape.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_distances.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners.dart';

import 'shared.dart';

const _box = Rect.fromLTWH(30, 25, 200, 150);
const _view = Size(260, 200);

Widget _page({
  LiquidShape? shape,
  LiquidShape? other,
  bool fake = false,
  Color ground = const Color(0xFFF8FAFC),
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: LiquidGlassTheme.merge(
    fallback: fake
        ? LiquidGlassFallback.always
        : LiquidGlassFallback.whereUnavailable,
    standIn: LiquidGlassStandIn.fake,
    child: Stack(
      children: [
        // Stripes, so that the bevel moves what shows near the rim.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [const Color(0xFF1E3A8A), ground],
                stops: const [0.5, 0.5],
                tileMode: TileMode.repeated,
                end: const Alignment(-0.9, -1),
              ),
            ),
          ),
        ),
        if (shape != null)
          LiquidGlassLayer(
            settings: const LiquidGlassSettings.ios27Regular(
              castsShadow: false,
            ),
            child: LiquidGlassBlendGroup(
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: _box,
                    child: LiquidGlass(
                      shape: shape,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  if (other != null)
                    Positioned.fromRect(
                      rect: const Rect.fromLTWH(180, 150, 70, 40),
                      child: LiquidGlass(
                        shape: other,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  ),
);

int _off(RgbaImage a, RgbaImage b, int x, int y) {
  final (p, q) = (a.rgbaAt(x, y), b.rgbaAt(x, y));
  return [
    (p.r - q.r).abs(),
    (p.g - q.g).abs(),
    (p.b - q.b).abs(),
  ].reduce(math.max);
}

void main() {
  for (final fake in [false, true]) {
    final glass = fake ? 'fake glass' : 'glass';

    testWidgets('$glass ends at each corner where the shape does', (
      tester,
    ) async {
      const pixelRatio = 2.0;
      useView(tester, _view * pixelRatio, pixelRatio: pixelRatio);
      final bare = await pumpViewImage(tester, _page());
      const radii = [8.0, 51.0, 24.0, 40.0];
      for (var turn = 0; turn < 4; turn++) {
        final shape = LiquidRoundedSuperellipse.only(
          topLeft: radii[turn],
          topRight: radii[(turn + 1) % 4],
          bottomLeft: radii[(turn + 2) % 4],
          bottomRight: radii[(turn + 3) % 4],
        );
        final drawn = await pumpViewImage(
          tester,
          _page(shape: shape, fake: fake),
        );
        final outline = shape.getOuterPath(_box);
        // Whether the points a pixel and a half around lie as this one does.
        bool all(Offset at, {required bool inside}) => [
          for (var i = 0; i < 8; i++)
            at + Offset.fromDirection(i * math.pi / 4, 1.5 / pixelRatio),
        ].every((near) => outline.contains(near) == inside);

        var outside = 0;
        var holes = 0;
        var inside = 0;
        for (var y = 0; y < bare.height; y++) {
          for (var x = 0; x < bare.width; x++) {
            final at = Offset(x + 0.5, y + 0.5) / pixelRatio;
            final off = _off(bare, drawn, x, y);
            if (all(at, inside: false)) {
              // Glass of any shape leaves a trace of its rim around it.
              if (off > 12) outside++;
            } else if (all(at, inside: true)) {
              inside++;
              if (off == 0) holes++;
            }
          }
        }
        expect(outside, 0, reason: '$shape draws past its outline');
        expect(inside, greaterThan(100000));
        expect(holes, lessThan(inside / 100), reason: '$shape has holes');
      }
    }, skip: skipProperGlassTests);

    testWidgets('$glass whose left corners come to be its right ones does not '
        'jump', (tester) async {
      useView(tester, _view * 2, pixelRatio: 2);
      for (final (top, bottom) in const [
        (40.0, 47.0),
        (47.0, 8.0),
        (30.0, 30.0),
        (51.0, 0.0),
        (0.0, 20.0),
      ]) {
        final alike = await pumpViewImage(
          tester,
          _page(
            shape: LiquidRoundedSuperellipse.vertical(top: top, bottom: bottom),
            other: const LiquidOval(),
            fake: fake,
          ),
        );
        final apart = await pumpViewImage(
          tester,
          _page(
            shape: LiquidRoundedSuperellipse.only(
              topLeft: top,
              topRight: top + 0.001,
              bottomLeft: bottom,
              bottomRight: bottom,
            ),
            other: const LiquidOval(),
            fake: fake,
          ),
        );
        var differ = 0;
        for (var y = 0; y < alike.height; y++) {
          for (var x = 0; x < alike.width; x++) {
            if (_off(alike, apart, x, y) > 6) differ++;
          }
        }
        // The pixels on the diagonal of a sharp corner, which lie as near to
        // one side as to the other; fake glass draws its rim from a field.
        expect(
          differ,
          lessThan(fake ? 700 : 60),
          reason: 'corners of $top over $bottom',
        );
      }
    }, skip: skipProperGlassTests);
  }

  test('the quadrants are those dart:ui draws', () {
    final random = math.Random(3);
    double between(double a, double b) => a + (b - a) * random.nextDouble();
    for (var n = 0; n < 60; n++) {
      final size = Size(between(20, 400), between(20, 400));
      double radius() =>
          random.nextInt(5) == 0 ? 0 : between(0, size.shortestSide * 0.8);
      final shape = LiquidRoundedSuperellipse.only(
        topLeft: radius(),
        topRight: radius(),
        bottomLeft: radius(),
        bottomRight: radius(),
      );
      expect(shape.isLopsided, isTrue);
      final distances = ShapeDistances([
        ShapeRow.of(
          shape,
          size: size,
          center: size.center(Offset.zero),
          basis: (
            axisX: const Offset(1, 0),
            axisY: const Offset(0, 1),
            determinant: 1,
          ),
          devicePixelRatio: 1,
          blend: 0,
          startsGroup: true,
        ),
      ]);
      final outline = shape.getOuterPath(Offset.zero & size);
      for (var i = 0; i < 2000; i++) {
        final at = Offset(
          between(-4, size.width + 4),
          between(-4, size.height + 4),
        );
        final distance = distances.distanceTo(0, at.dx, at.dy);
        if (distance.abs() < 0.3) continue;
        expect(
          outline.contains(at),
          distance < 0,
          reason: '$at, $distance off $shape of $size',
        );
      }
    }
  });

  test('equal corners and sizes share their quadrants', () {
    SquircleCorners of(double radius) => SquircleCorners.of(
      BorderRadius.only(topLeft: Radius.circular(radius)),
      const Size(100, 80),
    );
    final first = of(12);
    expect(of(12), same(first));
    for (var i = 0; i < 100; i++) {
      of(20.0 + i);
      expect(of(12), same(first), reason: 'it was asked for all along');
    }
  });

  test('a shape has a radius for each corner', () {
    const shape = LiquidRoundedSuperellipse.only(
      topLeft: 4,
      topRight: 8,
      bottomLeft: 16,
      bottomRight: 32,
    );
    expect(shape.rawType, RawShapeType.squircleCorners);
    expect(
      shape.borderRadius,
      const BorderRadius.only(
        topLeft: Radius.circular(4),
        topRight: Radius.circular(8),
        bottomLeft: Radius.circular(16),
        bottomRight: Radius.circular(32),
      ),
    );
    expect(
      shape.scale(0.5),
      const LiquidRoundedSuperellipse.only(
        topLeft: 2,
        topRight: 4,
        bottomLeft: 8,
        bottomRight: 16,
      ),
    );
    expect(
      shape.copyWith(bottomLeft: 0),
      const LiquidRoundedSuperellipse.only(
        topLeft: 4,
        topRight: 8,
        bottomRight: 32,
      ),
    );
    expect(
      ShapeBorder.lerp(shape, const LiquidRoundedSuperellipse(radius: 0), 0.5),
      shape.scale(0.5),
    );
    expect(
      const LiquidRoundedSuperellipse.only(
        topLeft: 6,
        topRight: 6,
        bottomLeft: 9,
        bottomRight: 9,
      ),
      const LiquidRoundedSuperellipse.vertical(top: 6, bottom: 9),
    );
  });
}
