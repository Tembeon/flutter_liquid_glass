import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';

import 'path_outlines.dart';
import 'shared.dart';

/// A heart of two curves, whose control points lie far outside of it.
Path _heart(Size size) {
  final Size(:width, :height) = size;
  return Path()
    ..moveTo(width / 2, height)
    ..cubicTo(
      -width * 0.35,
      height * 0.5,
      width * 0.1,
      -height * 0.25,
      width / 2,
      height * 0.2,
    )
    ..cubicTo(
      width * 0.9,
      -height * 0.25,
      width * 1.35,
      height * 0.5,
      width / 2,
      height,
    )
    ..close();
}

/// The same outline of short straight sides, which have no control points.
Path _cutHeart(Size size) {
  final contour = _heart(size).computeMetrics().single;
  return Path()..addPolygon([
    for (var k = 0; k < 600; k++)
      contour.getTangentForOffset(contour.length * k / 600)!.position,
  ], true);
}

void main() {
  const size = Size(180, 180);

  test('holds all of a curve and none of what pulls it', () {
    final drawn = _cutHeart(size).getBounds();
    final bounds = outlineBounds(_heart(size));
    expect(_heart(size).getBounds().width, greaterThan(size.width * 1.6));
    expect(bounds.expandToInclude(drawn), bounds);
    expect(drawn.inflate(2.5).expandToInclude(bounds), drawn.inflate(2.5));
  });

  test('is the bounds of the path where the outline touches them', () {
    const box = Rect.fromLTWH(3.3, 4.7, 151.1, 88.9);
    for (final path in [
      Path()..addRect(box),
      Path()..addOval(box),
      Path()..addRRect(RRect.fromRectXY(box, 20, 20)),
      Path()..addPolygon(const [
        Offset(1.1, 80),
        Offset(40, 2.2),
        Offset(99.9, 70),
      ], true),
      // Left open, and of two bodies.
      Path()
        ..addPolygon(const [
          Offset(5, 5),
          Offset(80.3, 9),
          Offset(30, 60.6),
        ], false)
        ..addOval(const Rect.fromLTWH(200, 10, 33.3, 20)),
      const StarBorder(points: 7).getOuterPath(box),
      bubblePath(const Size(220, 76)),
    ]) {
      expect(outlineBounds(path), path.getBounds());
    }
    expect(outlineBounds(Path()), Path().getBounds());
  });

  test('measures the same distances as on a grid around all that pulls it', () {
    final field = measuredField(_heart(size), step: 2)!;
    final wide = measuredField(_heart(size), step: 2, margin: 40)!;
    // Around the heart alone: about 180 points, and three nodes to a side.
    expect(field.columns, lessThan(100));
    expect(field.rows, lessThan(100));
    final by = (field.origin - wide.origin) / 2;
    expect(by, Offset(by.dx.roundToDouble(), by.dy.roundToDouble()));
    for (var row = 0; row < field.rows; row++) {
      for (var column = 0; column < field.columns; column++) {
        final there = (row + by.dy.round()) * wide.columns;
        expect(
          field.samples[(row * field.columns + column) * 4],
          wide.samples[(there + column + by.dx.round()) * 4],
        );
      }
    }
  });

  testWidgets(
    'glass of curves costs what glass of the same outline does',
    (
      tester,
    ) async {
      debugLiquidGlassReadsCopies = true;
      useView(tester, const Size(1179, 1179), pixelRatio: 3);
      final reports = <LiquidGlassFrameReport>[];
      LiquidGlassFrameReports.addListener(reports.add);
      addTearDown(() => LiquidGlassFrameReports.removeListener(reports.add));
      Future<int> pixels(Path Function(Size size) path) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: GridPaper(child: ColoredBox(color: Color(0xFFF0E0D0))),
                ),
                LiquidGlassLayer(
                  child: Center(
                    child: LiquidGlass(
                      shape: LiquidPathShape(path),
                      child: SizedBox.fromSize(size: size),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        await tester.pump();
        return reports.last.work.values.fold<int>(
          0,
          (sum, w) => sum + w.pixels,
        );
      }

      final curves = await pixels(_heart);
      expect(curves / await pixels(_cutHeart), lessThan(1.05));
    },
    skip: skipProperGlassTests,
    tags: 'composer',
  );
}
