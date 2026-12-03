import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';

/// The measured tuning of an iOS 27 sheet (UISheetPresentationController).
@internal
abstract final class SheetTuning {
  /// The spring a sheet presents, dismisses and moves between detents on; a
  /// fast release settles on [flingSpring].
  ///
  /// Critically damped, response 0.344 s: UIKit's `CASpringAnimation` of
  /// stiffness 333.3 and damping 36.5, mass 1. From UIKit's code (sheets
  /// passport, "Spec - motion").
  static const spring = Spring.response(_response);

  static const double _response = 0.3441;

  /// The medium detent as a fraction of the maximum, in a container taller
  /// than [shortContainer].
  ///
  /// Measured: 435.68 of 778 on a 402 x 874 screen (sheets passport,
  /// "Spec - motion").
  static const double mediumFraction = 0.56;

  /// The medium detent as a fraction of the maximum in a container
  /// [shortContainer] points tall or less.
  ///
  /// From UIKit's code: its medium detent resolver.
  static const double shortMediumFraction = 0.63;

  /// The container height, in points, up to which the medium detent takes
  /// [shortMediumFraction].
  ///
  /// From UIKit's code: its medium detent resolver.
  static const double shortContainer = 568;

  /// The display corner radius assumed for a floating sheet when the
  /// platform reports none: the iPhone 16 Pro's.
  ///
  /// Measured: the floating sheet's bottom corners there were 62 - 8 = 54
  /// unscaled points (sheets passport, "Spec - corners").
  static const double fallbackDisplayRadius = 62;

  /// How far momentum carries a released drag: the sheet settles where its
  /// top lands moved on by UIKit's fast projection of the release velocity
  /// ([Projection.fast]), on the nearest detent or, where the sheet may go,
  /// the screen's bottom edge.
  ///
  /// A release slower than 250 points a second projects nothing: the sheet
  /// settles on the detent nearest to where the finger let it go. From
  /// UIKit's code (sheets passport, "Spec - release, from UIKit's code
  /// checked on every drag recording").
  static final Projection release = Projection.fast.copyWith(minSpeed: 250);

  /// The release speed, in points per second, from which a release that
  /// would settle where it started goes one detent on in the velocity's
  /// direction (or off the screen from the smallest detent), and settles on
  /// [flingSpring].
  ///
  /// From UIKit's code (sheets passport, "Spec - release, from UIKit's code
  /// checked on every drag recording").
  static const double flingVelocity = 1000;

  /// The spring a release from [flingVelocity] or faster settles on:
  /// [spring]'s response at damping 0.8.
  ///
  /// From UIKit's code (sheets passport, "Spec - release, from UIKit's code
  /// checked on every drag recording").
  static const flingSpring = Spring.response(_response, dampingRatio: 0.8);

  /// Seconds between the lift of a tap on the grabber and the start of the
  /// detent change it causes.
  ///
  /// Fitted to an iPhone 16 Pro's recordings, less the 0.023 s they add from
  /// the touch to the sampled frame (sheets passport, "Spec - motion").
  static const double grabberTapDelay = 0.027;

  /// The dimension, in unscaled points, of the rubber band below the smallest
  /// detent of a sheet that cannot be dismissed: the pull approaches this
  /// limit at `RubberBand.defaultCoefficient`, whatever the sheet's height.
  ///
  /// Measured on the iOS 27.2 simulator and an iPhone 16 Pro (sheets
  /// passport, "Spec - stretch above the largest detent").
  static const double refusedPullExtent = 200;

  /// The most a floating sheet stretches above its largest detent, in unscaled
  /// points: a drag up past it is rubber-banded (at
  /// `RubberBand.defaultCoefficient`) with a dimension of the room left to the
  /// maximum height, capped at this. A docked sheet has no room and does not
  /// move.
  ///
  /// Measured on the iOS 27.2 simulator and held drags on an iPhone 16 Pro
  /// (sheets passport, "Spec - stretch above the largest detent").
  static const double stretchLimit = 100;

  /// The docking progress at which a dragged sheet changes its background: past
  /// it the opaque fill animates in on [spring] and the glass goes once the
  /// fill is opaque; below it the glass returns and the fill animates out. The
  /// sheet takes the background of the detent nearest to it.
  ///
  /// From UIKit's code, confirmed on the iOS 27.2 simulator and an iPhone 16
  /// Pro (sheets passport, "Spec - background").
  static const double backgroundSwitch = 0.5;

  /// The share of [refusedPullExtent] that a refused pull must exceed when the
  /// finger lifts for the sheet to report a dismiss attempt, as UIKit tests
  /// the pull beyond the edge once the drag has ended before it calls
  /// `presentationControllerDidAttemptToDismiss`.
  ///
  /// From UIKit's code (sheets passport, "API gaps").
  static const double dismissAttemptShare = 0.25;
}
