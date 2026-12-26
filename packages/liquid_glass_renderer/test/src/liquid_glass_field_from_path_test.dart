import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// The four values of the node of [field] nearest [at].
(double, double, double, double) _node(LiquidGlassField field, Offset at) {
  final i = ((at.dx - field.origin.dx) / field.step).round();
  final j = ((at.dy - field.origin.dy) / field.step).round();
  final k = (j * field.columns + i) * 4;
  final s = field.samples;
  return (s[k], s[k + 1], s[k + 2], s[k + 3]);
}

void main() {
  test('the field of a circle holds its distance, its outward gradient and '
      'its radius as half thickness', () {
    const center = Offset(100, 80);
    final field = LiquidGlassField.fromPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: 40)),
    );
    for (final (at, distance, gx, gy) in [
      (const Offset(100, 80), -40.0, 0.0, 0.0),
      (const Offset(120, 80), -20.0, 1.0, 0.0),
      (const Offset(100, 60), -20.0, 0.0, -1.0),
      (const Offset(144, 80), 4.0, 1.0, 0.0),
      (const Offset(100, 124), 4.0, 0.0, 1.0),
    ]) {
      final (d, x, y, half) = _node(field, at);
      expect(d, closeTo(distance, 0.3), reason: '$at');
      // The gradient at the very center has no direction.
      if (distance > -40) {
        expect(x, closeTo(gx, 0.05), reason: '$at');
        expect(y, closeTo(gy, 0.05), reason: '$at');
      }
      expect(half, closeTo(40, 0.5));
    }
  });

  test('the grid covers the body with a margin of at least two nodes', () {
    final field = LiquidGlassField.fromPath(
      Path()..addRect(const Rect.fromLTWH(11, 7, 50, 30)),
      step: 4,
    );
    expect(field.origin.dx, lessThanOrEqualTo(11 - 8));
    expect(field.origin.dy, lessThanOrEqualTo(7 - 8));
    final right = field.origin.dx + (field.columns - 1) * field.step;
    final bottom = field.origin.dy + (field.rows - 1) * field.step;
    expect(right, greaterThanOrEqualTo(61 + 8));
    expect(bottom, greaterThanOrEqualTo(37 + 8));
    expect(field.samples.length, field.columns * field.rows * 4);
  });

  test('a hole is outside the body', () {
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: const Offset(60, 60), radius: 40))
      ..addOval(Rect.fromCircle(center: const Offset(60, 60), radius: 20));
    final field = LiquidGlassField.fromPath(ring);
    expect(_node(field, const Offset(60, 60)).$1, closeTo(20, 0.3));
    expect(_node(field, const Offset(90, 60)).$1, closeTo(-10, 0.3));
    // The ring is 20 thick.
    expect(_node(field, const Offset(90, 60)).$4, closeTo(10, 0.5));
  });

  test('contours that overlap form one body, with no edge inside it', () {
    final body = Path()
      ..addOval(Rect.fromCircle(center: const Offset(60, 60), radius: 40))
      ..addOval(Rect.fromCircle(center: const Offset(100, 60), radius: 40));
    final field = LiquidGlassField.fromPath(body);
    // (80, 60) lies on neither circle's edge but 20 inside both; the
    // nearest edge of the body is where the circles cross, at (80, 60 +-
    // 34.6).
    expect(_node(field, const Offset(80, 60)).$1, closeTo(-34.6, 0.5));
    // (98, 60) lies 2 inside the first circle's edge, which runs through
    // the second circle there and is no edge of the body: the nearest one
    // is where the circles cross, 39.0 away.
    expect(_node(field, const Offset(98, 60)).$1, closeTo(-39.0, 0.5));
  });

  test('every node lies at its distance from the nearest edge, on its side of '
      'it', () {
    final star = Path();
    for (var k = 0; k < 14; k++) {
      final at =
          const Offset(150, 150) +
          Offset.fromDirection(k * math.pi / 7, k.isEven ? 150 : 60);
      k == 0 ? star.moveTo(at.dx, at.dy) : star.lineTo(at.dx, at.dy);
    }
    star.close();
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(const Rect.fromLTWH(0.3, 0.7, 120, 120))
      ..addOval(const Rect.fromLTWH(30, 30, 50, 60));
    final apart = Path()
      ..addOval(const Rect.fromLTWH(0, 0, 40, 40))
      ..addRect(const Rect.fromLTWH(180, 150, 30, 70));
    // The edge is measured in pieces a point long, which cut a sharp tip.
    for (final (name, path, step, off) in [
      ('star', star, 5.0, 1.0),
      ('ring', ring, 2.0, 0.13),
      ('two bodies', apart, 3.0, 0.13),
    ]) {
      final edge = [
        for (final contour in path.computeMetrics())
          for (var at = 0.0; at < contour.length; at += 0.25)
            contour.getTangentForOffset(at)!.position,
      ];
      final field = LiquidGlassField.fromPath(path, step: step);
      for (var j = 0; j < field.rows; j++) {
        for (var i = 0; i < field.columns; i++) {
          final at = field.origin + Offset(i * field.step, j * field.step);
          final nearest = edge.fold(
            double.infinity,
            (least, to) => math.min(least, (to - at).distanceSquared),
          );
          final distance = field.samples[(j * field.columns + i) * 4];
          expect(
            distance.abs(),
            closeTo(math.sqrt(nearest), off),
            reason: '$name at $at',
          );
          if (distance.abs() > off) {
            expect(distance < 0, path.contains(at), reason: '$name at $at');
          }
        }
      }
    }
  });

  test('a spike thinner than a pixel is no deeper than a step of the grid', () {
    // The middle of a spike decided for all the ground around it: its tip ran
    // out into a square of glass, and the whole body was as deep as the square
    // is far from it.
    const round = Rect.fromLTWH(0, 0, 60, 60);
    final field = LiquidGlassField.fromPath(
      Path()
        ..addOval(round)
        ..moveTo(30, 130 / 3 - 0.5)
        ..lineTo(200, 130)
        ..lineTo(30, 130 / 3 + 0.5)
        ..close(),
    );
    for (var j = 0; j < field.rows; j++) {
      for (var i = 0; i < field.columns; i++) {
        final at = field.origin + Offset(i * field.step, j * field.step);
        if (round.inflate(2).contains(at)) continue;
        expect(
          field.samples[(j * field.columns + i) * 4],
          greaterThan(-field.step),
          reason: 'at $at',
        );
      }
    }
    expect(_node(field, const Offset(30, 30)).$4, closeTo(30, 0.5));
  });

  test('a corner of a few degrees reaches its point', () {
    final field = LiquidGlassField.fromPath(
      Path()..addPolygon(const [
        Offset.zero,
        Offset(100, 100),
        Offset(110, 90),
      ], true),
    );
    expect(_node(field, const Offset(-4, 0)).$1, closeTo(4, 0.02));
  });

  test('a body thinner than a step is still a body', () {
    final field = LiquidGlassField.fromPath(
      Path()..addRect(const Rect.fromLTWH(0, 1, 80, 2)),
      step: 4,
    );
    expect(_node(field, const Offset(40, 4)).$1, closeTo(1, 0.1));
    expect(_node(field, const Offset(40, 4)).$4, 1);
  });

  test('a wall thinner than a step is as thick wherever the grid meets it', () {
    // Nodes 2 apart from the corner on: on both edges of the wall, but for the
    // rounding, just inside one, or in neither.
    for (final at in [0.0, 0.1, 0.5, 1.0]) {
      for (final wall in [0.5, 1.0, 2.0]) {
        final outer = Rect.fromLTWH(at, at, 100, 100);
        final field = LiquidGlassField.fromPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(outer)
            ..addRect(outer.deflate(wall)),
        );
        expect(field.samples[3], 1, reason: 'a wall of $wall at $at');
      }
    }
  });

  test('a thickness given is the thickness everywhere', () {
    final field = LiquidGlassField.fromPath(
      Path()..addRect(const Rect.fromLTWH(0, 0, 80, 40)),
      thickness: 12,
    );
    expect(_node(field, const Offset(40, 20)).$4, 6);
    expect(_node(field, const Offset(-4, 20)).$4, 6);
  });

  test('a path that encloses nothing is refused', () {
    expect(() => LiquidGlassField.fromPath(Path()), throwsArgumentError);
    expect(
      () => LiquidGlassField.fromPath(
        Path()..addRect(const Rect.fromLTWH(0, 0, 10, 10)),
        step: 0,
      ),
      throwsArgumentError,
    );
  });

  test('a field is inside where the path fills, however its contours cross, '
      'and as deep as the edge is far', () {
    final random = math.Random(3);
    double between(double a, double b) => a + (b - a) * random.nextDouble();
    Offset point() => Offset(between(0, 160), between(0, 120));
    var inside = 0;
    for (var n = 0; n < 60; n++) {
      final path = Path()
        ..fillType = n.isEven ? PathFillType.nonZero : PathFillType.evenOdd;
      switch (n % 4) {
        case 0:
          path.addPolygon([for (var i = 0; i < 7; i++) point()], n % 3 == 0);
        case 1:
          path
            ..addOval(const Rect.fromLTWH(0, 0, 150, 110))
            ..addRect(Rect.fromPoints(point(), point()))
            ..addOval(Rect.fromPoints(point(), point()));
        case 2:
          // A line that encloses nothing runs through the body and past it.
          path
            ..addRRect(
              RRect.fromLTRBR(0, 0, 150, 90, const Radius.circular(24)),
            )
            ..moveTo(10, 10)
            ..lineTo(190, 60);
        case _:
          path.addPolygon([
            for (var i = 0; i < 200; i++)
              point() * 0.02 +
                  Offset.fromDirection(i * math.pi / 100, 60) +
                  const Offset(70, 70),
          ], true);
      }
      final field = LiquidGlassField.fromPath(path);
      final LiquidGlassField(:samples, :columns, :rows, :origin, :step) = field;
      for (var row = 0; row < rows; row++) {
        for (var column = 0; column < columns; column++) {
          final distance = samples[(row * columns + column) * 4];
          // On the edge itself neither says which side it is on.
          if (distance.abs() < 0.75) continue;
          final at = origin + Offset(column * step, row * step);
          // A path holds every point that lies on it, enclosed or not.
          final beside = at + const Offset(0.003, 0.0017);
          expect(distance < 0, path.contains(beside), reason: '$at of path $n');
          if (distance < 0) inside++;
          // No farther from the edge than its neighbor by more than the step.
          if (column + 1 < columns) {
            final next = samples[(row * columns + column + 1) * 4];
            expect(
              (next - distance).abs(),
              lessThan(step + 0.01),
              reason: '$at of path $n',
            );
          }
        }
      }
    }
    expect(inside, greaterThan(10000));
  });
}
