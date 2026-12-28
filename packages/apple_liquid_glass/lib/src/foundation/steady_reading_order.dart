import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Flutter's reading order, in which things that only touch are no line.
///
/// [ReadingOrderTraversalPolicy] takes for one line all that overlaps the
/// topmost thing in height, by however little. Of two rows that touch, the edge
/// of the upper often lies a rounding error below that of the lower: in a grid
/// of them Tab then went on down a column in place of along the line, at other
/// rows each time the page was built.
@internal
class SteadyReadingOrder({super.requestFocusCallback})
    extends ReadingOrderTraversalPolicy {
  /// The order to go by where [around] is the policy: itself, unless it is
  /// Flutter's own reading order. One policy always gets the same, as a policy
  /// remembers the way the arrow keys came.
  static FocusTraversalPolicy? inPlaceOf(FocusTraversalPolicy? around) {
    if (around.runtimeType != ReadingOrderTraversalPolicy) return around;
    return _of[around!] ??= SteadyReadingOrder(
      requestFocusCallback: around.requestFocusCallback,
    );
  }

  static final _of = Expando<SteadyReadingOrder>();

  @override
  Iterable<FocusNode> sortDescendants(
    Iterable<FocusNode> descendants,
    FocusNode currentNode,
  ) {
    final places = [for (final node in descendants) _Place(node)];
    try {
      return [
        for (final place in ReadingOrderTraversalPolicy.sort(places))
          (place as _Place).node,
      ];
    } finally {
      for (final place in places) {
        place.dispose();
      }
    }
  }
}

// What Flutter's reading order asks of a node, with the height it goes by.
class _Place(final FocusNode node) extends FocusNode {
  // As much as Flutter takes off a semantics node, for the same reason, where
  // it orders those for a screen reader.
  static const double _touch = 0.1;

  @override
  BuildContext? get context => node.context;

  @override
  Rect get rect {
    final Rect(:left, :top, :right, :bottom) = node.rect;
    return Rect.fromLTRB(left, top + _touch, right, bottom - _touch);
  }
}
