import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/liquid_morph_tuning.dart';
import 'package:flutter/foundation.dart';

/// How a tab scaffold's chrome on a regular width moves: the sidebar sliding in
/// from the window's edge and back past it, the content making room for it, and
/// the side folding into its rail.
///
/// Its commands move its own values at an explicit time and open no
/// transaction, so the layout of the frame they run in keeps the spring and
/// the start the app's change gave it.
///
/// See also:
///
///  * `ColumnFold`, the drag that folds a side.
///  * `SplitViewMotion`, which slides a split view's primary column.
///  * `GlassTabScaffold`, the scaffold that runs it, under a `MotionScope`
///    that gives it the traits of its place.
final class TabSidebarMotion({
  super.clock,
  required double side,
  double Function()? rest,
}) extends Motion {
  /// Creates the motion at rest with the side [side] wide past the window's
  /// edge and the content where it stands with no side.
  ///
  /// [rest] answers how far [reveal] and [room] may still go where what they
  /// move stops moving on screen.
  this {
    _reveal = own(MotionValue<double>(0, restDistance: rest));
    _room = own(MotionValue<double>(0, restDistance: rest));
    _side = own(MotionValue<double>(side));
  }

  late final MotionValue<double> _reveal;
  late final MotionValue<double> _room;
  late final MotionValue<double> _side;

  /// How far the side has slid in, 0 where it stands whole past the window's
  /// edge and 1 where it stands whole in the window.
  double get reveal => _reveal.valueAt(now);

  /// How far the content has made room for the side, 0 where it stands as with
  /// no side and 1 where it is clear of the side's whole width.
  double get room => _room.valueAt(now);

  /// The side's width.
  double get side => _side.valueAt(now);

  /// Slides the side in, or out, at time [t], and the content out of its way
  /// with [beside], or without it back to where it stands with no side. What
  /// goes there already goes on.
  ///
  /// Both go on one spring, so the content's edge stays at the side's. The
  /// spring is the one an iPad's content leaves its sidebar's way on,
  /// critically damped with a 0.338 s response: the side stops at the window's
  /// edge and never swings off it. Under Reduce Motion the response is 0.15 s.
  ///
  /// UIKit turns its bar of tabs into the sidebar instead; that the side slides
  /// is this package's own. Fitted to the iOS 27.2 simulator: the content's
  /// spring (tab-sidebar-api passport, "A split view in each tab"). NEAR: the
  /// Reduce Motion spring, the liquid morph's.
  void show(double t, {required bool shown, required bool beside}) {
    void aim(MotionValue<double> value, double to) {
      if (value.target != to) value.retarget(t, to, spring: _slide);
    }

    aim(_reveal, shown ? 1 : 0);
    aim(_room, beside ? 1 : 0);
  }

  /// Puts the side in the window or past its edge, and the content clear of
  /// the side with [beside] or where it stands with no side, at once at time
  /// [t]: a window laid out anew moves them as UIKit lays out a rotated one.
  void jump(double t, {required bool shown, required bool beside}) {
    _reveal.snap(t, shown ? 1 : 0);
    _room.snap(t, beside ? 1 : 0);
  }

  /// Moves the side's width to [to] at time [t] as it folds into the rail or
  /// out of it: the package's own spring, critically damped with a 0.2 s
  /// response.
  ///
  /// A hand that moves on while it runs aims it again on the same spring.
  void fold(double t, {required double to}) =>
      _side.retarget(t, to, spring: _fold);

  /// Puts the side's width at [to] at once at time [t]: under a hand while
  /// no fold runs, or a width the app gives.
  void jumpSide(double t, {required double to}) => _side.snap(t, to);
}

/// Package-internal members of [TabSidebarMotion].
@internal
extension TabSidebarMotionInternal on TabSidebarMotion {
  /// What [TabSidebarMotion.reveal] is read from.
  MotionValue<double> get revealValue => _reveal;

  /// What [TabSidebarMotion.room] is read from.
  MotionValue<double> get roomValue => _room;

  /// What [TabSidebarMotion.side] is read from.
  MotionValue<double> get sideValue => _side;
}

const Spring _fold = Spring.response(0.2, dampingRatio: 1);

const Spring _slide = Spring.response(
  0.338,
  dampingRatio: 1,
  reduced: LiquidMorphTuning.reduced,
);
