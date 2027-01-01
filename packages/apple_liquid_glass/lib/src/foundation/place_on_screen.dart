import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:flutter/rendering.dart';

/// Where [rect] of [box] is, in global coordinates, or null where nothing
/// tells: [box] shows nowhere.
///
/// A row that its list only keeps alive, out of view, has no way to the screen
/// ([RenderObject.getTransformTo] gives zeros): it is where the list has its
/// place, as if all the rows between were built.
Rect? placeOnScreen(RenderBox box, Rect rect) {
  RenderObject from = box;
  var place = rect;
  RenderObject child = box;
  for (var at = box.parent; at != null; at = at.parent) {
    if (at is RenderSliverMultiBoxAdaptor &&
        child is RenderBox &&
        !at.paintsChild(child)) {
      if (!child.hasSize || at.childScrollOffset(child) == null) return null;
      place = MatrixUtils.transformRect(
        transformBetween(from, child),
        place,
      ).shift(_offsetOf(child, at));
      from = at;
    }
    child = at;
  }
  final shown = MatrixUtils.transformRect(from.getTransformTo(null), place);
  return shown.isFinite ? shown : null;
}

// As `RenderSliverHelpers.applyPaintTransformForBoxChild` puts a row in view.
Offset _offsetOf(RenderBox row, RenderSliverMultiBoxAdaptor list) {
  final constraints = list.constraints;
  final vertical = constraints.axis == Axis.vertical;
  final along = list.childMainAxisPosition(row);
  final across = switch (row.parentData) {
    SliverGridParentData(:final crossAxisOffset?) => crossAxisOffset,
    _ => 0.0,
  };
  final backward =
      axisDirectionIsReversed(constraints.axisDirection) ==
      (constraints.growthDirection == GrowthDirection.forward);
  final length = vertical ? row.size.height : row.size.width;
  final from = backward ? list.geometry!.paintExtent - length - along : along;
  return vertical ? Offset(across, from) : Offset(from, across);
}
