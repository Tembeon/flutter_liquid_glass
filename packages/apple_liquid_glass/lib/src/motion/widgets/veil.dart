import 'package:flutter/rendering.dart';

/// A render object that draws a child through a fade, a blur or a clip of its
/// own.
///
/// It answers what the child shows as, as [RenderObject.applyPaintTransform]
/// answers where. Two kinds of things look for one among their ancestors:
///
///  * A presentation that goes back into a `MotionSource` there goes as faint
///    as the child is (`SourceGeometry.opacity`).
///  * What draws in one place for something that stands in another, as the flat
///    renderer draws the one body that close islands run together into, does
///    it in the child for the while: elsewhere it would show unfaded.
///
/// ```dart
/// double shownIn(RenderObject node, RenderObject stage) {
///   var shown = 1.0;
///   var child = node;
///   while (!identical(child, stage)) {
///     final parent = child.parent!;
///     shown *= MotionVeil.fadeBy(parent, child);
///     child = parent;
///   }
///   return shown;
/// }
/// ```
///
/// See also:
///
///  * `MotionTransition`, `MotionPosed`, `MotionLayout`, `Matched` and
///    `GlassPageRoute`, whose boxes are such objects.
///  * [RenderObject.paintsChild], which answers whether one draws its child at
///    all.
///  * `MotionCarrier`, which moves what it holds.
abstract interface class const MotionVeil() {
  /// Creates a veil.
  this;

  /// The opacity [child] is drawn at now.
  double fadeOf(RenderObject child);

  /// Whether [child] is drawn blurred, or clipped where
  /// [RenderObject.describeApproximatePaintClip] tells of no clip, now.
  bool blursOrClips(RenderObject child);

  /// The opacity [host] draws its [child] at now: [fadeOf] of a [MotionVeil],
  /// that of Flutter's `Opacity`, `FadeTransition` and their slivers, and 1 of
  /// any other.
  static double fadeBy(RenderObject host, RenderObject child) => switch (host) {
    final MotionVeil veil => veil.fadeOf(child),
    RenderOpacity(:final opacity) => opacity,
    RenderAnimatedOpacityMixin(:final opacity) => opacity.value,
    RenderSliverOpacity(:final opacity) => opacity,
    _ => 1,
  };
}
