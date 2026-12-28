import 'dart:typed_data';

import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:meta/meta.dart';

/// What the geometry pass reads of one shape from a texture, four floats a
/// texel: the nodes of a path's field, or the quadrants of a `SquircleCorners`.
@internal
typedef ShapeTexels = ({Float32List samples, int columns, int rows});

/// A field as a texture holds it.
@internal
extension FieldTexels on LiquidGlassField {
  /// The nodes, a texel each.
  ShapeTexels get texels => (samples: samples, columns: columns, rows: rows);
}
