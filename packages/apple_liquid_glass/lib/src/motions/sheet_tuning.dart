import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';

/// The measured tuning of an iOS 27 sheet (UISheetPresentationController).
@internal
abstract final class SheetTuning {
  /// The spring a sheet presents, dismisses and moves between detents on (a
  /// fast release settles on [flingSpring]). UIKit runs a
  /// CASpringAnimation of stiffness 333.3 and damping 36.5, mass 1:
  /// response 0.344 s, critically damped.
  /// The simulator's frames fit it to 0.06 points.
  static const spring = Spring.response(_response);

  /// The spring a shown sheet follows the keyboard on as it rises or falls:
  /// the keyboard's own, critically damped, response 0.2667 s (stiffness
  /// 555, damping 47.1; iOS 27.2 simulator), the sheet laid out inside the
  /// keyboard's animation.
  static const keyboardSpring = Spring.response(0.2667);

  static const double _response = 0.3441;

  /// The medium detent as a fraction of the maximum (435.68 of 778 on a 402 x
  /// 874 screen), in a container taller than [shortContainer].
  static const double mediumFraction = 0.56;

  /// The medium detent as a fraction of the maximum in a container
  /// [shortContainer] points tall or less (UIKit's medium detent resolver).
  static const double shortMediumFraction = 0.63;

  /// The container height, in points, up to which the medium detent takes
  /// [shortMediumFraction].
  static const double shortContainer = 568;

  /// The display corner radius assumed for a floating sheet when the
  /// platform reports none: the iPhone 16 Pro's, where the floating
  /// sheet's bottom corners (62 - 8 = 54 unscaled points) were measured.
  static const double fallbackDisplayRadius = 62;

  /// How far momentum carries a released drag, in seconds of the release
  /// velocity: the sheet settles where its top lands moved on by the
  /// velocity times this, the nearest detent or, where the sheet may go,
  /// the screen's bottom edge. UIKit's projection; the simulator's
  /// projections match it at runtime.
  static const double projection = 0.099;

  /// The release speed, in points per second, below which a release
  /// projects nothing: the sheet settles on the detent nearest to where the
  /// finger let it go.
  static const double projectionFloor = 250;

  /// The release speed, in points per second, from which a release that
  /// would settle where it started goes one detent on in the velocity's
  /// direction (or off the screen from the smallest detent), and settles on
  /// [flingSpring]: a 956 pt/s flick 95 points below medium returned on the
  /// device, a 1005 pt/s one dismissed on the simulator.
  static const double flingVelocity = 1000;

  /// The spring a release from [flingVelocity] or faster settles on:
  /// [spring]'s response at damping 0.8 (three flick dismissals on the
  /// simulator fit 0.349 - 0.354 and 0.79).
  static const flingSpring = Spring.response(_response, dampingRatio: 0.8);

  /// Seconds between the lift of a tap on the grabber and the start of the
  /// detent change it causes: 0.045 and 0.065 measured on the device, less
  /// the recordings' 0.023 s from the touch to the sampled frame.
  static const double grabberTapDelay = 0.027;

  /// The limit, in unscaled points, that a sheet which cannot be dismissed
  /// approaches while it is pulled down: the drag below the smallest detent is
  /// rubber-banded (at `RubberBand.defaultCoefficient`) with this dimension. A
  /// simulator capture of a 200 point sheet pulled 134 points fits 200 to 0.3
  /// points rms; UIKit takes a quarter of the sheet's height capped at 200, so
  /// every phone reaches the cap.
  static const double refusedPullExtent = 200;

  /// The most a floating sheet stretches above its largest detent, in unscaled
  /// points: a drag up past it is rubber-banded (at
  /// `RubberBand.defaultCoefficient`) with a dimension of the room left to the
  /// maximum height, capped at this. A docked sheet has no room and does not
  /// move. Simulator capture: a medium-only sheet fits 100 (0.2 points rms over
  /// 240 points of travel), a 700 point detent with 78 points of room fits 78
  /// (0.5 points rms). Held iPhone 16 Pro drags confirm both dimensions within
  /// 1.5 points.
  static const double stretchLimit = 100;

  /// The docking progress at which a dragged sheet changes its background: past
  /// it the opaque fill animates in on [spring] and the glass goes once the
  /// fill is opaque; below it the glass returns and the fill animates out. The
  /// sheet takes the background of the detent nearest to it; the simulator
  /// flips the background between 600.0 and 602.7 points both ways, where the
  /// drag's docking progress crosses one half. The iPhone 16 Pro turns at
  /// 602.67 points (progress 0.5025).
  static const double backgroundSwitch = 0.5;

  /// The share of [refusedPullExtent] that a refused pull must exceed when the
  /// finger lifts for the sheet to report a dismiss attempt: UIKit tests the
  /// pull beyond the edge against a quarter of its rubber-band extent once the
  /// drag has ended, then calls `presentationControllerDidAttemptToDismiss`.
  static const double dismissAttemptShare = 0.25;
}
