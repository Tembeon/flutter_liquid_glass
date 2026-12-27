import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/level_outline.dart';

const _columns = 60;
const _rows = 50;
const _step = 2.0;
const _origin = Offset(-7, 11);

Path _outline(double Function(Offset at) distance) {
  final values = Float64List(_columns * _rows);
  for (var row = 0; row < _rows; row++) {
    for (var column = 0; column < _columns; column++) {
      values[row * _columns + column] = distance(
        _origin + Offset(column * _step, row * _step),
      );
    }
  }
  return levelOutline(
    values,
    columns: _columns,
    rows: _rows,
    origin: _origin,
    step: _step,
  );
}

double Function(Offset) _circle(Offset center, double radius) =>
    (at) => (at - center).distance - radius;

// How far [path] lies from where [distance] is zero, at most.
double _off(Path path, double Function(Offset at) distance) {
  var worst = 0.0;
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += 0.5) {
      final position = metric.getTangentForOffset(at)!.position;
      worst = math.max(worst, distance(position).abs());
    }
  }
  return worst;
}

void main() {
  test('a circle comes back within a twentieth of a pixel', () {
    final circle = _circle(const Offset(50.3, 60.7), 30);
    final path = _outline(circle);
    expect(path.computeMetrics(), hasLength(1));
    expect(_off(path, circle), lessThan(0.05));
  });

  test('a hole stays open, also beside shapes that fill by winding', () {
    const center = Offset(50, 60);
    double ring(Offset at) => ((at - center).distance - 25).abs() - 8;
    final path = _outline(ring);
    expect(path.computeMetrics(), hasLength(2));
    expect(_off(path, ring), lessThan(0.1));
    for (final outline in [
      path,
      Path()
        ..addOval(Rect.fromCircle(center: const Offset(82, 60), radius: 12))
        ..addPath(path, Offset.zero),
    ]) {
      expect(outline.contains(center), isFalse);
      expect(outline.contains(center + const Offset(0, 25)), isTrue);
      expect(outline.contains(center + const Offset(24, 0)), isTrue);
      expect(outline.contains(center + const Offset(0, 40)), isFalse);
    }
  });

  test('what reaches past the grid closes at its rim', () {
    final path = _outline((at) => (at.dy - 60).abs() - 10);
    final bounds = path.getBounds();
    expect(path.computeMetrics(), hasLength(1));
    expect(bounds.left, closeTo(_origin.dx, _step));
    expect(bounds.right, closeTo(_origin.dx + (_columns - 1) * _step, _step));
    expect(bounds.top, closeTo(50, 0.01));
    expect(bounds.bottom, closeTo(70, 0.01));
  });

  test('two bodies that touch at a corner of the grid stay whole', () {
    for (final apart in [-0.6, 0.6]) {
      double pair(Offset at) => math.min(
        (at - const Offset(40, 50)).distance,
        (at - const Offset(70, 80)).distance,
      );
      final radius = 15 * math.sqrt2 - apart / 2;
      double bodies(Offset at) => pair(at) - radius;
      final path = _outline(bodies);
      expect(path.contains(const Offset(40, 50)), isTrue);
      expect(path.contains(const Offset(70, 80)), isTrue);
      expect(path.contains(const Offset(70, 50)), isFalse);
      for (final metric in path.computeMetrics()) {
        expect(metric.isClosed, isTrue);
      }
    }
  });

  test('nothing inside is an empty path', () {
    expect(_outline((_) => 1).computeMetrics(), isEmpty);
  });
}
