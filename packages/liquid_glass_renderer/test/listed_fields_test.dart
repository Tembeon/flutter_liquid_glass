import 'dart:io';

import 'package:api_listing/listed_fields.dart';
import 'package:flutter_test/flutter_test.dart';

/// The fields a member leaves out for a reason.
const _leftOut = {
  // Worked out from the fields its `==` names.
  'LevelStrip.==: bandFillCells',
  'LevelStrip.==: fillCells',
  // Its path is compared by identity, and the bounds are the path's.
  'LiquidGlassPathSilhouette.==: bounds',
  // Within one bucket of depth it only cuts how much is tiled exactly:
  // geometry encoded for the bucket serves it (`GeometryNeed.covers`).
  'GeometryNeed.==: exactInward',
};

void main() {
  test('every class of the package names all its fields where it lists them '
      'by hand', () {
    expect(fieldsLeftOut(Directory('lib')).toSet(), _leftOut);
  });
}
