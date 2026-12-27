import 'package:flutter/rendering.dart';

/// The way from [from]'s coordinates to [to]'s, the screen's when null,
/// wherever in the tree the two stand; [Matrix4.zero] where [to] shows as a
/// line or not at all.
///
/// [RenderObject.getTransformTo] is right for an ancestor alone: to any other
/// target it multiplies the two ways to their common ancestor in the wrong
/// order, and only plain offsets come out right.
Matrix4 transformBetween(RenderObject from, RenderObject? to) {
  if (to == null) return from.getTransformTo(null);
  var ancestor = from;
  var other = to;
  while (!identical(ancestor, other)) {
    final (own, others) = (ancestor.depth, other.depth);
    if (own >= others) ancestor = ancestor.parent!;
    if (own <= others) other = other.parent!;
  }
  final there = from.getTransformTo(ancestor);
  if (identical(ancestor, to)) return there;
  final back = to.getTransformTo(ancestor);
  return back.invert() == 0 ? Matrix4.zero() : (back..multiply(there));
}
