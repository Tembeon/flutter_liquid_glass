import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show MotionAnimation, MotionPose, Spring, TimingCurve;
export 'package:apple_liquid_glass/motion/widgets.dart' show ContentTransition;

part 'package:apple_liquid_glass/src/widgets/presentations/motion_style.style.g.dart';

/// How a page, an alert or a popover comes and goes, in place of iOS's; a null
/// field leaves it to the theme's style, then the measured motion.
///
/// ```dart
/// const GlassAlertStyle(
///   motion: GlassPresentationMotionStyle(
///     open: Spring.response(0.45, dampingRatio: 0.7),
///     transition: ContentTransition.slide(offset: Offset(0, 80)),
///   ),
/// )
/// ```
///
/// A presentation reads it once, when it is shown, from the context it is shown
/// from, as Flutter's route transitions read their theme when they are pushed.
/// Whatever it says, the presentation turns around where it is, follows a
/// finger or Android's back gesture that takes it, and takes the focus and goes
/// as it always does.
///
/// Under Reduce Motion it keeps [open] and [close], which then move without a
/// bounce, and fades in place of [transition].
///
/// Fidelity. UIKit gives an app no say over the motion of these, so one that
/// moves by this no longer moves as iOS's.
///
/// See also:
///
///  * `GlassPageStyle.motion`, `GlassAlertStyle.motion` and
///    `GlassPopoverStyle.motion`, which hold it.
///  * `GlassSheetMotionStyle` and `GlassMenuMotionStyle`, for the two whose
///    motion a finger shapes.
///  * [ContentTransition], which has fades, slides and scales and may be
///    extended.
@immutable
final class const GlassPresentationMotionStyle({
  /// What it comes in on: a [Spring] or a [TimingCurve].
  final MotionAnimation? open,

  /// What it leaves on.
  final MotionAnimation? close,

  /// How it looks on the way in, and back out the same way.
  ///
  /// It wears the pose of incoming content ([ContentTransition.poseAt]) at its
  /// progress in both directions, so that it can turn around anywhere. An
  /// offset across the screen goes with the reading direction: a positive one
  /// is toward the trailing side.
  final ContentTransition? transition,
}) with Diagnosticable, _$GlassPresentationMotionStyle {
  /// Creates a style.
  this;

  /// The style between [a] and [b] at [t].
  static GlassPresentationMotionStyle? lerp(
    GlassPresentationMotionStyle? a,
    GlassPresentationMotionStyle? b,
    double t,
  ) => _$lerpGlassPresentationMotionStyle(a, b, t);
}

/// What a presentation wears of a [ContentTransition].
@internal
extension PresentedTransition on ContentTransition {
  /// The look of what comes in, or of what it covers unless [incoming], at
  /// [progress] of the way, across the screen as [direction] reads.
  MotionPose wornAt(
    double progress, {
    required TextDirection direction,
    bool incoming = true,
  }) {
    final pose = poseAt(progress, incoming: incoming);
    if (direction == TextDirection.ltr) return pose;
    return MotionPose(
      offset: Offset(-pose.offset.dx, pose.offset.dy),
      offsetFraction: Offset(-pose.offsetFraction.dx, pose.offsetFraction.dy),
      scale: pose.scale,
      rotation: -pose.rotation,
      opacity: pose.opacity,
      blur: pose.blur,
    );
  }
}
