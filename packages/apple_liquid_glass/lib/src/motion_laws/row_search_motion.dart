import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:apple_liquid_glass/src/motion_laws/island_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// How a search field stands in the navigation row beside iPhone Duo's column
/// of bars.
///
/// Measured on the iOS 27.2 simulator (fold passport, "Search tab").
@internal
enum RowSearchPlace({
  /// The height of the field and of its close button.
  required final double height,

  /// The space between the two.
  required final double gap,
}) {
  /// On the inner display it rests at the row's trailing end, and stands wider
  /// there while the search is active.
  trailing(height: 48, gap: 12),

  /// On the cover display it shows only while the search is active, and fills
  /// the row with its close button.
  filling(height: 44, gap: 11);

  /// The width of a [trailing] field at rest.
  static const double restingWidth = 240;

  /// The width of a [trailing] field while the search is active.
  static const double activeWidth = 280;

  /// The space between a [trailing] field and the row's items or title.
  static const double itemGap = 12;

  /// The height of the row under a [filling] field, which the page moves up to:
  /// the field and the 10 points below it.
  static const double filledRowHeight = 54;

  /// How much of the row's end the field takes from the row's items and title,
  /// its close button and the space before it included: none where it fills the
  /// row, whose items have gone.
  double roomOf({required bool active}) => switch (this) {
    trailing when active => activeWidth + gap + height + itemGap,
    trailing => restingWidth + itemGap,
    filling => 0,
  };

  /// The field and its close button in a row whose items stand from [left] to
  /// [right], the search [shown] of the way in; the close button at its full
  /// size.
  ({Rect field, Rect close}) placedIn({
    required double left,
    required double right,
    required double shown,
    required TextDirection textDirection,
  }) {
    final row = right - left;
    final beside = gap + height;
    final (:end, :width) = switch (this) {
      trailing => (
        end: beside * shown,
        width: restingWidth + (activeWidth - restingWidth) * shown,
      ),
      filling => (end: beside, width: row - beside),
    };
    Rect placed(double end, double width) => switch (textDirection) {
      TextDirection.ltr => Rect.fromLTWH(right - end - width, 0, width, height),
      TextDirection.rtl => Rect.fromLTWH(left + end, 0, width, height),
    };
    return (
      field: placed(end, math.max(0, math.min(width, row - end))),
      close: placed(0, height),
    );
  }
}

/// The motion of a search field in the navigation row beside iPhone Duo's
/// column of bars, as its search starts and ends.
///
/// The field of the inner display slides and widens as a bar's items do, its
/// close button growing where it stands. The cover's fades in over the row,
/// whose title and items fade out.
///
/// Measured on the iOS 27.2 simulator: where the inner display's starts and
/// ends (fold passport, "Motion"). NEAR: its spring and delay, those of the
/// bar's items that make room for it, and the slight squash on the way, which
/// it leaves out; and the cover's motion, which no reading has, on the springs
/// of a field stacked under a title.
@internal
final class RowSearchMotion({
  required final MotionValue<double> _barFade,
  super.clock,
}) extends Motion {
  /// The motion of a field at rest that fades the row's title and items through
  /// `barFade`, 1 there to 0 gone.
  this {
    _shown = own(MotionValue<double>(0));
  }

  /// How far the search is active: 0 at rest to 1.
  double get shown => _shown.valueAt(now);
  late final MotionValue<double> _shown;

  /// The scale of a trailing field's close button, which stays whole under
  /// Reduce Motion.
  double get closeScale =>
      traits.reduceMotion ? 1 : math.max(0, _born + (1 - _born) * shown);

  static double get _born => BarTransition.standard.appearScale;

  /// Starts or ends the search at [t] in [place].
  void turn(double t, RowSearchPlace place, {required bool active}) {
    advance(t);
    final to = active ? 1.0 : 0.0;
    switch (place) {
      case RowSearchPlace.trailing:
        _shown.retarget(
          t,
          to,
          spring: GlassContainerTuning.toolbar,
          delay: BarTransition.standard.frameDelay,
        );
      case RowSearchPlace.filling:
        _shown.retarget(t, to, spring: SearchTuning.stackedSpring);
        if (active) {
          _barFade.retarget(t, 0, spring: SearchTuning.stackedFadeOutSpring);
        } else {
          _barFade.retarget(
            t,
            1,
            spring: SearchTuning.stackedFadeInSpring,
            delay: SearchTuning.stackedFadeInDelay,
          );
        }
    }
  }

  /// Stands the field in another [place] at [t], with no motion, as the window
  /// goes over to another display.
  void moveTo(double t, RowSearchPlace place, {required bool active}) {
    advance(t);
    _shown.snap(t, active ? 1 : 0);
    _barFade.snap(t, active && place == RowSearchPlace.filling ? 0 : 1);
  }
}
