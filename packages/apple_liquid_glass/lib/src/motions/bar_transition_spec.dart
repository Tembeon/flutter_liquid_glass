import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/island_motion.dart';
import 'package:meta/meta.dart';

/// The tuning iOS 27 runs glass bar items that change on, when a toolbar's
/// items are replaced and when a navigation bar's buttons change on a push or a
/// pop.
///
/// Springs are given in SwiftUI's duration and bounce terms, here as
/// response and damping ratio = 1 - bounce.
///
/// Fidelity: a value from another source than the two below says so on
/// itself.
///
/// From UIKit's code: the springs, the appearance scale and blur and the
/// pulse (bars passport, "Spec - item transitions"). Fitted to recordings
/// of `setToolbarItems(_:animated:)` and of pushes on an iPhone 16 Pro and
/// the simulator: the delays that place them in time (the same section).
///
/// See also:
///
///  * `GlassBarMotion`, the motion that runs it.
///  * `GlassNavigationBar` and `GlassToolbar`, the bars that change.
@immutable
class GlassBarTransitionSpec {
  const GlassBarTransitionSpec._({
    this._frameSpring = GlassContainerTuning.toolbar,
    this.frameDelay = 0.05,
    this.birthStaggerDelay = 0.1,
    this._contentSpring = GlassContainerTuning.toolbar,
    this.contentDelay = 0.05,
    this.appearScale = 0.2,
    this.appearBlur = 10,
    this.pulseDelay = 0.065,
    this._pulseUpSpring = const Spring.response(0.292, dampingRatio: 0.5),
    this.pulseMaxScale = 1.2,
    this.pulseMaxPoints = 16,
    this.pulseHeightDownDelay = 0.113,
    this._pulseHeightDownSpring = const Spring.response(
      0.416,
      dampingRatio: 0.584,
    ),
    this.pulseWidthDownDelay = 0.142,
    this._pulseWidthDownSpring = const Spring.response(
      0.416,
      dampingRatio: 0.5,
    ),
    this.segmentDelay = 0.030,
    this.oversizedInPlace = true,
    this.inPlace = false,
    this.appearsAtOnce = false,
  });

  final Spring _frameSpring;

  /// The time from the change to the start of the frame motion, in seconds,
  /// from the call.
  final double frameDelay;

  /// The time from the change to the start of the frame motion of a
  /// capsule that moves while a capsule of its side grows out of a
  /// survivor, in seconds: the survivor waits for the newborn.
  ///
  /// Fitted to recordings (bars passport, "Spec - item transitions").
  final double birthStaggerDelay;

  final Spring _contentSpring;

  /// The time from the change to the start of the item motion, in
  /// seconds.
  final double contentDelay;

  /// The scale an item or a capsule is born at and leaves at.
  final double appearScale;

  /// The blur of an item that is born or leaves, at its smallest.
  final double appearBlur;

  /// The time from the change to the start of the size pulse, in seconds,
  /// from the call: a frame or two before UIKit's own delay, which counts
  /// from the commit.
  ///
  /// Fitted to recordings (bars passport, "Spec - item transitions").
  final double pulseDelay;

  final Spring _pulseUpSpring;

  /// The largest relative swell.
  final double pulseMaxScale;

  /// The largest swell in points.
  final double pulseMaxPoints;

  /// The time from the start of the swell to the return of the height, in
  /// seconds.
  final double pulseHeightDownDelay;

  final Spring _pulseHeightDownSpring;

  /// The time from the start of the swell to the return of the width, in
  /// seconds.
  final double pulseWidthDownDelay;

  final Spring _pulseWidthDownSpring;

  /// The time from the change to the start of a group that appears or
  /// leaves in place, in seconds: on a side of the bar that had no group
  /// or keeps none, or too large for its survivor (see [oversizedInPlace]).
  ///
  /// Such a group does not grow out of a neighbour: it stands at its own
  /// place, scaled by [pulseScaleFor] its length per axis, blurred by
  /// [appearBlur] and transparent, and comes in (or goes) on
  /// [frameSpring], scale, opacity and blur on one progress.
  ///
  /// Fitted to `setToolbarItems(_:animated:)` filling and emptying a toolbar
  /// side on an iPhone 16 Pro (bars passport, "Spec - per-segment
  /// transitions").
  final double segmentDelay;

  /// Whether a group too large for the group it would grow out of (or
  /// shrink into) appears (or leaves) in place instead.
  ///
  /// A group born beside a group of its side that stays grows out of that
  /// survivor: its own box fitted inside the survivor's box before the
  /// change (the size of each axis at most the survivor's, the place as
  /// near its own as fits), at [appearScale]; a group that goes shrinks
  /// into the survivor's box after the change the same way. When the group
  /// is wider or taller than the survivor, a toolbar shows it in place,
  /// while a navigation bar still grows it out of the survivor's own box.
  ///
  /// Measured on an iPhone 16 Pro (bars passport, "Spec - the birth and
  /// death law").
  final bool oversizedInPlace;

  /// Whether every group appears and leaves in place, none growing out of
  /// a survivor or shrinking into one: a bar fading as its page cross-fades.
  final bool inPlace;

  /// Whether a group that appears in place shows at once at its full size,
  /// as a toolbar's items do when a pop brings them back.
  final bool appearsAtOnce;

  /// iOS 27's values for a toolbar whose items are replaced.
  static const standard = GlassBarTransitionSpec._();

  /// iOS 27's values for a toolbar as a pop brings its page back: a group
  /// that comes back where none stood shows at once at its full size, and
  /// the rest change as [standard] has them, a group that leaves in place
  /// included.
  ///
  /// Measured on the iOS 27.2 simulator (islands passport, "Spec").
  static const toolbarPop = GlassBarTransitionSpec._(appearsAtOnce: true);

  /// iOS 27's values for a navigation bar on a push or a pop, which starts
  /// later than a toolbar's item replacement: from the call to
  /// `pushViewController` or `popViewController`.
  ///
  /// Fitted to recordings of pushes and pops (bars passport, "Spec -
  /// per-segment transitions").
  static const navigation = GlassBarTransitionSpec._(
    frameDelay: 0.062,
    segmentDelay: 0.058,
    oversizedInPlace: false,
  );

  /// iOS 27's values for a navigation bar as a page zooms in or out: the
  /// capsules morph between the two pages' groups, swelling as a push's do,
  /// at once with the card; the items fade and shrink out and fade in at
  /// once too, on the card's own progress, which a critically damped spring
  /// of response 0.32 follows (0.27 on a pop, NEAR); no blur.
  ///
  /// Fitted to the iOS 27.2 simulator (runtime-gaps-27.2 passport, "Bars
  /// during a zoom push / pop").
  static const zoom = GlassBarTransitionSpec._(
    frameDelay: 0,
    segmentDelay: 0,
    contentDelay: 0,
    contentSpring: Spring.response(0.32),
    appearBlur: 0,
  );

  /// iOS 27's values for a bar as its page cross-fades under Prefer
  /// Cross-Fade Transitions: every group fades in place, unblurred, on a
  /// critically damped spring of response 0.40 that stands in for the page's
  /// 0.5 s ease-in-out (NEAR).
  static const crossFade = GlassBarTransitionSpec._(
    frameSpring: Spring.response(0.40),
    frameDelay: 0,
    segmentDelay: 0,
    appearBlur: 0,
    inPlace: true,
  );

  /// This spec under Reduce Motion: items appear at full size, unblurred,
  /// with no swell; its springs move on their own [Spring.reduced] forms.
  GlassBarTransitionSpec get reduced => GlassBarTransitionSpec._(
    frameSpring: _frameSpring,
    frameDelay: frameDelay,
    birthStaggerDelay: birthStaggerDelay,
    contentSpring: _contentSpring,
    contentDelay: contentDelay,
    appearScale: 1,
    appearBlur: 0,
    pulseDelay: pulseDelay,
    pulseUpSpring: _pulseUpSpring,
    pulseMaxScale: 1,
    pulseMaxPoints: 0,
    pulseHeightDownDelay: pulseHeightDownDelay,
    pulseHeightDownSpring: _pulseHeightDownSpring,
    pulseWidthDownDelay: pulseWidthDownDelay,
    pulseWidthDownSpring: _pulseWidthDownSpring,
    segmentDelay: segmentDelay,
    oversizedInPlace: oversizedInPlace,
    inPlace: inPlace,
    appearsAtOnce: appearsAtOnce,
  );

  /// The swell of a capsule [length] long, as a factor.
  double pulseScaleFor(double length) =>
      length <= 0 ? 1 : math.min(pulseMaxScale, 1 + pulseMaxPoints / length);
}

/// Package-internal members of [GlassBarTransitionSpec].
@internal
extension GlassBarTransitionSpecInternal on GlassBarTransitionSpec {
  /// The spring a capsule's frame moves on: the toolbar container's,
  /// 0.416 s with bounce 0.25 ([GlassContainerTuning.toolbar]);
  /// under Reduce Motion its [Spring.reduced] form, critically damped at
  /// the same response.
  Spring get frameSpring => _frameSpring;

  /// The spring items appear, leave and travel on; under Reduce Motion its
  /// [Spring.reduced] form, as [frameSpring]'s.
  ///
  /// Fitted to recordings (bars passport, "Spec - item transitions").
  Spring get contentSpring => _contentSpring;

  /// The spring a changed capsule swells on: 0.292 s, bounce 0.5.
  Spring get pulseUpSpring => _pulseUpSpring;

  /// The spring the height returns on: 0.416 s, bounce 0.416.
  Spring get pulseHeightDownSpring => _pulseHeightDownSpring;

  /// The spring the width returns on: 0.416 s, bounce 0.5.
  Spring get pulseWidthDownSpring => _pulseWidthDownSpring;
}
