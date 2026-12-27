import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// How much of the scroll view below the bars over it cover, at its top and
/// its bottom.
///
/// Flutter scrolls the caret of a field as the field takes the focus, the
/// keyboard rises, the user types and the arrow keys move it, until the scroll
/// view's box holds it, and the bars lie over that box: a field asks for these
/// insets around what it shows.
class const RevealInsets({
  /// What the bars cover.
  required final EdgeInsets insets,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Tells the fields in the scroll view [child] of [insets].
  this;

  /// The insets of the scroll view around [context] as they are now; none
  /// without one.
  ///
  /// A field reads them as it shows something: the bars may move at every frame
  /// of the keyboard's, and build no field then.
  static EdgeInsets of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RevealInsets>()?.insets ??
      EdgeInsets.zero;

  @override
  bool updateShouldNotify(RevealInsets oldWidget) => insets != oldWidget.insets;
}

/// What the scroll views around [context] show of [box], its render object or
/// one in it, in the coordinates of [box]: less what the bars over them cover
/// ([RevealInsets]) and what stands pinned over it. Null where nothing scrolls
/// it.
@internal
Rect? shownInScrollViews(BuildContext context, RenderBox box) {
  Rect? shown;
  void cut(RenderObject around, Rect? clip) {
    if (clip == null) return;
    final here = MatrixUtils.transformRect(
      transformBetween(around, box),
      clip,
    );
    // A box shrunk to nothing has no place in what is around it.
    if (here.hasNaN) return;
    shown = shown?.intersect(here) ?? here;
  }

  RenderObject child = box;
  for (var at = box.parent; at != null; at = at.parent) {
    if (at is RenderAbstractViewport) {
      cut(at, at.describeApproximatePaintClip(child));
    } else if (at is RenderSliver) {
      final under = _underPinned(at);
      if (under != null) cut(under, _pastOverlap(under));
    }
    child = at;
  }
  context.visitAncestorElements((element) {
    if (element.widget case RevealInsets(:final insets)
        when insets != EdgeInsets.zero) {
      if (element.renderObject case final RenderBox around?) {
        cut(around, insets.deflateRect(Offset.zero & around.size));
      }
    }
    return true;
  });
  return shown;
}

// The nearest of [sliver] and those before it in its scroll view that goes
// under what is pinned there, as the header of its section. All after it stand
// past that by their whole length.
RenderSliver? _underPinned(RenderSliver sliver) {
  final growth = sliver.constraints.growthDirection;
  final row = switch (sliver.parent) {
    final ContainerRenderObjectMixin<
      RenderSliver,
      ContainerParentDataMixin<RenderSliver>
    >
    row =>
      row,
    _ => null,
  };
  RenderSliver? at = sliver;
  while (at != null && at.constraints.growthDirection == growth) {
    if (at.constraints.overlap > 0) return at;
    at = growth == GrowthDirection.forward
        ? row?.childBefore(at)
        : row?.childAfter(at);
  }
  return null;
}

// What shows of the scroll view past what overlaps the start of [sliver], in
// the coordinates of [sliver], which begin where it paints: one that is pinned
// itself does so past the overlap.
Rect _pastOverlap(RenderSliver sliver) {
  final SliverConstraints(:overlap, :axisDirection, :growthDirection) =
      sliver.constraints;
  final from = overlap - sliver.geometry!.paintOrigin;
  final Rect(:left, :top, :right, :bottom) = Rect.largest;
  final end = sliver.paintBounds.bottomRight;
  return switch (applyGrowthDirectionToAxisDirection(
    axisDirection,
    growthDirection,
  )) {
    AxisDirection.down => Rect.fromLTRB(left, from, right, bottom),
    AxisDirection.up => Rect.fromLTRB(left, top, right, end.dy - from),
    AxisDirection.right => Rect.fromLTRB(from, top, right, bottom),
    AxisDirection.left => Rect.fromLTRB(left, top, end.dx - from, bottom),
  };
}
