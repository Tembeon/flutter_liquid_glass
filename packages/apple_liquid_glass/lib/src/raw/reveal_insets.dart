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
/// ([RevealInsets]). Null where nothing scrolls it.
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
