import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/shape_distances.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners.dart';
import 'package:meta/meta.dart';

/// The field of a squircle whose left corners differ from its right ones, for
/// fake glass: its surface shader tells a shape from a few numbers, and draws
/// any other from the nodes of a field.
@internal
extension SquircleCornersField on SquircleCorners {
  /// The field of the shape in a box of its size, its top left corner at the
  /// origin, measured anew each time: some 200 KB for a sheet, so what draws it
  /// holds it, for as long as it does (`FakeGlassShapeNodes`).
  LiquidGlassField measuredField() {
    final Size(:width, :height) = size;
    final step = PathShapeBody.stepIn(size);
    const margin = measuredFieldMargin;
    final columns = (width / step).ceil() + 2 * margin + 1;
    final rows = (height / step).ceil() + 2 * margin + 1;
    final origin = Offset(-margin * step, -margin * step);
    final box = Offset.zero & size;
    final distances = ShapeDistances([
      ShapeRow.of(
        LiquidRoundedSuperellipse.only(
          topLeft: corners.topLeft.x,
          topRight: corners.topRight.x,
          bottomLeft: corners.bottomLeft.x,
          bottomRight: corners.bottomRight.x,
        ),
        size: size,
        center: box.center,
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
    final samples = Float32List(columns * rows * 4);
    final half = size.shortestSide / 2;
    var at = 0;
    for (var row = 0; row < rows; row++) {
      final y = origin.dy + row * step;
      for (var column = 0; column < columns; column++, at += 4) {
        distances.sampleUnion(const [0], origin.dx + column * step, y, 0);
        samples[at] = distances.distance;
        samples[at + 1] = distances.opticalX;
        samples[at + 2] = distances.opticalY;
        samples[at + 3] = half;
      }
    }
    return LiquidGlassField(
      samples: samples,
      columns: columns,
      rows: rows,
      origin: origin,
      step: step,
      edge: Path()..addRSuperellipse(corners.toRSuperellipse(box)),
    );
  }
}
