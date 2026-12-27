import 'package:flutter/rendering.dart';

/// A render object that a motion has draw what it holds through a fade, a blur
/// or a clip.
///
/// What draws in one place for something that stands in another, as the flat
/// renderer draws the one body that close islands run together into, looks for
/// one among its ancestors: under a [veiled] one it would show unfaded.
///
/// ```dart
/// bool drawnAsIs(RenderObject node, RenderObject stage) {
///   for (var at = node.parent; !identical(at, stage); at = at?.parent) {
///     if (at case MotionVeil(veiled: true)) return false;
///   }
///   return true;
/// }
/// ```
///
/// See also:
///
///  * `MotionTransition`, `MotionPosed`, `MotionLayout` and `Matched`, whose
///    boxes are such objects.
///  * [RenderObject.paintsChild], which answers whether one draws its child at
///    all.
///  * `MotionCarrier`, which moves what it holds.
abstract interface class MotionVeil() {
  /// Whether it draws what it holds faded, blurred or clipped now.
  bool get veiled;
}
