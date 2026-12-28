// The outlines fake glass joins (glass_joins.dart) are worked out in Dart. They
// are those real glass draws only while the shapes measure there as they do in
// the geometry shader: scene_oracle.dart, which scene_oracle_twin_test.dart
// holds to the shader, says how that is.

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_distances.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

import 'scene_oracle.dart';

const _width = 300.0;
const _height = 240.0;

// The shapes of [shapes] each with those of its blend group, in paint order.
List<List<int>> _groupsOf(List<OracleShape> shapes) {
  final groups = <List<int>>[];
  for (final (i, shape) in shapes.indexed) {
    if (shape.startsGroup) groups.add([]);
    groups.last.add(i);
  }
  return groups;
}

// [shapes] encoded with boxes no point lies outside of.
ShapeSet _unboxed(List<OracleShape> shapes) {
  final set = encodeOracle(shapes);
  return ShapeSet.rows(
    shapes: set.shapes,
    boxes: [
      for (final _ in shapes) ...const [-1e6, -1e6, 1e6, 1e6],
    ],
    superellipses: set.superellipses,
    superellipsesLower: set.superellipsesLower,
    fields: set.fields,
    corners: set.corners,
  );
}

void main() {
  for (final (:paths, :corners) in const [
    (paths: false, corners: false),
    (paths: true, corners: false),
    (paths: false, corners: true),
  ]) {
    test('shapes${paths
            ? ' and paths'
            : corners
            ? ' and squircles with four corners of their own'
            : ''} measure as the geometry shader measures them, alone and '
        'fused', () {
      final random = Random(7);
      final types = <RawShapeType>{};
      var fused = 0;
      var held = 0;
      for (var scene = 0; scene < 200; scene++) {
        final shapes = randomOracleScene(
          random,
          count: 6,
          width: _width,
          height: _height,
          paths: paths,
          corners: corners,
        );
        types.addAll(shapes.map((shape) => shape.type));
        final boxed = ShapeDistances(encodeOracle(shapes).rows);
        final distances = ShapeDistances(_unboxed(shapes).rows);
        for (final group in _groupsOf(shapes)) {
          final blend = shapes[group.first].blend;
          // A shape that is turned or scaled may measure nearer than its box:
          // the shader leaves it out there too.
          final upright = group.every(
            (i) => shapes[i].basis == (1.0, 0.0, 0.0, 1.0),
          );
          for (var i = 0; i < 200; i++) {
            final x = random.nextDouble() * _width;
            final y = random.nextDouble() * _height;
            final alone = shapeAt(shapes[group.last], x, y);
            final together = sceneAt(
              shapes,
              x,
              y,
              members: [for (final (at, i) in group.indexed) (i, at == 0)],
            );
            final reason = 'at ($x, $y) of $shapes, shapes $group';
            final near = 1e-3 * (1 + alone.distance.abs());
            expect(
              distances.distanceTo(group.last, x, y),
              closeTo(alone.distance, near),
              reason: reason,
            );
            distances.sampleUnion(group, x, y, blend);
            expect(
              distances.distance,
              closeTo(
                together.distance,
                1e-3 * (1 + together.distance.abs()),
              ),
              reason: reason,
            );
            expect(
              Offset(distances.opticalX, distances.opticalY),
              within(distance: 1e-2, from: Offset(together.ox, together.oy)),
              reason: reason,
            );
            if (upright && together.distance < 1) {
              boxed.sampleUnion(group, x, y, blend);
              expect(
                boxed.distance,
                closeTo(together.distance, near),
                reason: reason,
              );
              held++;
            }
            if (group.length > 1 && together.distance < alone.distance) fused++;
          }
        }
      }
      expect(types.contains(RawShapeType.path), paths);
      expect(types.contains(RawShapeType.squircleCorners), corners);
      expect(types, contains(RawShapeType.ellipse));
      expect(fused, greaterThan(1000));
      expect(held, greaterThan(500));
    });
  }

  test('the shares of the members mix as their looks do', () {
    OracleShape circle(double x) => OracleShape(
      type: RawShapeType.ellipse,
      width: 60,
      height: 60,
      centerX: x,
      centerY: 100,
      blend: 40,
      startsGroup: x == 60,
    );
    final distances = ShapeDistances(
      encodeOracle([circle(60), circle(128), circle(196)]).rows,
    );
    List<double> sharesAt(double x) {
      final shares = Float64List(4);
      distances.sampleUnion(
        [0, 1, 2],
        x,
        100,
        40,
        shares: shares,
        sharesAt: 1,
      );
      expect(shares.first, 0);
      return shares.sublist(1);
    }

    expect(sharesAt(60), [1, 0, 0]);
    expect(sharesAt(94), [0.5, 0.5, 0]);
    expect(sharesAt(128), [0, 1, 0]);
    expect(sharesAt(196), [0, 0, 1]);
    // 14 from the first against 18 from the second.
    expect(sharesAt(92).first, closeTo(0.55, 1e-9));
  });
}
