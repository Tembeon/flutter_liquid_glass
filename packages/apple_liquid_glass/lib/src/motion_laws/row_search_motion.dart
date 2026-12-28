import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:apple_liquid_glass/src/motion_laws/island_motion.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// How a search field stands in the navigation row beside iPhone Duo's column
/// of bars: at the row's trailing end, wider while its search is active, with
/// the close button after it then.
///
/// Measured on the iOS 27.3 simulator, on the inner display.
@internal
abstract final class RowSearchLayout() {
  /// The height of the field and of its close button.
  static const double height = 48;

  /// The space between the two, and between the field and the row's items or
  /// title.
  static const double gap = 12;

  /// The width of the field at rest.
  static const double restingWidth = 240;

  /// The width of the field while the search is active.
  static const double activeWidth = 280;

  /// How much of the row's end the field takes from the row's items and title,
  /// its close button and the space before it included.
  static double roomOf({required bool active}) =>
      active ? activeWidth + gap + height + gap : restingWidth + gap;

  // How much of what the swell adds to the field's width goes to its leading
  // side.
  static const double _swellLeads = 0.75;

  /// The field and its close button in a row whose items stand from [left] to
  /// [right], the search [shown] of the way in and the field [swell] of its
  /// size; the close button at its full size.
  ///
  /// A field that swells keeps its top.
  static ({Rect field, Rect close}) placedIn({
    required double left,
    required double right,
    required double shown,
    required TextDirection textDirection,
    Size swell = const Size(1, 1),
  }) {
    final row = right - left;
    final end = (gap + height) * shown;
    final width = math.max<double>(
      0,
      math.min(
        restingWidth + (activeWidth - restingWidth) * shown,
        row - end,
      ),
    );
    final grown = width * swell.width;
    Rect placed(double end, double width, double height) =>
        switch (textDirection) {
          TextDirection.ltr => Rect.fromLTWH(
            right - end - width,
            0,
            width,
            height,
          ),
          TextDirection.rtl => Rect.fromLTWH(left + end, 0, width, height),
        };
    return (
      field: placed(
        end - (grown - width) * (1 - _swellLeads),
        grown,
        height * swell.height,
      ),
      close: placed(0, height, height),
    );
  }
}

/// The motion of a search field in the navigation row beside iPhone Duo's
/// column of bars, as its search starts and ends: the field slides and widens
/// as a bar's items do and swells as a capsule of theirs, its close button
/// growing where it stands.
///
/// Measured on the iOS 27.3 simulator, as a search starts: the field's edge
/// passes its place by 7 points, its height reaches 58 points and falls to 47
/// before it rests. NEAR: as one ends, taken for the same.
@internal
final class RowSearchMotion({
  required final bool _starts,
  super.clock,
}) extends Motion {
  /// The motion of a field at rest, its search active or not as it `starts`.
  this {
    _shown = own(MotionValue<double>(_starts ? 1 : 0));
    _width = own(
      MotionValue<double>(
        1,
        restDistance: () => MotionRest.scale(RowSearchLayout.activeWidth),
      ),
    );
    _height = own(
      MotionValue<double>(
        1,
        restDistance: () => MotionRest.scale(RowSearchLayout.height),
      ),
    );
  }

  static const _spec = BarTransition.standard;

  /// How far the search is active: 0 at rest to 1.
  double get shown => _shown.valueAt(now);
  late final MotionValue<double> _shown;

  /// The factors of the field's size as it swells, which stay 1 under Reduce
  /// Motion.
  Size get swell => traits.reduceMotion
      ? const Size(1, 1)
      : Size(_width.valueAt(now), _height.valueAt(now));
  late final MotionValue<double> _width;
  late final MotionValue<double> _height;

  /// The scale of the close button, which stays whole under Reduce Motion.
  double get closeScale => traits.reduceMotion
      ? 1
      : math.max(0, _spec.appearScale + (1 - _spec.appearScale) * shown);

  /// Starts or ends the search at [t].
  void turn(double t, {required bool active}) {
    advance(t);
    _shown.retarget(
      t,
      active ? 1 : 0,
      spring: GlassContainerTuning.toolbar,
      delay: _spec.frameDelay,
    );
    _swell(
      t,
      _width,
      to: active ? RowSearchLayout.activeWidth : RowSearchLayout.restingWidth,
      downDelay: _spec.pulseWidthDownDelay,
      down: _spec.pulseWidthDownSpring,
    );
    _swell(
      t,
      _height,
      to: RowSearchLayout.height,
      downDelay: _spec.pulseHeightDownDelay,
      down: _spec.pulseHeightDownSpring,
    );
  }

  void _swell(
    double t,
    MotionValue<double> axis, {
    required double to,
    required double downDelay,
    required Spring down,
  }) {
    unschedule((#down, axis));
    at(t + _spec.pulseDelay, (t) {
      axis.retarget(t, _spec.pulseScaleFor(to), spring: _spec.pulseUpSpring);
      at(
        t + downDelay,
        (t) => axis.retarget(t, 1, spring: down),
        slot: (#down, axis),
      );
    }, slot: (#up, axis));
  }
}
