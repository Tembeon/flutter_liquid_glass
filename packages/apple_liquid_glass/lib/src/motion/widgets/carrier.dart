import 'package:flutter/rendering.dart';

/// A render object that goes from its last place to the one it is laid out in
/// by itself, and takes what it holds along, middle on middle.
///
/// What animates its own way when a parent moves it, as the items of a
/// selector do, looks for one among its ancestors and makes up only for its
/// way from the [carriedCenter] of the nearest: the rest it would go twice.
///
/// ```dart
/// Offset origin(RenderObject node) {
///   var offset = Offset.zero;
///   while (node.parent is RenderBox) {
///     if (node case MotionCarrier(:final carriedCenter?)) {
///       return offset - carriedCenter;
///     }
///     if (node.parentData case final BoxParentData data) {
///       offset += data.offset;
///     }
///     node = node.parent!;
///   }
///   return offset;
/// }
/// ```
///
/// See also:
///
///  * `MotionLayout`, whose children are drawn by one each.
///  * `MotionResolveHost`, where a render object places what was just laid
///    out.
abstract interface class MotionCarrier() {
  /// The middle of the box as it was last laid out, in its own coordinates, or
  /// null while it stands where it is laid out.
  Offset? get carriedCenter;
}
